from contextlib import redirect_stdout
import importlib.util
from io import StringIO
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]


def load_ci():
    path = ROOT / "tools" / "ci.py"
    if not path.is_file():
        raise AssertionError("tools/ci.py is missing")
    spec = importlib.util.spec_from_file_location("poncho_ci", path)
    module = importlib.util.module_from_spec(spec)
    with patch.object(sys, "path", [str(ROOT / "tools"), *sys.path]):
        spec.loader.exec_module(module)
    return module


class CiRunnerContract(unittest.TestCase):
    def make_root(self):
        directory = tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR"))
        root = Path(directory.name)
        (root / "tests" / "offline").mkdir(parents=True)
        return directory, root

    def test_discovers_every_executable_offline_fixture_in_name_order(self):
        ci = load_ci()
        directory, root = self.make_root()
        with directory:
            for name in ("widget_review", "mock_ui", "run_native", "new_fixture"):
                (root / "tests" / "offline" / f"{name}.luau").write_text("return true\n", encoding="utf-8")
            commands = ci.lune_fixture_commands("lune", root=root)
            self.assertEqual(
                [name for name, _ in commands],
                ["offline new_fixture", "offline run_native", "offline widget_review"],
            )
            self.assertEqual(
                commands[0][1],
                ["lune", "run", "tests/offline/new_fixture.luau"],
            )

    def test_native_fixture_runner_includes_integrated_feature_contracts(self):
        ci = load_ci()
        commands = ci.lune_fixture_commands("lune", root=ROOT)
        command = next(command for name, command in commands if name == "offline run_native")
        for suite in ("widget_edges", "window_polish", "search_polish", "style_polish", "radial_picker", "widget_ux", "extras", "window_ux", "interaction_polish"):
            self.assertIn(suite, command, "CI skips the integrated " + suite + " contract")

    def test_requested_missing_offline_fixture_fails_closed(self):
        ci = load_ci()
        directory, root = self.make_root()
        with directory:
            (root / "tests" / "offline" / "mock_ui.luau").write_text("return true\n", encoding="utf-8")
            with self.assertRaisesRegex(FileNotFoundError, "required offline suite is missing"):
                ci.lune_fixture_commands("lune", root=root, suites=["missing"])

    def test_compile_command_uses_the_selected_compiler_contract(self):
        ci = load_ci()
        source = Path("src/Init.luau")
        self.assertEqual(
            ci.compile_command(Path("tools/lc.exe"), source, "lc"),
            ["tools/lc.exe", "--null", "src/Init.luau"],
        )
        self.assertEqual(
            ci.compile_command(Path("tools/luau-compile"), source, "luau-compile"),
            ["tools/luau-compile", "src/Init.luau"],
        )

    def test_compile_execution_discards_compiler_bytecode_stdout(self):
        ci = load_ci()
        process = type("Process", (), {"returncode": 0, "stdout": "", "stderr": ""})()
        with patch.object(ci.subprocess, "run", return_value=process) as run:
            with redirect_stdout(StringIO()):
                self.assertTrue(ci.run_command("compile src/Init.luau", ["luau-compile", "src/Init.luau"], ROOT, 1))
        self.assertIs(run.call_args.kwargs["stdout"], subprocess.DEVNULL)
        self.assertIs(run.call_args.kwargs["stderr"], subprocess.PIPE)

    def test_resolve_tool_makes_explicit_relative_paths_absolute(self):
        ci = load_ci()
        with tempfile.TemporaryDirectory(dir=Path.cwd()) as directory:
            root = Path(directory)
            executable = root / "nested" / "lune"
            executable.parent.mkdir()
            executable.write_text("", encoding="utf-8")
            relative = executable.relative_to(Path.cwd())
            resolved = ci.resolve_tool(str(relative), "LUNE", (), required=True)
            self.assertEqual(resolved, executable.resolve())

    def test_resolve_tool_makes_path_lookup_absolute(self):
        ci = load_ci()
        expected = Path("tools/lune").resolve()
        with patch.dict(os.environ, {"LUNE": ""}):
            with patch.object(ci.shutil, "which", return_value="tools/lune"):
                resolved = ci.resolve_tool(None, "LUNE", ("lune",), required=True)
        self.assertEqual(resolved, expected)

    def test_source_tree_hash_changes_when_a_source_file_changes(self):
        ci = load_ci()
        directory, root = self.make_root()
        with directory:
            source = root / "src"
            source.mkdir()
            (source / "Zeta.luau").write_text("return 1\n", encoding="utf-8")
            (source / "Alpha.luau").write_text("return 2\n", encoding="utf-8")
            initial = ci.source_tree_hash(root)
            self.assertEqual(initial, ci.source_tree_hash(root))
            (source / "Alpha.luau").write_text("return 3\n", encoding="utf-8")
            self.assertNotEqual(initial, ci.source_tree_hash(root))


if __name__ == "__main__":
    unittest.main()
