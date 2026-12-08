from pathlib import Path
import argparse

ROOT = Path(__file__).resolve().parents[1]


def make_bundle(sources, entry="return __require('Init')"):
    parts = [
        "local __factories = {}",
        "local __cache = {}",
        "local __loading = {}",
        "local function __require(name)",
        "    if __cache[name] ~= nil then return __cache[name] end",
        "    assert(not __loading[name], 'Poncho dependency cycle: ' .. tostring(name))",
        "    local factory = __factories[name]",
        "    assert(factory, 'Poncho module not found: ' .. tostring(name))",
        "    __loading[name] = true",
        "    local value = factory(__require)",
        "    __loading[name] = nil",
        "    __cache[name] = value",
        "    return value",
        "end",
    ]
    for name in sorted(sources):
        parts.extend([f"__factories[{name!r}] = function(require)", sources[name].rstrip(), "end"])
    parts.append(entry)
    return "\n".join(parts) + "\n"


def read_sources():
    return {path.stem: path.read_text(encoding="utf-8") for path in sorted((ROOT / "src").glob("*.luau"))}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    arguments = parser.parse_args()
    sources = read_sources()
    output = ROOT / "dist" / "Poncho.luau"
    expected = make_bundle(sources)
    if arguments.check:
        if not output.is_file() or output.read_text(encoding="utf-8") != expected:
            raise SystemExit("bundle artifact is stale; run python tools/bundle.py")
    else:
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(expected, encoding="utf-8", newline="\n")
    print(output)
    print("modules", len(sources))


if __name__ == "__main__":
    main()