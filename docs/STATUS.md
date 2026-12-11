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
| Cursor | The last Potassium readback (previous bundle generation) showed a visible cursor in a dedicated layer above every Poncho-owned layer; its frame was non-interactive and the native cursor icon was hidden while active. Current-source physical pointer/cursor pixels remain unverified. |
| Hold actions | The sandy-pastel wash, leading edge, caption and cancel reset are implemented and fixture-tested; physical hold/release and pixels remain unverified. |
| Keybind list | The previous live generation showed the overlay outside the main window; current-source visibility and native keyboard activation still need final-build acceptance. |
| Floating overlays | Watermark, keybind list and toasts choose clear screen space outside visible Poncho windows and minimized restore handles, then reflow on movement, resize, minimize and restore. Toast overflow queues older entries without advancing their visible durations. Local contracts cover these paths; pixel inspection remains blocked. |
| Viewports | Drag orbit, wheel zoom, closer fit and ownership cleanup pass focused contracts; physical pointer behavior and rendered avatar framing remain unverified. |
| Descriptions | Explicit information-i behavior and `SetTooltip` refresh are fixture-tested; verify the real pointer event path and final screenshot. |
| Media and previews | Audio lifecycle and visual-clone sanitization are fixture-tested; native local asset permissions and actual viewport/audio behavior remain acceptance checks. |
| Current-source local gate | Pinned Lune 0.11.2 gate passes: 19 Python tests, 14 offline fixture files, 140 integrated core cases, 63 compiled Luau files, and source-generation stability. Current hashes and exact report are in `dist/manifest.json`. |
| Current-source live UI | Not run: final local CI passed, but the subsequent Potassium preflight found the attached client on a different place than the approved baseplate. No current-source stage or load was dispatched. |
| Prior-generation live UI | `PonchoDemo-Polish-v2` was byte-verified and ran on the approved baseplate, printing `PONCHO_MODEL_READY 92 145 21`; its readback showed one root/window, 145 widgets, visible keybind/watermark clear of the main window, cursor above Poncho-owned layers, zero errors/overlaps/containment, `ReadOnly = true`, and `GameplayCalls = false`. This does not certify the current source hash. |
| Visual quality | `potagent shot` fails with `no window for process RobloxPlayerBeta`. Pixel review is blocked, not passed. |
| Publication | PR #1 remains the feature-branch path and stays open. Verify remote checks and fresh review against the exact pushed head; no merge/release is claimed. |

## Review state

The initial PR review at `98c5cb2` contained 66 inline comments; 63 were addressed and three verified already safe/stale. The follow-up review on `a698af369238344e329f06af4e2a348c296a21dd` requested 25 changes; all were fixed with regressions and the pinned gate passed at the resulting `678b0be` generation. Those historical reviews do not cover the current UI-polish changes. Request and verify a fresh review on the current pushed head; no approval is claimed.

## Distribution status

Source and examples are in PR #1; there is no release tag. The repository currently has no LICENSE file, so the owner still needs to choose a distribution policy before describing third-party commercial redistribution terms.

## Execution boundary

The user authorized a UI-only preview on the baseplate. The prior verified preview is `PonchoDemo-Polish-v2`; its hashes and geometry are historical evidence in `dist/manifest.json`. Before staging the current source, preflight showed the attached Potassium client had switched to another place, so execution stopped and no current-source payload was staged or loaded. A fresh approved baseplate session is needed for current-source live acceptance. The earlier screenshot attempt found no `RobloxPlayerBeta` window; pixel and physical-input acceptance remain pending.

## Evidence policy

Local Lune fixtures, native Roblox API tests, actual filesystem tests, physical-input checks and pixel inspection are separate evidence levels. Reports identify their source generation and any isolated transports. A previous generation's pass does not certify a newer build. APIs exposed but not enabled in the sample do not count as demonstrated features.

## Runtime scope

Poncho owns its GUI, callbacks, local assets and preview clones. It does not modify gameplay cameras, movement, remotes or anti-cheat state. Floating collision checks cover Poncho-owned windows, minimized restore handles and extras, not arbitrary unrelated game UI or script hooks. Viewport imports must clone and sanitize visual sources rather than mutating the world.
