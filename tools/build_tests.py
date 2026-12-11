from hashlib import sha256
from pathlib import Path
import argparse
import json
from bundle import ROOT, make_bundle, read_sources


def make_contracts(sources, only=None):
    digest = sha256("\n".join(name + "\n" + sources[name] for name in sorted(sources)).encode()).hexdigest()
    mapping = {"lifecycle": "Ownership", "input": "Input", "animation": "Animation", "config": "Config", "ui": "Core", "interaction": "Core", "review": "Core", "window": "Core", "core_edges": "Core", "widget_edges": "Core", "runtime_edges": "Core", "config_edges": "Core", "window_polish": "Core", "search_polish": "Core", "style_polish": "Core", "radial_picker": "Core", "widget_ux": "Core", "extras": "Core", "window_ux": "Core", "interaction_polish": "Core"}
    if only:
        unknown = set(only) - set(mapping)
        if unknown:
            raise ValueError("unknown contract suites: " + ", ".join(sorted(unknown)))
        mapping = {name: module for name, module in mapping.items() if name in only}
    suites = []
    for name, module in mapping.items():
        path = ROOT / "tests" / f"{name}_contract.luau"
        if not path.is_file():
            raise FileNotFoundError("required contract suite is missing: " + str(path))
        suites.append((name, module, path.read_text(encoding="utf-8")))
    prelude = '''local __resultWriter = writefile
local __nativeEnvironment = getgenv()
local __testEnvironment = {__PONCHO_TEST_RUN = __nativeEnvironment.__PONCHO_TEST_RUN}
local function getgenv() return __testEnvironment end
local __testWarnings = {}
local function warn(...)
    local parts = {}
    for index = 1, select("#", ...) do parts[index] = tostring(select(index, ...)) end
    __testWarnings[#__testWarnings + 1] = table.concat(parts, " ")
end
local __files = {}
local __clipboard = ""
local function writefile(path, value) __files[path] = value end
local function readfile(path) assert(__files[path] ~= nil, "file not found"); return __files[path] end
local function isfile(path) return __files[path] ~= nil end
local function makefolder() end
local function isfolder() return true end
local function delfile(path) __files[path] = nil end
local function listfiles(folder)
    local result = {}
    for path in pairs(__files) do
        if path:sub(1, #folder + 1) == folder .. "/" then result[#result + 1] = path end
    end
    return result
end
local function setclipboard(value) __clipboard = value end
local function getclipboard() return __clipboard end
'''
    entry = '''local __results = {}
local __context = {modules = {}, test = function(name, callback)
    local started = os.clock()
    local warningStart = #__testWarnings
    local ok, detail = xpcall(callback, debug.traceback)
    task.wait()
    if ok and #__testWarnings > warningStart then ok = false; detail = table.concat(__testWarnings, "\\n", warningStart + 1) end
    __results[#__results + 1] = {Name = name, Passed = ok, Detail = ok and "" or tostring(detail), Seconds = os.clock() - started}
    print(ok and "PONCHO_CONTRACT_CASE_PASS" or "PONCHO_CONTRACT_CASE_FAIL", name, ok and "" or detail)
end}
for name in pairs(__factories) do __context.modules[name] = __require(name) end
'''
    for name, module, source in suites:
        entry += f'local __suite_{name} = (function()\n{source}\nend)()\n'
        entry += f'__context.test({json.dumps(name + " suite runner")}, function() __suite_{name}(__require({json.dumps(module)}), __context) end)\n'
    entry += f'local __passed, __failed = 0, 0\nfor _, result in ipairs(__results) do if result.Passed then __passed += 1 else __failed += 1 end end\nlocal __report = {{SourceHash = "{digest}", Run = getgenv().__PONCHO_TEST_RUN, Passed = __passed, Failed = __failed, Results = __results, ConfigTransport = "isolated in-memory fixture", EnvironmentTransport = "isolated test singleton state", PlaceId = game.PlaceId}}\n'
    entry += '''local __run = tostring(getgenv().__PONCHO_TEST_RUN or "unidentified")
__resultWriter("PonchoContracts-" .. __run .. ".json", game:GetService("HttpService"):JSONEncode(__report))
print("PONCHO_CONTRACTS_RESULT", __run, __passed, __failed)
'''
    return prelude + make_bundle(sources, entry.rstrip()), {"source_hash": digest, "suites": [name for name, _, _ in suites]}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=ROOT / "dist" / "PonchoContracts.luau")
    parser.add_argument("--only", nargs="*")
    parser.add_argument("--check", action="store_true")
    arguments = parser.parse_args()
    text, report = make_contracts(read_sources(), arguments.only)
    if arguments.check:
        if not arguments.output.is_file() or arguments.output.read_text(encoding="utf-8") != text:
            raise SystemExit("contract artifact is stale; run python tools/build_tests.py")
    else:
        arguments.output.parent.mkdir(parents=True, exist_ok=True)
        arguments.output.write_text(text, encoding="utf-8", newline="\n")
    print(json.dumps({"output": str(arguments.output), "checked": arguments.check, **report}))


if __name__ == "__main__":
    main()
