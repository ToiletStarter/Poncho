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
| Current-source local gate | Pinned Lune 0.11.2 gate passes: 18 Python tests, 14 offline fixture files, 127 integrated core cases, 63 compiled Luau files, and source-generation stability. Exact source/artifact hashes are in `dist/manifest.json`. |
| Native contracts and file smoke | The last c7369a3 demo ran, but it is not this source hash. The attached Potassium client is listed but returns no DataModel info/output after dispatch; final native tests must wait for a live game session. |
| Visual quality | `potagent shot` reports no RobloxPlayerBeta window; computer-use diagnostics report Windows Session 0. Pixel review is blocked, not passed. |
| Publication | Current remediation/docs are local. Push the exact tested source, verify remote SHA and CI, and request a fresh CodeRabbit review. Keep PR open; exclude private local captures, credentials and scratch artifacts. |

## Review state

The initial PR review at commit `98c5cb2` requested changes in 66 inline comments. Each was matched against current local HEAD and either fixed with regression coverage or verified as already safe/stale. The autoload-target ordering finding was already implemented and covered. No fresh CodeRabbit review or approval exists for this current local tree yet.

## Distribution status

Source and examples are in PR #1; there is no release tag. The repository currently has no LICENSE file, so the owner still needs to choose a distribution policy before describing third-party commercial redistribution terms.

## Execution boundary

The offline review and pinned gate are complete. The user authorized a UI-only preview; the last committed c7369a3 showcase was loaded, but it predates the final fixes. The attached client now has no readable DataModel and the Windows host is in Session 0, so do not dispatch again or infer final-generation native/pixel acceptance from that earlier preview.

## Evidence policy

Local Lune fixtures, native Roblox API tests, actual filesystem tests, physical-input checks and pixel inspection are separate evidence levels. Reports identify their source generation and any isolated transports. A previous generation's pass does not certify a newer build. APIs exposed but not enabled in the sample do not count as demonstrated features.

## Runtime scope

Poncho owns its GUI, callbacks, local assets and preview clones. It does not modify gameplay cameras, movement, remotes or anti-cheat state. Collision avoidance applies to cooperating UI or explicitly supplied GUI rectangles, not arbitrary script hooks. Viewport imports must clone and sanitize visual sources rather than mutating the world.
