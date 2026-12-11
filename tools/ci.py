import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from typing import Iterable

ROOT = Path(__file__).resolve().parents[1]
OFFLINE_HELPERS = {"mock_ui"}
COMPILER_MODES = {"auto", "lc", "luau-compile"}
CORE_CONTRACT_SUITES = ("window", "core_edges", "widget_edges", "runtime_edges", "config_edges", "window_polish", "search_polish", "style_polish", "radial_picker", "widget_ux", "extras", "window_ux", "interaction_polish")


def relative_path(root: Path, path: Path) -> Path:
    return path.relative_to(root)


def source_tree_hash(root: Path = ROOT) -> str:
    digest = hashlib.sha256()
    for path in sorted((root / "src").glob("*.luau")):
        digest.update(relative_path(root, path).as_posix().encode("utf-8"))
        digest.update(b"\0")
        digest.update(path.read_bytes())
        digest.update(b"\0")
    return digest.hexdigest()


def offline_fixture_paths(root: Path = ROOT, suites: Iterable[str] | None = None) -> list[Path]:
    directory = root / "tests" / "offline"
    if not directory.is_dir():
        raise FileNotFoundError("offline fixture directory is missing: " + str(directory))
    if suites is None:
        paths = sorted(path for path in directory.glob("*.luau") if path.stem not in OFFLINE_HELPERS)
        if not paths:
            raise FileNotFoundError("no executable offline fixture suites were found: " + str(directory))
        return paths
    paths = []
    seen = set()
    for suite in suites:
        if not re.fullmatch(r"[A-Za-z0-9_]+", suite):
            raise ValueError("invalid offline suite name: " + suite)
        if suite in OFFLINE_HELPERS:
            raise ValueError("offline suite is a helper, not an executable fixture: " + suite)
        path = directory / (suite + ".luau")
        if not path.is_file():
            raise FileNotFoundError("required offline suite is missing: " + str(path))
        if path not in seen:
            paths.append(path)
            seen.add(path)
    return paths


def lune_fixture_commands(lune: str | Path, root: Path = ROOT, suites: Iterable[str] | None = None) -> list[tuple[str, list[str]]]:
    return [
        ("offline " + path.stem, [str(lune), "run", relative_path(root, path).as_posix(), *(CORE_CONTRACT_SUITES if path.stem == "run_native" else ())])
        for path in offline_fixture_paths(root, suites)
    ]


def luau_source_paths(root: Path = ROOT) -> list[Path]:
    paths = set()
    for pattern in ("src/*.luau", "tests/**/*.luau", "examples/**/*.luau", "dist/*.luau"):
        paths.update(root.glob(pattern))
    return sorted(paths)


def compiler_mode(compiler: Path, selected: str) -> str:
    if selected not in COMPILER_MODES:
        raise ValueError("unsupported compiler mode: " + selected)
    if selected != "auto":
        return selected
    name = compiler.name.lower()
    return "luau-compile" if name in {"luau-compile", "luau-compile.exe"} else "lc"


def compile_command(compiler: Path, source: Path, mode: str = "auto") -> list[str]:
    selected = compiler_mode(compiler, mode)
    compiler_path = compiler.as_posix()
    source_path = source.as_posix()
    if selected == "luau-compile":
        return [compiler_path, source_path]
    return [compiler_path, "--null", source_path]


def compilation_commands(compiler: Path, mode: str, root: Path = ROOT) -> list[tuple[str, list[str]]]:
    commands = []
    for path in luau_source_paths(root):
        relative = relative_path(root, path)
        commands.append(("compile " + relative.as_posix(), compile_command(compiler, relative, mode)))
    if not commands:
        raise FileNotFoundError("no Luau files found to compile")
    return commands


def verification_commands() -> list[tuple[str, list[str]]]:
    return [
        ("bundle freshness", [sys.executable, "tools/bundle.py", "--check"]),
        ("contract freshness", [sys.executable, "tools/build_tests.py", "--check"]),
        ("bundle verification", [sys.executable, "tools/verify_bundle.py"]),
        ("Python unit tests", [sys.executable, "-m", "unittest", "discover", "-s", "tests", "-p", "test_*.py"]),
    ]


def resolve_tool(explicit: str | None, environment: str, fallbacks: Iterable[str], required: bool) -> Path | None:
    supplied = explicit or os.environ.get(environment)
    if supplied:
        direct = Path(supplied).expanduser()
        if direct.is_file():
            return direct.resolve()
        found = shutil.which(supplied)
        if found:
            return Path(found).resolve()
        raise FileNotFoundError(environment + " tool was requested but is unavailable: " + supplied)
    for name in fallbacks:
        found = shutil.which(name)
        if found:
            return Path(found).resolve()
    if required:
        raise FileNotFoundError(environment + " tool is required but was not found")
    return None


def run_command(name: str, command: list[str], root: Path, timeout: int) -> bool:
    print("RUN " + name, flush=True)
    print("COMMAND " + " ".join(command), flush=True)
    compiler_output = name.startswith("compile ")
    options = {"cwd": root, "stderr": subprocess.PIPE, "text": True, "timeout": timeout}
    if compiler_output:
        options["stdout"] = subprocess.DEVNULL
    else:
        options["stdout"] = subprocess.PIPE
    try:
        process = subprocess.run(command, **options)
    except (OSError, subprocess.TimeoutExpired) as error:
        print("FAIL " + name, flush=True)
        print(str(error), flush=True)
        return False
    if process.stdout:
        print(process.stdout, end="" if process.stdout.endswith("\n") else "\n", flush=True)
    if process.stderr:
        print(process.stderr, end="" if process.stderr.endswith("\n") else "\n", flush=True)
    passed = process.returncode == 0
    print(("PASS " if passed else "FAIL ") + name, flush=True)
    return passed


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Run Poncho's portable offline verification gates.")
    parser.add_argument("--lune", help="Lune executable path; defaults to $LUNE or PATH.")
    parser.add_argument("--offline-suite", action="append", dest="offline_suites", help="Run one named tests/offline/<name>.luau fixture; repeat to select several.")
    parser.add_argument("--compiler", help="Luau compiler path; defaults to $LUAU_COMPILER, luau-compile, or lc on PATH.")
    parser.add_argument("--compiler-mode", choices=sorted(COMPILER_MODES), default="auto", help="Compiler command convention.")
    parser.add_argument("--require-compiler", action="store_true", help="Fail rather than skip compilation when no compiler is available.")
    parser.add_argument("--timeout", type=int, default=180, help="Per-command timeout in seconds.")
    return parser.parse_args()


def main() -> int:
    arguments = parse_args()
    if arguments.timeout <= 0:
        raise SystemExit("--timeout must be positive")
    try:
        lune = resolve_tool(arguments.lune, "LUNE", ("lune",), required=True)
        compiler = resolve_tool(arguments.compiler, "LUAU_COMPILER", ("luau-compile", "lc"), required=arguments.require_compiler)
        commands = verification_commands()
        commands.extend(lune_fixture_commands(lune, ROOT, arguments.offline_suites))
        if compiler:
            commands.extend(compilation_commands(compiler, arguments.compiler_mode, ROOT))
        else:
            print("SKIP Luau compilation: no compiler was found", flush=True)
        initial_source_hash = source_tree_hash(ROOT)
    except (FileNotFoundError, ValueError) as error:
        print("FAIL setup", flush=True)
        print(str(error), flush=True)
        return 2
    passed = True
    for name, command in commands:
        passed = run_command(name, command, ROOT, arguments.timeout) and passed
    try:
        stable = source_tree_hash(ROOT) == initial_source_hash
    except OSError as error:
        stable = False
        print(str(error), flush=True)
    print(("PASS " if stable else "FAIL ") + "source generation stability", flush=True)
    passed = stable and passed
    print("CI " + ("PASS" if passed else "FAIL"), flush=True)
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
