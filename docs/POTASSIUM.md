# Potassium adapter and compatibility boundary

Poncho runs on Roblox UI and standard Roblox services; Potassium-specific capabilities are optional and discovered through a single captured adapter. `RequirePotassium = true` rejects non-Potassium initialization when the caller needs that guarantee. Otherwise unsupported features return a reason rather than calling a missing global.

The public contract was checked against the official Potassium API documentation on 2026-12-08; the source describes itself as current and subject to change. Re-check the upstream page when supporting a new executor/version; a capability name or signature is not a permanent compatibility guarantee.

## Capabilities used by Poncho

| Capability | Use | Fallback/limit |
| --- | --- | --- |
| `identifyexecutor` | Adapter identity/version for `RequirePotassium` and bounded diagnostics | `Unknown` identity if unavailable; capability flags do not imply permission or success |
| `getgenv` | Resolve session/config namespace and captured executor functions | Explicit injection / available environments; session isolation can use `SessionKey = false` |
| `gethui` | Parent the owned ScreenGui outside normal game-script GUI discovery | `CoreGui` fallback when no valid parent is returned |
| `readfile`, `writefile`, `isfile`, `isfolder`, `makefolder`, `listfiles`, `delfile` | Persist validated profile JSON and workspace-local asset data/references in the Potassium workspace | Each operation is independently guarded. Profile JSON writes are read back before success is reported; the embedded radial color-wheel PNG is written and then registered without a separate read-back. No filesystem API means persistence actions fail clearly |
| `getcustomasset` | Register a validated workspace-local image/audio/wheel path and obtain a Roblox content ID | `RuntimeAdapter:Asset` validates path safety but does not independently call `isfile`; missing-file detail therefore depends on the executor's `getcustomasset` response. Missing capability or registration failure is returned; the radial picker keeps a procedural fallback |
| `setclipboard` | Explicit user-invoked copy/export convenience | Optional. Clipboard read is a separate capability and is never assumed from write access |
| `getclipboard` | Explicit user-invoked paste/import convenience | Optional; text import remains available through the public API |
| `isrbxactive` | Expose the optional `WindowFocus` capability through `RuntimeAdapter:IsActive()` | It does not currently gate cursor or audio. The cursor restores native state on Roblox `WindowFocusReleased`; audio requires a visible interface and loaded content |

Poncho does not use the Drawing API, keypress/mouse simulation, remote firing, metamethod/function hooks, `getgc`, hidden-property access, or game-state mutation. There is no network fetch, media scraping, anti-cheat bypass, or dependency download in the library.

## Documented API facts relied on

- Potassium documents `gethui(): Instance` as returning a container described as hidden from game scripts. The library owns only its created ScreenGui beneath that container; it does not claim absolute invisibility or anti-cheat protection.
- `readfile(file)` and `writefile(file, contents)` operate on paths rooted in the Potassium workspace folder. Poncho therefore accepts validated workspace-relative asset paths, not arbitrary host filesystem paths.
- `getcustomasset(filepath)` takes a workspace-relative path and returns an asset ID. It does not download a missing caller-provided file; callers must place permitted local media in the workspace first. The embedded radial color wheel is a separate bundled PNG that Poncho writes before registering it.
- The official introduction says the API follows the UNC standard with Potassium-specific changes and that documentation can change.

## Trust and failure handling

Executor globals are privileged capabilities. Poncho captures each available callable once at adapter construction and keeps their usage narrow. Capability detection is not equivalent to a successful operation: filesystem, clipboard, asset registration, or parenting calls can still fail. Errors are returned to the caller/diagnostics; the library does not retry unsafe operations or conceal failures behind a fabricated success state.

Profile names/paths and local asset paths are validated before transport. Profile JSON uses a bounded versioned envelope and read-back verification; the embedded radial color-wheel PNG does not receive a separate read-back. Local media paths reject absolute paths, traversal, ambiguous Windows names and remote URLs. `getcustomasset` receives only a validated path in the workspace namespace, and `RuntimeAdapter:Asset` delegates missing-file/registration detail to the executor rather than independently checking existence.

The developer diagnostics expose capability booleans and bounded library errors, not tokens, process identity, local IP/MAC/DNS, remote-call history, or arbitrary executor environment contents.

## Upstream reference

- [Potassium documentation introduction](https://docs.potassium.pro/api-reference/introduction)
- [gethui](https://docs.potassium.pro/api-reference/Instance%20Library/gethui)
- [getcustomasset](https://docs.potassium.pro/api-reference/Instance%20Library/getcustomasset)
- [readfile](https://docs.potassium.pro/api-reference/FileSystem%20Library/readfile)
- [writefile](https://docs.potassium.pro/api-reference/FileSystem%20Library/writefile)

See also the source-level adapter, `src/RuntimeAdapter.luau`, the capability inventory in `docs/COMPONENTS.md`, and the limits/evidence labels in `docs/TESTING.md`.
