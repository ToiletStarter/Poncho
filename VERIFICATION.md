# Verification — 2.1.0-rc.3 development candidate

This report distinguishes local verification, live UI construction, physical input and pixel inspection. Passing offline gates or a live instance snapshot does not certify physical input or rendered pixels.

## Current local source and artifacts

- Current module-source hash used by `tools/build_tests.py`: `22b7f54f1e7a3f92f512b1894ad4afb0b1f8b3fa2dcb92bb847c81207adf7a1d`.
- Current `tools/ci.py` source-tree stability hash: `bdc45f997874b935190413d561be7ecf7a2b069712aeba0ba5c24be0e447923e`.
- `dist/manifest.json` records the exact build inputs and artifact hashes. The current intended distribution is `dist/Poncho.luau`; contracts are separately built in `dist/PonchoContracts.luau`.

## Pinned local gate

Command:

```text
python tools/bundle.py
python tools/build_tests.py
python tools/ci.py --lune <pinned-Lune-0.11.2> --compiler <native-lc> --compiler-mode lc --require-compiler
```

Result: `CI PASS`; source-generation stability passed. It covered 18 Python tests, 14 auto-discovered offline fixture files, 135 integrated core contract cases (0 failed), and compilation of 63 Luau files (82 stages total). The offline Model fixture reported 92 samples, 144 widgets and 21 palette tokens, with cursor enabled, information-i-only descriptions and owned cleanup.

Additional pinned-Lune focused checks passed: Animation/Extras/widget UX/radial picker/window polish 58/0; strict offline dispatcher 13/0; lifecycle edges 10/0. These are fixture evidence, not physical input or pixel evidence.

The generated bundle and contract source compile with the native Luau compiler using `--null`. The CI run checked freshness and byte-for-byte source stability.

## Review findings

The initial CodeRabbit review at `98c5cb2` contained 66 inline comments; 63 were addressed and three verified already safe/stale. A follow-up review on `a698af369238344e329f06af4e2a348c296a21dd` requested 25 changes; all were fixed with regressions at the resulting `678b0be` generation. Those historical reviews do not cover the current polish changes. A fresh review is required on the current pushed head; no approval is claimed.

## Live Potassium evidence and limits

The current bundle/model were staged in the fresh workspace folder `PonchoDemo-Polish`; both staged hashes match their local artifacts. Potassium preflight reported the baseplate test environment and no missing capabilities. The UI ran and printed `PONCHO_MODEL_READY 92 145 21`. A follow-up read-only snapshot reported one owned root/window, 145 widgets, 92 samples, 21 palette tokens, zero overlap/containment findings, zero errors, Catalogue active, cursor visible, eight keybind rows, `ReadOnly = true`, and `GameplayCalls = false`. A local-player avatar clone is loaded on the hidden 3D-preview page; its orbit is manual (`AutoRotate = false`).

`potagent shot poncho-polish-final` failed with `screenshot failed: ERROR: no window for process RobloxPlayerBeta`. Live UI construction is verified; physical-input and pixel acceptance remain pending/blocked, not passed.

Still open:

- Physical RightShift hide/show, text focus, minimized restore, pointer drag/wheel, hold/release and native cursor restoration.
- Current-generation screenshot and pixel inspection, including sidebar, cursor, hold wash, picker and viewport framing.
- Remote CI and fresh CodeRabbit review against the exact current pushed head. PR #1 remains open; no merge or release is claimed.
- The repository has no LICENSE file. Distribution terms remain an owner decision.

Do not infer these gates from compilation, Lune, private dispatcher calls, the c7369a3 preview, or a GUI instance count. No numerical visual score or production approval is claimed.
