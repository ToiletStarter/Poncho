import importlib.util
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
        self.assertEqual(source.count("SessionKey = false"), 2)
        self.assertIn('assert(ui.RainConnection == nil, "loader must not create rain")', source)
        self.assertNotIn('assert(ui.RainConnection ~= nil', source)

    def test_contract_builder_rejects_unknown_suite_names(self):
        builder = load_tool("build_tests")
        with self.assertRaises(ValueError):
            builder.make_contracts({"Init": "return {}"}, ["typo_suite"])


if __name__ == "__main__":
    unittest.main()
