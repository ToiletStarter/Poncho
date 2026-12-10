# Development status

Poncho is a development candidate, not a release. Local tests, live UI construction, physical input and pixel inspection are tracked as separate acceptance levels.

## Current direction

- Near-black and white default styling with restrained semantic color and additional configurable themes.
- Separate rounded, text-sized highlights for the active main tab and selected child. A vertical stem and horizontal branches connect the child navigation. No enclosing group-wide bubble.
- Search slides left from its magnifier within the titlebar. Blank search does not display an empty detached results menu.
- Descriptions appear only when hovering an explicit information i; normal option, row and control hover must not show them.
- Stationary hover contrast, synchronous slider values, growing captured thumbs, sandy-pastel timed-hold wash/caption, visible hex entry, and radial HSV controls.
- TV-style open/close, full minimize/hide and reliable RightShift restoration.
- Explicitly owned cursor, watermark, binding list, diagnostics, media and visual-only 3D preview helpers.

## Acceptance that remains open

| Area | Required proof |
| --- | --- |
| RightShift | The default visibility binding and processed-input handler are covered in fixtures; the user's report remains unresolved until the real application event path is exercised on the final build. |
| Navigation | Separate parent/child text pills and branch connectors are implemented and fixture-tested; final rendered layout must still be captured and inspected. |
| Cursor | The full-screen owned cursor is live-tested as visible in the current snapshot and fixture-tested for focus/hide restoration; physical pointer/cursor pixels remain unverified. |
| Hold actions | The sandy-pastel wash, leading edge, caption and cancel reset are implemented and fixture-tested; physical hold/release and pixels remain unverified. |
| Keybind list | The live overlay shows current key/chord, mode and active state; its eight rows were present in the current live snapshot. Physical key activation still needs event-path acceptance. |
| Viewports | Drag orbit, wheel zoom, closer fit and ownership cleanup pass focused contracts; physical pointer behavior and rendered avatar framing remain unverified. |
| Descriptions | Explicit information-i behavior and `SetTooltip` refresh are fixture-tested; verify the real pointer event path and final screenshot. |
| Media and previews | Audio lifecycle and visual-clone sanitization are fixture-tested; native local asset permissions and actual viewport/audio behavior remain acceptance checks. |
| Current-source local gate | Pinned Lune 0.11.2 gate passes: 18 Python tests, 14 offline fixture files, 135 integrated core cases, 63 compiled Luau files, and source-generation stability. Exact hashes are in `dist/manifest.json`. |
| Current-source live UI | Staged build ran in Potassium: `PONCHO_MODEL_READY 92 145 21`; follow-up snapshot reported one root/window, zero overlap/containment findings, zero errors, eight keybind rows and no gameplay calls. A local-player avatar clone is loaded on the hidden 3D-preview page with manual orbit (`AutoRotate = false`). |
| Visual quality | `potagent shot` fails with `no window for process RobloxPlayerBeta`. Pixel review is blocked, not passed. |
| Publication | PR #1 remains the feature-branch path and stays open. Verify remote checks and fresh review against the exact pushed head; no merge/release is claimed. |

## Review state

The initial PR review at `98c5cb2` contained 66 inline comments; 63 were addressed and three verified already safe/stale. The follow-up review on `a698af369238344e329f06af4e2a348c296a21dd` requested 25 changes; all were fixed with regressions and the pinned gate passed at the resulting `678b0be` generation. Those historical reviews do not cover the current UI-polish changes. Request and verify a fresh review on the current pushed head; no approval is claimed.

## Distribution status

Source and examples are in PR #1; there is no release tag. The repository currently has no LICENSE file, so the owner still needs to choose a distribution policy before describing third-party commercial redistribution terms.

## Execution boundary

The user authorized a UI-only preview. The current polished build was staged and executed in the verified Potassium baseplate client; the live model marker and structural snapshot are in `dist/manifest.json`. The host screenshot command still finds no `RobloxPlayerBeta` window, so pixel acceptance remains blocked. Keep the preview open for the user; do not infer physical input or pixel approval from this live snapshot.

## Evidence policy

Local Lune fixtures, native Roblox API tests, actual filesystem tests, physical-input checks and pixel inspection are separate evidence levels. Reports identify their source generation and any isolated transports. A previous generation's pass does not certify a newer build. APIs exposed but not enabled in the sample do not count as demonstrated features.

## Runtime scope

Poncho owns its GUI, callbacks, local assets and preview clones. It does not modify gameplay cameras, movement, remotes or anti-cheat state. Collision avoidance applies to cooperating UI or explicitly supplied GUI rectangles, not arbitrary script hooks. Viewport imports must clone and sanitize visual sources rather than mutating the world.
