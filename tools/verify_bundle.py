from collections import Counter
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]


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


def main():
    from bundle import make_bundle, read_sources
    bundle = ROOT / "dist" / "Poncho.luau"
    text = bundle.read_text(encoding="utf-8") if bundle.exists() else ""
    required = {path.stem for path in (ROOT / "src").glob("*.luau")}
    report = verify(text, required, expected=make_bundle(read_sources()))
    if report["errors"]:
        print("\n".join(report["errors"]))
        raise SystemExit(1)
    print("bundle modules", len(report["modules"]))
    print("bundle bytes", bundle.stat().st_size)
    print("verify PASS")


if __name__ == "__main__":
    main()