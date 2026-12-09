# Potassium adapter and compatibility boundary

Poncho runs on Roblox UI and standard Roblox services; Potassium-specific capabilities are optional and discovered through a single captured adapter. `RequirePotassium = true` rejects non-Potassium initialization when the caller needs that guarantee. Otherwise unsupported features return a reason rather than calling a missing global.

The public contract was checked against the official Potassium API documentation on 2026-12-08; the source describes itself as current and subject to change. Re-check the upstream page when supporting a new executor/version; a capability name or signature is not a permanent compatibility guarantee.

## Capabilities used by Poncho

| Capability | Use | Fallback/limit |
| --- | --- | --- |
| `identifyexecutor` | Adapter identity/version for `RequirePotassium` and bounded diagnostics | `Unknown` identity if unavailable; capability flags do not imply permission or success |
| `getgenv` | Resolve session/config namespace and captured executor functions | Explicit injection / available environments; session isolation can use `SessionKey = false` |
| `gethui` | Parent the owned ScreenGui outside normal game-script GUI discovery | `CoreGui` fallback when no valid parent is returned |
| `readfile`, `writefile`, `isfile`, `isfolder`, `makefolder`, `listfiles`, `delfile` | Persist validated profile JSON and imported local asset references in the Potassium workspace | Each operation is independently guarded. Writes are read back before success is reported; no filesystem API means persistence actions fail clearly |
| `getcustomasset` | Register an already-present workspace-local image/audio/wheel file and obtain a Roblox content ID | Missing capability or file is reported; radial picker keeps a procedural fallback |
| `setclipboard` | Explicit user-invoked copy/export convenience | Optional. Clipboard read is a separate capability and is never assumed from write access |
| `getclipboard` | Explicit user-invoked paste/import convenience | Optional; text import remains available through the public API |
| `isrbxactive` | Avoid cursor/audio work when the executor reports Roblox is unfocused | Optional. Absence is not treated as proof the window is focused |

Poncho does not use the Drawing API, keypress/mouse simulation, remote firing, metamethod/function hooks, `getgc`, hidden-property access, or game-state mutation. There is no network fetch, media scraping, anti-cheat bypass, or dependency download in the library.

## Documented API facts relied on

- Potassium documents `gethui(): Instance` as returning a container described as hidden from game scripts. The library owns only its created ScreenGui beneath that container; it does not claim absolute invisibility or anti-cheat protection.
- `readfile(file)` and `writefile(file, contents)` operate on paths rooted in the Potassium workspace folder. Poncho therefore accepts validated workspace-relative asset paths, not arbitrary host filesystem paths.
- `getcustomasset(filepath)` takes a workspace-relative path and returns an asset ID. It does not download a missing file; the user must place permitted local media in the workspace first.
- The official introduction says the API follows the UNC standard with Potassium-specific changes and that documentation can change.

## Trust and failure handling

Executor globals are privileged capabilities. Poncho captures each available callable once at adapter construction and keeps their usage narrow. Capability detection is not equivalent to a successful operation: filesystem, clipboard, asset registration, or parenting calls can still fail. Errors are returned to the caller/diagnostics; the library does not retry unsafe operations or conceal failures behind a fabricated success state.

Profile names/paths and local asset paths are validated before transport. Config files use a bounded versioned JSON envelope and read-back verification. Local media paths reject absolute paths, traversal, ambiguous Windows names and remote URLs. `getcustomasset` receives only a validated path in the workspace namespace.

The developer diagnostics expose capability booleans and bounded library errors, not tokens, process identity, local IP/MAC/DNS, remote-call history, or arbitrary executor environment contents.

## Upstream reference

- [Potassium documentation introduction](https://docs.potassium.pro/api-reference/introduction)
- [gethui](https://docs.potassium.pro/api-reference/Instance%20Library/gethui)
- [getcustomasset](https://docs.potassium.pro/api-reference/Instance%20Library/getcustomasset)
- [readfile](https://docs.potassium.pro/api-reference/FileSystem%20Library/readfile)
- [writefile](https://docs.potassium.pro/api-reference/FileSystem%20Library/writefile)

See also the source-level adapter, `src/RuntimeAdapter.luau`, the capability inventory in `docs/COMPONENTS.md`, and the limits/evidence labels in `docs/TESTING.md`.
