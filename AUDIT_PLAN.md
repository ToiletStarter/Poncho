# Poncho audit and product acceptance

## Target

One deterministic executable Luau bundle, Potassium-native and UI-only. Preserve the builder API. The reference direction is graphite/charcoal dark dashboards plus compact game-menu control density: layered neutral surfaces, thin borders, medium typography, measured spacing, restrained accents, functional right-click actions and no proprietary assets. No hooks, gameplay automation, remote calls, movement writes, anti-cheat evasion or network identity collection belong in the library.

## Required gates

1. Reproduce confirmed failures before changing their implementations; distinguish fixture, native and physical-pointer evidence.
2. Test every production module and compile every source/test/generated artifact. Validate deterministic module closure and exact bundle/source hashes.
3. Verify central input dispatch through real consumers: move, release, cancel, focus loss, touch identity, rapid rebind and destruction.
4. Verify profile validation, exact native read-back, autoload, list/duplicate/delete, migration, rollback, callback coherence and failure teardown.
5. Verify custom factories, partial destruction, bounded errors and resource baselines over repeated lifetimes.
6. Capture executor globals once behind a capability adapter; gate optional clipboard/local-asset features and expose honest diagnostics.
7. Provide public flag access/subscriptions, dependent controls and consumer cleanup scopes. Silent setters suppress user callbacks, not dependency coherence.
8. Provide original graphite styling and optional sidebar navigation without breaking existing tabs, responsive content, resize, minimized geometry or persistence.
9. Run the complete final staged generation serially in a verified Potassium client. Record unique run ID and source hash; reject stale result files.
10. Inspect actual rendered pixels and exercise physical navigation, resize, dropdown, color, keyboard and teardown. Fix observed defects before release.
11. Finish independent spec review followed by code-quality review. Reconcile every returned finding before the final integrated rerun.
12. Update audit, README, design/API examples and verification; synchronize sibling handoff and executor copies with matching hashes. No Git/PR is possible unless an authorized repository/remote is provided.

## Exclusive implementation ownership

- Parent: Core, Window, Layout, Theme, Settings, ContextMenu, RuntimeAdapter, build tools, final docs, staging, all live operations and the combined acceptance run.
- Widget/input worker: Input, Widgets and new uniquely named offline/native tests only; preserve coordinate-first Drag callbacks and existing dependency APIs.
- Lifecycle worker: Runtime, Signal, Animation, Toast and new uniquely named offline/native tests only.
- Config worker: Config and new uniquely named offline/native tests only; preserve the captured RuntimeAdapter transport.

Workers do not edit generated files, shared tests, docs or other owned sources; no recursive delegation or live client mutation. Freeze all writers before staging the final generation. Parent re-runs and reads exact artifacts rather than accepting self-reported success.

## Initial evidence

The parent reproduced six pointer failures and repaired them: the strict consumer harness now passes all six. Core startup-profile cases pass 8/8, custom-widget cases 10/10, popup cases 2/2. New adapter cases pass 5/5, captured Config transport passes its explicit fixture, and public product cases pass 4/4. A current-generation live checkpoint (`audit-74489451fbbc`) returned 56/56 checks including seven suite runners, with source hash `92a92260aa24751310d9b85398e73d673163f491b81d084dac4320b0382f8523`. These are checkpoint results, not proof for later edits or final aesthetics.
