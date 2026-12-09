# Verification — 2.1.0-rc.3 development candidate

This report distinguishes the current post-review source tree from the earlier preview and records the remote head/check status observed when the report was generated. Passing offline gates does not certify physical input or rendered pixels.

## Current local source and artifacts

- The post-review source-bearing commit `678b0becb4b0485d41f95e37bb29f3b5de542b4f` is pushed to PR #1 from base `a698af369238344e329f06af4e2a348c296a21dd`; both GitHub `verify` checks passed at that exact SHA. A new CodeRabbit review was requested on the same commit and remains pending.
- Current post-review module-source hash used by `tools/build_tests.py`: `f5a734e5a10593ee36fee281fb917e39a08d755576c1f0b34c763a39e8e8ced0`.
- Current post-review `tools/ci.py` source-tree stability hash: `6a222c68d0bea37bb07e75dd54d8125dfca9e7e7fafc3906e14bc51cc514c90b`.
- `dist/manifest.json` records the exact build inputs and artifact hashes. The current intended distribution is `dist/Poncho.luau`; contracts are separately built in `dist/PonchoContracts.luau`.

## Pinned local gate

Command:

```text
python tools/bundle.py
python tools/build_tests.py
python tools/ci.py --lune <pinned-Lune-0.11.2> --compiler <native-lc> --compiler-mode lc --require-compiler
```

Result: `CI PASS`; source-generation stability passed. It covered 18 Python tests, 14 auto-discovered offline fixture files, 128 integrated core contract cases (0 failed), and compilation of 63 Luau files. `mock_review` passed 2/0; the live Model fixture reported 92 samples, 144 widgets and 21 palette tokens, with cursor enabled, information-i-only descriptions and owned cleanup.

Additional pinned-Lune focused checks passed: Config edges 16/0; Core review 16/0; Popup review 7/0; Window contract 12/0; strict offline dispatcher 11/0; Input 12/0; widget edges 7/0; radial picker 6/0; interaction contract 15/0 in the local 1000×900 UI fixture; animation parallax/orbit 1/0. The current full gate compiled all changed Luau and generated artifacts. These are fixture evidence, not physical input or pixel evidence. Selected widget/radial/mock/animation tests also passed with installed Lune 0.10.5. The older-runtime interaction fixture reports five held-input assertions differently; pinned 0.11.2 is the CI toolchain and is authoritative here.

The generated bundle and contract source compile with the native Luau compiler using `--null`. The CI run checked freshness and byte-for-byte source stability.

## Review findings

The initial CodeRabbit review was attached to commit `98c5cb2` and contained 66 inline comments. The prior implementation reconciled those comments locally: 63 were addressed and three were verified as already correct/stale. A fresh review on `a698af369238344e329f06af4e2a348c296a21dd` requested changes with 25 inline comments. Each new finding was fixed locally with focused regressions; the complete post-review pinned gate passes. The resulting source commit `678b0becb4b0485d41f95e37bb29f3b5de542b4f` is pushed and both remote verify jobs pass. A new CodeRabbit review on this head is pending; no approval is claimed.

## Live Potassium evidence and limits

A separately staged preview from commit `c7369a3` was executed in the connected baseplate client. Its live snapshot reported 92 samples, 144 widgets, 21 palette tokens, one owned root, zero reported overlaps/containment issues/errors, and no gameplay calls. This is older than the current local source hash and is not final-generation native acceptance.

The final-source live UI/file smoke could not be run. Potassium lists client `30852`, but tagged read-only preflight, `potagent run info` and `caps` returned no console/DataModel output even after `potagent load`. `potagent shot poncho-final-preflight-loaded` failed with `screenshot failed: ERROR: no window for process RobloxPlayerBeta`; a `computer_use` capture failed because its backend session could not be set up. This does not establish that the UI is empty or that the local source failed; it means no usable DataModel/window was available. Final current-source native and pixel acceptance remain blocked—not passed.

Still open:

- Physical RightShift hide/show through the real application event path, including text focus and minimized restore.
- Current-source native contracts and isolated real-file/read-back smoke.
- Current-generation rendered geometry/pixels, including cursor position, search, hold/release, radial picker and scaled popups.
- Fresh CodeRabbit review on commit `678b0becb4b0485d41f95e37bb29f3b5de542b4f`; it has been requested but has not returned yet. The PR remains open; no merge or release is claimed.
- The repository has no LICENSE file. Distribution terms remain an owner decision.

Do not infer these gates from compilation, Lune, private dispatcher calls, the c7369a3 preview, or a GUI instance count. No numerical visual score or production approval is claimed.
