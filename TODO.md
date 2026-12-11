# Poncho acceptance ledger

## Implemented and exercised offline

- [x] Neutral default plus additional selectable palettes, master geometry/transparency and semantic color editors.
- [x] Separate text-sized active parent/child pills and branch connectors; no enclosing group bubble.
- [x] Inline magnifier-origin search, type-first results and shared actual-result navigation.
- [x] I-only descriptions; stationary hover and frontmost-menu/window pointer gating.
- [x] Radial HSV picker with an immediate hex field, expandable RGB/alpha controls, and fallback.
- [x] Synchronous slider values, growing captured thumb and cancellation restoration.
- [x] Sandy-pastel timed-hold wash, luminous edge/halo, contrasting caption and cancellation cleanup.
- [x] TV pinch, full hide minimize/restore, backing/outline, safe initial collision avoidance.
- [x] Full-screen cursor with native restoration, watermark, live keybind list and bounded dev tools.
- [x] Local/Roblox image/audio inputs; explicit unsupported URL handling; audio lifecycle fixes.
- [x] Sanitized player/world/model/part previews, close bounding fit, manual drag/wheel orbit, lighting and primitives.
- [x] Rain-free gray/white progress loader and manual progress API.
- [x] Separated semantic notification bubbles and owner-centered red/green warnings/confirmation.
- [x] Expanded numbered model and offline i-only/cursor/reload/cleanup fixture.
- [x] Deterministic builders, pinned portable CI, source-stability checks and stronger suite coverage.
- [x] Source/tests/examples/docs are managed on the existing `feat/qol-polish` PR #1; publication checks stay separate from merge/release.
- [x] Detailed API, theming/token and Potassium capability-boundary documentation grounded in the implemented interfaces and official docs.

## Final release gates

- [x] Reconcile the 66 findings from the initial CodeRabbit review against the implementation commit; 63 were fixed and three verified already-safe/stale.
- [x] Reconcile the 25 additional inline comments from the fresh review on `a698af3` (review state: changes requested); all were verified and fixed locally with focused regressions.
- [x] Regenerate bundle/contracts and pass the pinned local gate: 19 Python tests, 14 offline fixture files, 140 integrated core cases, and 63 compiled Luau files. Current module/contract hash: `b571628f564a2c9d0d3a436812d0d43ebf1b24f8e2834c07782a2e9abf9cbb2f`; source-tree hash: `683f6bad940e3de31572b506efb826e1fd2125d59f76d55109d381a16b6bae15`.
- [x] Stage and execute prior generation `PonchoDemo-Polish-v2`; byte-readback matched its then-current local bundle/model. This is historical live evidence only.
- [ ] Stage and execute the current source in the approved baseplate session. The latest preflight found the client on another place, so no current-source payload was written or loaded.
- [x] Prior PR head `f099d5eeaeb4dbd8de6bf8ca5dd284f95a07b999` passed both `verify` jobs at that time; this does not certify the current working tree.
- [x] Push the verified current source and docs to PR #1; exact-head `verify` checks are required before merge, and no merge/tag is authorized.
- [ ] Request and reconcile a fresh CodeRabbit review on the latest PR head; no approval is claimed.
- [ ] Verify real RightShift hide/show, text focus, minimized restore, pointer routing, drag, hold/release and cursor restoration.
- [ ] Inspect fresh current-generation pixels and physical input. `potagent shot` currently fails with `no window for process RobloxPlayerBeta`; do not claim visual acceptance from structure/fixtures.
- [ ] Choose a distribution/license policy before tagging or accepting third-party commercial redistribution; no LICENSE is currently present.
- [x] Regenerate `dist/manifest.json`, `VERIFICATION.md`, `docs/STATUS.md` and this ledger with exact local gate identity and remaining limits.

The prior verified Potassium generation printed `PONCHO_MODEL_READY 92 145 21` from `PonchoDemo-Polish-v2`; its live geometry showed one root/window, visible keybind/watermark overlays outside the main window, and a visible non-interactive cursor above Poncho-owned UI. The current source passes local tests but has not been run live: the approved baseplate was no longer attached at preflight, so execution stopped. Pixel and physical-input gates remain open. Direct YouTube/HTTP media remains rejected; collision handling includes Poncho windows, minimized restore handles and extras, not unrelated game UI.
