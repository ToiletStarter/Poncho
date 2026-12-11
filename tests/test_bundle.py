import importlib.util
import hashlib
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]


def load_tool(name):
    spec = importlib.util.spec_from_file_location(name, ROOT / "tools" / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    with patch.object(sys, "path", [str(ROOT / "tools"), *sys.path]):
        spec.loader.exec_module(module)
    return module


class BundleContract(unittest.TestCase):
    def test_deterministic_bundle(self):
        builder = load_tool("bundle")
        sources = {"Init": 'return require("Core")', "Core": "return {}"}
        reversed_sources = dict(reversed(list(sources.items())))
        self.assertEqual(builder.make_bundle(sources), builder.make_bundle(reversed_sources))

    def test_exact_modules_no_index_lookup_false_positive(self):
        builder = load_tool("bundle")
        verifier = load_tool("verify_bundle")
        text = builder.make_bundle({"Init": "return {}"})
        report = verifier.verify(text, {"Init"})
        self.assertEqual(report["modules"], ["Init"])
        self.assertEqual(report["errors"], [])

    def test_missing_and_duplicate_modules_fail(self):
        builder = load_tool("bundle")
        verifier = load_tool("verify_bundle")
        text = builder.make_bundle({"Init": 'return require("Absent")'})
        self.assertTrue(verifier.verify(text, {"Init"})["errors"])
        text = builder.make_bundle({"Init": "return {}"})
        text += '\n__factories["Init"] = function(require) return {} end\n'
        self.assertTrue(verifier.verify(text, {"Init"})["errors"])


    def test_same_module_names_do_not_hide_stale_implementations(self):
        builder = load_tool("bundle")
        verifier = load_tool("verify_bundle")
        old = builder.make_bundle({"Init": "return {Version = 1}"})
        current = builder.make_bundle({"Init": "return {Version = 2}"})
        self.assertTrue(verifier.verify(old, {"Init"}, expected=current)["errors"])
        self.assertEqual(verifier.verify(current, {"Init"}, expected=current)["errors"], [])

    def test_manifest_detects_artifact_hash_size_and_readme_drift(self):
        verifier = load_tool("verify_bundle")
        with tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR")) as directory:
            root = Path(directory)
            artifacts = {}
            for relative in verifier.ARTIFACT_PATHS:
                path = root / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                content = ("artifact:" + relative).encode()
                path.write_bytes(content)
                artifacts[relative] = {"SHA256": hashlib.sha256(content).hexdigest(), "Bytes": len(content)}
            bundle_hash = artifacts["dist/Poncho.luau"]["SHA256"]
            (root / "README.md").write_text('e.__PONCHO_MODEL_BUNDLE_HASH="' + bundle_hash + '"', encoding="utf-8")
            manifest_path = root / "dist" / "manifest.json"
            manifest_path.write_text(json.dumps({"SourceHash": "source", "SourceTreeHash": "tree", "Artifacts": artifacts}), encoding="utf-8")
            self.assertEqual(verifier.verify_manifest(root, "source", "tree"), [])
            (root / "dist" / "Poncho.luau").write_text("changed", encoding="utf-8")
            (root / "README.md").write_text('e.__PONCHO_MODEL_BUNDLE_HASH="' + "0" * 64 + '"', encoding="utf-8")
            errors = verifier.verify_manifest(root, "current-source", "tree")
            self.assertIn("manifest source hash is stale", errors)
            self.assertIn("manifest artifact hash is stale: dist/Poncho.luau", errors)
            self.assertIn("manifest artifact size is stale: dist/Poncho.luau", errors)
            self.assertIn("README model bundle hash does not match the current distribution", errors)

    def test_contract_builder_fails_if_a_required_suite_is_missing(self):
        builder = load_tool("build_tests")
        with tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR")) as directory:
            with patch.object(builder, "ROOT", Path(directory)):
                with self.assertRaises(FileNotFoundError):
                    builder.make_contracts({"Init": "return {}"})

    def test_native_contracts_isolate_test_sessions_from_the_live_model(self):
        builder = load_tool("build_tests")
        sources = builder.read_sources()
        text, _ = builder.make_contracts(sources)
        self.assertFalse(text.endswith("\n\n"), "contract artifact has an extra blank EOF line")
        self.assertTrue("local function getgenv() return __testEnvironment end" in text, "test environment is not isolated")
        self.assertTrue('EnvironmentTransport = "isolated test singleton state"' in text, "report does not disclose environment fixture")

    def test_native_smoke_preserves_the_model_and_matches_the_rain_free_loader(self):
        source = (ROOT / "tests" / "smoke.luau").read_text(encoding="utf-8")
        self.assertNotIn("getgenv().__PONCHO =", source)
        self.assertIn('local bundlePath = getgenv().__PONCHO_SMOKE_BUNDLE_PATH or "Poncho.luau"', source)
        self.assertIn('loadstring(readfile(bundlePath))()', source)
        self.assertEqual(source.count("SessionKey = false"), 2)
        self.assertIn('local previous = getgenv().__PONCHO_SMOKE', source)
        self.assertIn('if previous then previous:Unload() end', source)
        self.assertEqual(source.count('getgenv().__PONCHO_SMOKE = ui'), 2)
        self.assertIn('getgenv().__PONCHO_SMOKE = nil', source)
        self.assertIn('local runKey =', source)
        self.assertIn('local smokeName = "Poncho Smoke " .. runKey', source)
        self.assertNotIn('{"Poncho Smoke", "Poncho Reload", "Poncho Visual"}', source)
        self.assertIn('delfile', source)
        self.assertIn('assert(ui.RainConnection == nil, "loader must not create rain")', source)
        self.assertNotIn('assert(ui.RainConnection ~= nil', source)
        self.assertIn('waitUntil(function() return not window.Root.Visible end, 2)', source)
        self.assertIn('waitUntil(function() return window.Root.Visible end, 2)', source)

    def test_showcase_does_not_overwrite_restored_theme_accent_from_widget_default(self):
        source = (ROOT / "examples" / "Showcase.luau").read_text(encoding="utf-8")
        self.assertNotIn('ui:SetTheme({Accent = color})', source)
        self.assertIn('Callback = function(value) ui:SetTheme({Accent = Color3.new(value.R, value.G, value.B)}) end', source)

    def test_interaction_and_radial_contracts_keep_native_runner_options_optional(self):
        interaction = (ROOT / "tests" / "interaction_contract.luau").read_text(encoding="utf-8")
        radial = (ROOT / "tests" / "radial_picker_contract.luau").read_text(encoding="utf-8")
        self.assertIn("SessionKey = false", interaction)
        self.assertIn("if context.prepare then context.prepare(ui) end", interaction)
        self.assertIn("if context.prepare then context.prepare(ui) end", radial)

    def test_contract_builder_rejects_unknown_suite_names(self):
        builder = load_tool("build_tests")
        with self.assertRaises(ValueError):
            builder.make_contracts({"Init": "return {}"}, ["typo_suite"])


if __name__ == "__main__":
    unittest.main()
