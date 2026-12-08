# Potassium boundary

## Native integration

`src/RuntimeAdapter.luau` resolves the executor environment, captures UI-relevant functions once, and exposes capabilities without running privileged operations during discovery. It uses direct globals, the current function environment and the executor environment where available. Explicit adapters are supported for transport fixtures and embedding.

`RequirePotassium = true` verifies `identifyexecutor()` before building the interface. Without that option, absent optional functions are reported instead of being advertised as usable. Capability existence is not proof that an operation is permitted; saves, deletes and clipboard operations must still return or verify their actual outcome.

## UI-relevant capabilities

| Capability | Integration |
| --- | --- |
| `getgenv` | Owned rerun session, configurable `SessionKey`; `false` permits explicitly independent instances |
| `identifyexecutor` | Executor/version diagnostics and optional Potassium precondition |
| `gethui` | Root parenting, with CoreGui fallback; not marketed as evasion |
| File APIs | Namespaced, validated profiles; captured transport; exact write/read-back; list/duplicate/delete/autoload |
| `setclipboard` | Profile/value export with explicit failures |
| Optional clipboard read | Value/config paste where available; actual text-entry editor otherwise |
| `getcustomasset` | `ui:Asset(path)` registers explicitly requested local assets after rejecting remote/absolute/traversal paths |
| `isrbxactive` | Reported as an optional window-focus capability; not polled every frame |
| Roblox input/services | One owned input dispatcher and one on-demand motion/timer clock |

## Deliberately not part of a UI library

Hooking, script decompilation, RakNet, remote replay, gameplay input synthesis, movement changes, anti-cheat evasion, hardware IDs and account/network fingerprinting are not prerequisites for clean UI. Potassium providing an API is not a reason to invoke it from an interface library.

Drawing/DrawingImmediate remain optional future renderer choices, not a second mandatory rendering loop. The current library uses native Roblox GUI so layout, text input, scrolling and accessibility/focus can share one owned hierarchy. No claim of a Drawing backend is made.

## Primary documentation inspected

The official Potassium documentation is at `https://docs.potassium.pro/`. Integration contracts were checked against its introduction and pages for `identifyexecutor`, `gethui`, `getcustomasset` and `setclipboard`. The documentation's API catalogue was used to separate UI needs from unrelated executor capabilities. Documentation existence is not substituted for an actual runtime probe.

## Verification layers

1. Luau syntax/bytecode compilation.
2. Offline execution of production modules with explicit Roblox datatype/GUI and filesystem fixtures.
3. Generated contracts in real Potassium, with in-memory config transport explicitly labeled.
4. Separate real-file persistence smoke with exact read-back and unload/reload.
5. Actual physical input and rendered pixel acceptance.

The latest user boundary is final-execution-only: do not reload, patch, probe or capture an interim client build. Complete the requested feature/polish integration and offline verification first, then perform final native/physical/pixel acceptance. Older native reports are historical and do not certify the integrated source. Generated contract tests isolate both config transport and singleton state so testing does not replace the open critique model.
