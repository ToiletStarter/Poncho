# Development status

Poncho is undergoing a substantial UI and developer-tooling revision. This repository is the development home, not a declaration that the current live preview satisfies every acceptance criterion.

## Current direction

- Near-black and white default styling with restrained semantic color and additional configurable themes.
- Separate rounded, text-sized highlights for the active main tab and selected child. A vertical stem and horizontal branches connect the child navigation. No enclosing group-wide bubble.
- Search slides left from its magnifier within the titlebar. Blank search does not display an empty detached results menu.
- Descriptions appear only when hovering an explicit information i; normal option, row and control hover must not show them.
- Stable hover contrast without button translation, smooth sliders with a growing drag thumb, glowing timed-hold feedback and a radial HSV picker.
- TV-style open/close, full minimize/hide and reliable RightShift restoration.
- Explicitly owned cursor, watermark, binding list, diagnostics, media and visual-only 3D preview helpers.

## Acceptance that remains open

| Area | Required proof |
| --- | --- |
| RightShift | The default visibility binding and processed-input handler are covered in fixtures; the user's report remains unresolved until the real application event path is exercised on the final build. |
| Navigation | Separate parent/child text pills and branch connectors are implemented and fixture-tested; final rendered layout must still be captured and inspected. |
| Cursor | The owned black/white cursor is enabled in the component model and offline lifecycle-tested; final rendered position/hit-test and native-icon restoration must be inspected. |
| Hold actions | The advancing wash/halo/caption and cancel reset are implemented and fixture-tested; inspect real held and released pixels on the final build. |
| Descriptions | Explicit information-i behavior and `SetTooltip` refresh are fixture-tested; verify the real pointer event path and final screenshot. |
| Media and previews | Audio lifecycle and visual-clone sanitization are fixture-tested; native local asset permissions and actual viewport/audio behavior remain acceptance checks. |
| Current-source local gate | Pinned Lune 0.11.2 gate passes after the 25-comment review fixes: 18 Python tests, 14 offline fixture files, 128 integrated core cases, 63 compiled Luau files, and source-generation stability. Exact source/artifact hashes are in `dist/manifest.json`. |
| Native contracts and file smoke | The last c7369a3 demo ran, but it is not this source hash. Client `30852` returned no console/DataModel output after a tagged read-only preflight, even after `potagent load`; final native tests require a usable in-game session. |
| Visual quality | `potagent shot` fails with `no window for process RobloxPlayerBeta`, and computer-use capture fails during backend session setup. Pixel review is blocked, not passed. |
| Publication | Post-review source head `678b0becb4b0485d41f95e37bb29f3b5de542b4f` is pushed; both GitHub `verify` jobs passed at that exact SHA. CodeRabbit was requested on this head and has not returned a review yet. PR #1 remains open. |

## Review state

The initial PR review at commit `98c5cb2` contained 66 inline comments; 63 were fixed and three verified already safe/stale. The fresh review on `a698af369238344e329f06af4e2a348c296a21dd` requested changes with 25 inline comments. All 25 were fixed locally with focused regressions and the post-review pinned gate passes. Follow-up commit `678b0becb4b0485d41f95e37bb29f3b5de542b4f` is pushed with both `verify` checks green. A new CodeRabbit review was requested on that exact head and remains pending; no approval is claimed.

## Distribution status

Source and examples are in PR #1; there is no release tag. The repository currently has no LICENSE file, so the owner still needs to choose a distribution policy before describing third-party commercial redistribution terms.

## Execution boundary

The post-review pinned local gate and GitHub checks pass on source commit `678b0be`. The user authorized a UI-only preview; the last c7369a3 showcase predates these fixes. Current client `30852` returns no DataModel/output even after `potagent load`; `potagent shot` finds no RobloxPlayerBeta window, and computer-use capture cannot start. Do not infer current-source native or pixel acceptance from the earlier preview; resume when a usable verified client/window is available.

## Evidence policy

Local Lune fixtures, native Roblox API tests, actual filesystem tests, physical-input checks and pixel inspection are separate evidence levels. Reports identify their source generation and any isolated transports. A previous generation's pass does not certify a newer build. APIs exposed but not enabled in the sample do not count as demonstrated features.

## Runtime scope

Poncho owns its GUI, callbacks, local assets and preview clones. It does not modify gameplay cameras, movement, remotes or anti-cheat state. Collision avoidance applies to cooperating UI or explicitly supplied GUI rectangles, not arbitrary script hooks. Viewport imports must clone and sanitize visual sources rather than mutating the world.
