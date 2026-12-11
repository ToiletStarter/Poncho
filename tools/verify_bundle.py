from collections import Counter
from hashlib import sha256
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
ARTIFACT_PATHS = (
    "dist/Poncho.luau",
    "dist/PonchoContracts.luau",
    "examples/Model.luau",
    "examples/Showcase.luau",
    "tests/smoke.luau",
)


def verify(text, required, expected=None):
    names = re.findall(r"^__factories\[['\"]([A-Za-z0-9_]+)['\"]\] = function\(require\)", text, re.MULTILINE)
    found = set(names)
    refs = set(re.findall(r"require\(['\"]([A-Za-z0-9_]+)['\"]\)", text))
    errors = []
    for label, missing in (("missing modules", set(required) - found), ("unexpected modules", found - set(required)), ("unresolved references", refs - found)):
        if missing:
            errors.append(label + ": " + ", ".join(sorted(missing)))
    duplicate = sorted(name for name, count in Counter(names).items() if count > 1)
    if duplicate:
        errors.append("duplicate modules: " + ", ".join(duplicate))
    if not text.rstrip().endswith("return __require('Init')"):
        errors.append("bundle entry is missing")
    if expected is not None and text != expected:
        errors.append("bundle implementation is stale relative to current source")
    return {"modules": sorted(found), "errors": errors}


def verify_manifest(root, source_hash, source_tree_hash):
    root = Path(root)
    path = root / "dist" / "manifest.json"
    errors = []
    try:
        manifest = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        return ["manifest is unreadable: " + str(error)]
    if manifest.get("SourceHash") != source_hash:
        errors.append("manifest source hash is stale")
    if manifest.get("SourceTreeHash") != source_tree_hash:
        errors.append("manifest source-tree hash is stale")
    artifacts = manifest.get("Artifacts")
    if not isinstance(artifacts, dict):
        return errors + ["manifest artifact inventory is missing"]
    if set(artifacts) != set(ARTIFACT_PATHS):
        errors.append("manifest artifact inventory does not match the required files")
    for relative in ARTIFACT_PATHS:
        record = artifacts.get(relative)
        artifact = root / relative
        if not isinstance(record, dict) or not artifact.is_file():
            errors.append("manifest artifact is missing: " + relative)
            continue
        content = artifact.read_bytes()
        digest = sha256(content).hexdigest()
        if record.get("SHA256") != digest:
            errors.append("manifest artifact hash is stale: " + relative)
        if record.get("Bytes") != len(content):
            errors.append("manifest artifact size is stale: " + relative)
    bundle_hash = artifacts.get("dist/Poncho.luau", {}).get("SHA256") if isinstance(artifacts.get("dist/Poncho.luau"), dict) else None
    readme = root / "README.md"
    try:
        declared = re.findall(r'__PONCHO_MODEL_BUNDLE_HASH="([0-9a-f]{64})"', readme.read_text(encoding="utf-8"))
    except OSError as error:
        return errors + ["README is unreadable: " + str(error)]
    if len(declared) != 1 or declared[0] != bundle_hash:
        errors.append("README model bundle hash does not match the current distribution")
    return errors


def main():
    from build_tests import make_contracts, read_sources
    from bundle import make_bundle
    from ci import source_tree_hash
    bundle = ROOT / "dist" / "Poncho.luau"
    text = bundle.read_text(encoding="utf-8") if bundle.exists() else ""
    required = {path.stem for path in (ROOT / "src").glob("*.luau")}
    report = verify(text, required, expected=make_bundle(read_sources()))
    contract_hash = make_contracts(read_sources())[1]["source_hash"]
    report["errors"].extend(verify_manifest(ROOT, contract_hash, source_tree_hash(ROOT)))
    if report["errors"]:
        print("\n".join(report["errors"]))
        raise SystemExit(1)
    print("bundle modules", len(report["modules"]))
    print("bundle bytes", bundle.stat().st_size)
    print("manifest artifacts", len(ARTIFACT_PATHS))
    print("verify PASS")


if __name__ == "__main__":
    main()