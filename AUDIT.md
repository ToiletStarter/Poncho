# Poncho 2.1 audit

## Verdict

The original candidate had genuine interaction and release-integrity defects, not merely missing polish. Its strict pointer harness failed all six cases, and its sibling handoff was an older artifact. The current candidate repairs those defects, adds a coherent Potassium boundary and developer API, and introduces the requested graphite dark-dashboard direction.

This is a release candidate, not a declared visual 10/10. The current source passes the final local gate and current-generation native contracts. The user resumed execution and requested the complete component model, which is loaded for critique. Host pixel capture remains blocked; keep the model open rather than replacing it with unrelated test UIs.

## Audit universe and provenance

- Canonical development tree: `ponchostuff/src/`.
- Distribution: one deterministic executable `dist/Poncho.luau`.
- Generated native contracts: `dist/PonchoContracts.luau`.
- Original sibling handoff: `../Poncho.luau`, observed as an older 102,910-byte bundle before synchronization.
- Eighteen current source modules were inspected across parent and bounded independent reviews. Tests, tooling, README, historical verification and integration reports were included.
- No Git repository or authorized remote exists here. No commit, push, PR, CI deployment or published-artifact claim is made.
- Historical review findings were rechecked against changing source. A stale-bundle observation made during implementation is not evidence that the final rebuilt bundle is stale.

## Architecture breakdown

| Module | Responsibility | Audit result / acceptance boundary |
| --- | --- | --- |
| `Core` | Construction, global state, public facade, persistence orchestration | Owner-backed bootstrap and unload; typed flag facade; dependency notifications; profile-state rollback; metadata autosave |
| `Ownership` | Single destruction authority | Dedupe, keyed replacement, reentrant teardown and destroy-during-replacement regressions |
| `Runtime` | On-demand timer/motion clock | Finite delta handling, job error isolation, idle disconnection and owner cancellation |
| `Signal` | Event subscriptions and waiters | Waiters resume with nil on destruction; disconnect suppresses not-yet-started delivery |
| `RuntimeAdapter` | Captured executor capability boundary | Identity/version, optional capabilities, explicit adapters, controlled clipboard/local assets |
| `Input` | Shared normalization, binds, capture and gestures | Strict native-like pointer contract; malformed chord rejection; capture/mode/blur regression coverage |
| `Window` | Shell, tabs/subtabs, layout and geometry | Responsive sidebar or tabs; scale-aware resize; stable titlebar; hidden-state inheritance; recoverable custom reflow |
| `Layout` | Typography, borders, corners and measurement | Initial style application; zero-radius recovery; bounded measurements; wrapped label sizing |
| `Theme` | Semantic tokens and appearances | Atomic validation, unchanged-role suppression, one notification per import/preset transaction |
| `Widgets` | Value and interaction handles | Toggle/button/slider/dropdown/color/keybind/input/label; validation, silent setters, dependencies and tooltip updates |
| `Popup` | One active transient surface | Ownership, current-viewport reflow, clamping, safe replacement and throwing-close cleanup |
| `ContextMenu` | Right-click value/actions/binding editing | Applicability filters and owned registration tokens; callback errors reach diagnostics |
| `Config` | Paths, schema, JSON and native transport | Verified writes, schema limits, Windows list paths/case aliases, profile operations and existing-target autoload |
| `Settings` | Real profile/appearance/input controls | Actual persistence and style callbacks; text import when clipboard read is absent; explicit partial-delete reporting |
| `Animation` | Tweens, springs, sequences, parallax and orbit | Owner cancellation, typed springs, external sequence replacement and callback-failure policy |
| `Toast` | Owned notification cards | Existing cap/priority/color/scale contracts; no independent new renderer or fabricated metrics |
| `Util` | Pure helpers and GUI construction | Shared finite/color/creation helpers; owned buttons disable Roblox automatic tint |
| `Init` | Bundle entry | Minimal facade; no second lifecycle registry |

## Confirmed findings and remediation

### P0: pointer producer/consumer contract mismatch

`Input:Drag` emits coordinates first; several consumers expected an InputObject. Native input was also queried for invented pointer members. Drag, resize, slider movement, color movement and hold release were affected.

Repair: preserve one coordinate-first contract, use native touch object identity, restrict optional fixture IDs to raw table fields, adapt actual consumers, and distinguish cancellation from genuine hold release. Color gestures are owned by the popup. The parent observed RED 0/6 followed by GREEN 6/6 in the strict integration harness.

### P0: stale one-file release could hide source repairs

The old sibling bundle and intermediate generated files did not necessarily contain current modules or implementations. Merely finding factory names could not detect stale bodies.

Repair: deterministic body comparison, read-only builder `--check`, fail-closed suite selection, and a local generation-stability gate. The current check validates exact source-to-bundle equality. Final artifact hashes live in `VERIFICATION.md` and the generated report, not in an assumed version label.

### P1: keyed cleanup could acquire two owners for one key

Evidence: `src/Ownership.luau:49`. An old destructor could reenter keyed registration during replacement, or destroy the scope before the outer registration completed.

Repair: reserve the replacement key during old cleanup, release rejected reentrant resources, and recheck scope destruction before adopting the replacement. Both failures were reproduced and are now regression cases.

### P1: invalid profile application retained rejected Config metadata

Evidence: `src/Core.luau:517` and `:575`. Earlier code restored the profile name but retained the rejected target's values/metadata/migration. It also ignored a failed pending save before switching.

Repair: refuse a switch after failed flush, preserve/restore the complete Config state on application failure, return the actual load reason rather than a file path, close transient input state, and reconcile state subscribers after a successful commit. A custom setter that rejects rollback is a second failure path: returned false is checked as well as thrown errors, the result explicitly reports incomplete rollback, and surviving widget state is read back rather than fabricating restored values. Final quality review also reproduced unprotected custom serialization before/after setters. Serializers/getters are now protected in preflight, post-set commit capture, save and export; post-set serialization failure uses the same rollback path and cannot strand `Applying` or permanently suppress future notifications/autosaves.

### P1: serialized Toggle bindings were not validated atomically

Evidence: `src/Widgets.luau:313`. Invalid keys/modes could pass validation and silently remove or corrupt a binding.

Repair: normalize/validate the full binding record before mutation. Tests reject invalid keys and modes without changing the Toggle value, mode or serialized key.

### P1: user input validators could escape public setters

Evidence: `src/Widgets.luau:727`. A throwing validator could escape both `Set` and focus commit.

Repair: protected validation returns `false, reason`, preserves stored text and restores rejected edits. Native-ready tests use `CaptureFocus`/`ReleaseFocus`, not a nonexistent `RBXScriptSignal:Fire` method.

### P1: destroyed dependency sources left stale visible controls

Evidence: `src/Core.luau:204`, `src/Widgets.luau:117` and unregistering paths.

Repair: internal dependency notifications include silent updates, committed profiles and source removal. User callbacks are not fired merely because a source was destroyed. Hidden controls cancel transient gestures/captures; disabled inputs cannot commit user edits.

### P1: clocks and sequence ownership had lifecycle edge failures

Evidence: `src/Runtime.luau`, `src/Signal.luau` and `src/Animation.luau`.

Repair: nonfinite deltas do not poison time, error-reporter failures do not stop sibling jobs, destroyed signal waiters are released, external tween replacement cancels its owning sequence, and sequence callback failure cancels later work with an exposed error and diagnostic sink.

### P2: appearance changes amplified callback work

Evidence: `src/Theme.luau:60` and `:84`. One preset previously emitted once per role, causing redundant widget work. The independent probe delivered 2,100 callbacks to 100 listeners for 21 roles.

Repair: validate first, apply changed roles in a batch, scan bindings once, then notify observers once. The local budget test verifies one delivery per observer and no repeated work for an unchanged preset. This is not an FPS benchmark.

### P2: layout state could drift or remain locked

Evidence: `src/Window.luau:101`, `src/Layout.luau` and `src/Widgets.luau:759`.

Repair: later custom refresh errors cannot leave `Reflowing` stuck; initial factory reflow still fails transactionally. Window construction now uses an ownership-backed transaction too: an invalid late option cannot strand its root, bindings or service listeners. New strokes honor configured intensity, automatic corners created at radius zero can be restyled, wrapped labels are measured instead of requiring guessed heights, and active tooltip edits update immediately.

### P2: Windows filesystem edge cases

Evidence: `src/Config.luau:591`, `:651` and `:778`.

Repair: recognize direct profile names from absolute mixed-case Windows paths, reject markerless future numeric schemas, reject case-only duplicate aliases before writing, and refuse autoload markers for nonexistent profiles. Startup falls back when an old dangling target exists. Settings report marker-clear partial failure rather than fabricating success.

### P2: metadata and extension lifetimes were inconsistent

Evidence: `src/Core.luau:233`, `:440`, `src/ContextMenu.luau` and settings.

Repair: menu/theme changes request debounced persistence, constructor initialization does not schedule partial boot saves, context registrations return idempotent removal handles, applicability is explicit, and removed actions cannot remain live in a stale popup.

## Added usable surface

- Captured Potassium adapter with honest capabilities and optional strict executor requirement.
- Runtime-typed flag getters/setters/subscriptions, independent of persistence envelopes.
- Declarative dependent controls, consumer cleanup scopes and unload hooks.
- Isolated session keys for multiple consumers.
- Responsive sidebar navigation over the same existing tab/page objects.
- Graphite/Slate/Classic appearances and monochrome window chrome.
- Local asset registration with path restrictions.
- Owned/filterable context extensions.
- Bounded measurement diagnostics and real auto-height labels.
- An original UI-only showcase with real controls, profiles, search, motion and status—not fabricated dashboard data.

## Runtime cost map

- Input normalization is event-driven. Bind matching scans registered bindings on input events, not all game descendants per frame.
- Motion and timers share one on-demand Heartbeat connection. Native TweenService is a separate engine facility.
- Theme changes are event-driven and batched. Measurement caching is per library and capped at 256 entries; very long strings are not retained in that cache.
- Popup/search/dropdown construction is on demand. Very large option lists are still materialized rather than virtualized; no unlimited-list performance guarantee is made.
- The settings diagnostics still use a throttled shared job. Showcase overview counters only collect while that page/window is visible.
- No world scan, network request, remote replay, gameplay hook or telemetry upload is introduced by the source.

## Deliberate contracts and limits

- Native tweens own their complete goal set. Overlapping one property cancels that composite tween; callers needing independent cancellation should use separate calls. Springs remain property-scoped.
- Disconnect suppresses not-yet-started Signal deliveries. Signal destruction releases waiters with nil. This policy is explicit rather than claiming snapshot-delivery semantics.
- A custom persistent widget must implement the documented value/validation contract and own its external resources. Arbitrary untracked resources or a destructor that never returns cannot be recovered automatically.
- Native test-generation config transport is an explicit in-memory fixture. Real native file persistence is proven only by the separately labeled smoke runs.
- Keyboard/mouse and fixture touch coverage are not physical touch/gamepad certification.

## Verification and remaining release gates

Current local gate: `reports/check-55eabb2ea61f.json`, source hash `c1d276cac97b965dfd27b010845d2ad6c0b3afc9ddefc59a0730dfabc476b2af`, 67 checks passed including 51 Luau compile targets. Per-runner behavioral results are retained without adding overlapping suites into a fake unique total.

Earlier live checkpoint: `audit-74489451fbbc`, 49 behavioral cases plus seven suite-runner checks, all green. Separate native smoke `native-audit-checkpoint-01` passed real-file save/load/autoload, duplicate/list/delete and unload. Both predate later changes and are not final-generation evidence.

Spec passed, the final quality finding was repaired and independently approved, and the sibling handoff was synchronized with its backup preserved. Current Potassium run `model-preflight-fce86f59d0` passed 95 checks (83 behavioral plus 12 runners) on the exact current hash. The model presents 64 numbered samples, 109 widgets and 21 palette tokens; all five pages passed zero-overlap/containment checks. Remaining gates are current-generation native-file smoke and physical/pixel acceptance. Host capture is still unavailable, so no visual 10/10 is asserted.

Useful later additions, not falsely advertised as implemented: public Confirm/Prompt dialogs, inline field validation presentation, virtualized large lists, optional data-display primitives, and broader device/focus acceptance. They should reuse the current ownership/input/popup boundaries rather than spawn parallel widget systems.
