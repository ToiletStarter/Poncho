import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[1]


def source_hash():
    files = sorted((ROOT / "src").glob("*.luau"))
    return hashlib.sha256("\n".join(path.stem + "\n" + path.read_text(encoding="utf-8") for path in files).encode()).hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", type=Path, default=Path.home() / "lc.exe")
    parser.add_argument("--lune", default=shutil.which("lune"))
    arguments = parser.parse_args()
    if not arguments.compiler.is_file() or not arguments.lune:
        raise SystemExit("A native Luau compiler and Lune are required; supply --compiler and --lune.")
    initial = source_hash()
    results = []

    def run(name, command):
        try:
            process = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, timeout=120)
            result = {"Name": name, "Passed": process.returncode == 0, "ExitCode": process.returncode, "Output": process.stdout + process.stderr}
        except (OSError, subprocess.TimeoutExpired) as error:
            result = {"Name": name, "Passed": False, "Output": str(error)}
        results.append(result)
        print(("PASS " if result["Passed"] else "FAIL ") + name, flush=True)
        if not result["Passed"]:
            print(result["Output"], flush=True)

    run("bundle freshness", [sys.executable, "tools/bundle.py", "--check"])
    run("contract freshness", [sys.executable, "tools/build_tests.py", "--check"])
    run("module and body verification", [sys.executable, "tools/verify_bundle.py"])
    run("bundle tooling regressions", [sys.executable, "-m", "unittest", "discover", "-s", "tests", "-p", "test_bundle.py"])
    for name in ["run", "core_review", "widget_review", "popup_review", "adapter_contract", "config_adapter", "ownership_edges", "lifecycle_edges", "product_contract"]:
        run("offline " + name, [arguments.lune, "run", "tests/offline/" + name + ".luau"])
    run("native-contract fixtures", [arguments.lune, "run", "tests/offline/run_native.luau", "window", "core_edges", "widget_edges", "config_edges", "window_polish", "search_polish", "style_polish"])
    paths = sorted(set([*ROOT.glob("src/*.luau"), *ROOT.glob("tests/**/*.luau"), *ROOT.glob("examples/**/*.luau"), *ROOT.glob("dist/*.luau")]))
    for path in paths:
        run("compile " + path.relative_to(ROOT).as_posix(), [str(arguments.compiler), "--null", str(path)])
    forbidden = []
    comments = []
    for path in sorted(ROOT.glob("src/*.luau")):
        text = path.read_text(encoding="utf-8")
        for number, line in enumerate(text.splitlines(), 1):
            if re.match(r"\s*--", line):
                comments.append(f"{path.name}:{number}")
        if re.search(r"\b(?:FireServer|InvokeServer|hookfunction|hookmetamethod|keypress|mouse1click|sethiddenproperty)\s*\(", text):
            forbidden.append(path.name)
    results.append({"Name": "UI-only source boundary", "Passed": not forbidden and not comments, "ForbiddenCallFiles": forbidden, "CommentLines": comments})
    results.append({"Name": "source generation stability", "Passed": source_hash() == initial})
    report = {"Run": "check-" + uuid.uuid4().hex[:12], "SourceHash": initial, "Passed": all(result["Passed"] for result in results), "CompiledFiles": len(paths), "Results": results}
    output = ROOT / "reports" / (report["Run"] + ".json")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2), encoding="utf-8", newline="\n")
    print(json.dumps({"Report": str(output), "Passed": report["Passed"], "CompiledFiles": report["CompiledFiles"], "SourceHash": initial}))
    raise SystemExit(0 if report["Passed"] else 1)


if __name__ == "__main__":
    main()
