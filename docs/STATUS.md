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
| RightShift | User still reports failure. Real key/event-path hide/show acceptance remains open; dispatcher-only tests are insufficient. |
| Navigation | Text-sized parent/child pills and real branch connectors must replace the enclosing container. |
| Cursor | The custom cursor must be enabled in the final model and visibly demonstrated, not just exported as an API. |
| Hold actions | Show the glowing duration wash while holding and its release/cancel reset. |
| Descriptions | Verify only the information i produces a feature description. |
| Media and previews | Verify actual permitted sources, sanitized clones and ownership cleanup. Unsupported sources must report failure rather than simulated success. |
| Complete integration | Compile and test the exact final source and deterministic bundle after all parallel work is integrated. |
| Visual quality | Inspect fresh final rendered pixels; no numerical quality claim follows from compilation or instance counts. |
| Publication | Upload reviewed source, tests, examples, builds and current API documentation; exclude private local captures, credentials and scratch artifacts. |

## Execution boundary

The user requested no further interim live execution, reloads or patches until the complete feature and polish pass is integrated and verified offline. The existing preview is intentionally left untouched during that work. Final native and pixel acceptance follows the completed integration, not an unfinished intermediate build.

## Evidence policy

Local Lune fixtures, native Roblox API tests, actual filesystem tests, physical-input checks and pixel inspection are separate evidence levels. Reports identify their source generation and any isolated transports. A previous generation's pass does not certify a newer build. APIs exposed but not enabled in the sample do not count as demonstrated features.

## Runtime scope

Poncho owns its GUI, callbacks, local assets and preview clones. It does not modify gameplay cameras, movement, remotes or anti-cheat state. Collision avoidance applies to cooperating UI or explicitly supplied GUI rectangles, not arbitrary script hooks. Viewport imports must clone and sanitize visual sources rather than mutating the world.
