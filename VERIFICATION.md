# Verification — 2.1.0-rc.3 development candidate

This report distinguishes local verification, live UI construction, physical input and pixel inspection. Passing offline gates or a live instance snapshot does not certify physical input or rendered pixels.

## Current local source and artifacts

- Current module/contract-source hash used by `tools/build_tests.py`: `b571628f564a2c9d0d3a436812d0d43ebf1b24f8e2834c07782a2e9abf9cbb2f`.
- Current `tools/ci.py` source-tree stability hash: `683f6bad940e3de31572b506efb826e1fd2125d59f76d55109d381a16b6bae15`.
- `dist/manifest.json` records the exact build inputs and artifact hashes. The current intended distribution is `dist/Poncho.luau`; contracts are separately built in `dist/PonchoContracts.luau`.

## Pinned local gate

Command:

```text
python tools/bundle.py
python tools/build_tests.py
python tools/ci.py --lune <pinned-Lune-0.11.2> --compiler <native-lc> --compiler-mode lc --require-compiler
```

Result: `CI PASS`; source-generation stability passed. It covered 19 Python tests, 14 auto-discovered offline fixture files, 140 integrated core contract cases (0 failed), and compilation of 63 Luau files (82 stages total). The offline Model fixture reported 92 samples, 144 widgets and 21 palette tokens, with cursor enabled, information-i-only descriptions, floating-overlay geometry and owned cleanup. `tools/verify_bundle.py` also verifies the current manifest source hashes, artifact SHA-256/byte counts, and README bundle hash.

Additional current-generation pinned-Lune checks passed: Extras 19/0; strict offline dispatcher 13/0; lifecycle edges 10/0; offline model geometry review passed. These are fixture evidence, not physical input or pixel evidence.

The generated bundle and contract source compile with the native Luau compiler using `--null`. The CI run checked freshness and byte-for-byte source stability.

## Review findings

The initial CodeRabbit review at `98c5cb2` contained 66 inline comments; 63 were addressed and three verified already safe/stale. A follow-up review on `a698af369238344e329f06af4e2a348c296a21dd` requested 25 changes; all were fixed with regressions at the resulting `678b0be` generation. A later independent read-only review found six additional issues: stale artifact identity, priority-toast overflow deadlock, minimized restore-handle occlusion, loss of a requested toast rail after fallback, invalid initial overlay placement, and stale keybind rows after re-enable. Each was reproduced or traced to current behavior, fixed, and covered by a regression; the final local gate passes. A fresh CodeRabbit review is still required on the current pushed head; no approval is claimed.

## Live Potassium evidence and limits

The last live run was the prior `PonchoDemo-Polish-v2` bundle, whose local/staged SHA-256 was `a7a479e8c283e3e8b2bbd04a0e0eec9e41ae7aa03e22912653f38289f6a0495c`; its Model hash was `e69df460481ff3f2c5c317d91b481ca3c5d92bf6d8da45aa1bd28c864df4a237`. Potassium printed `PONCHO_MODEL_READY 92 145 21`. The readback showed one root/window, visible keybind and watermark outside the main window, a visible non-interactive cursor above Poncho-owned layers, zero errors/overlap/containment, `ReadOnly = true`, and `GameplayCalls = false`. These results are prior-generation evidence only.

The current source generation is locally verified and recorded in `dist/manifest.json`, but was not staged or loaded. Immediately before staging, Potassium preflight showed the attached client had switched away from the approved baseplate; execution stopped without writing or running the current bundle. A fresh approved baseplate session is required for current-source live acceptance.

`potagent shot Poncho-cursor-safe-v2` on the prior preview failed with `screenshot failed: ERROR: no window for process RobloxPlayerBeta`. Pixel acceptance remains blocked; physical input on the current source remains pending.

Still open:

- Physical RightShift hide/show, text focus, minimized restore, pointer drag/wheel, hold/release and native cursor restoration.
- Current-generation screenshot and pixel inspection, including sidebar, cursor, hold wash, picker and viewport framing.
- Remote CI and fresh CodeRabbit review against the exact current pushed head. PR #1 remains open; no merge or release is claimed.
- The repository has no LICENSE file. Distribution terms remain an owner decision.

Do not infer these gates from compilation, Lune, private dispatcher calls, the c7369a3 preview, or a GUI instance count. No numerical visual score or production approval is claimed.
