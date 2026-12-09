# Verification — 2.1.0-rc.3 development candidate

This report distinguishes the current local source generation from the earlier preview and from the remote PR head. Passing offline gates does not certify physical input or rendered pixels.

## Current local source and artifacts

- Local branch starts at `c7369a3a03ae51ee7d3ab2f705507a67bfbd2622`; the updated source and generated artifacts have not yet been pushed.
- Module-source hash used by `tools/build_tests.py`: `6628da5968ba522966b22d605783b0c8ecdfdae12802551c13791abba3847b3e`.
- `tools/ci.py` source-tree stability hash: `ac600a6be2cfe25a071b0009d3b9922d22f4ea2a601bf5ce6290bb574a315257`.
- `dist/manifest.json` records exact build inputs and artifact hashes. The current intended distribution is `dist/Poncho.luau`; contracts are separately built in `dist/PonchoContracts.luau`.

## Pinned local gate

Command:

```text
python tools/bundle.py
python tools/build_tests.py
python tools/ci.py --lune <pinned-Lune-0.11.2> --compiler <native-lc> --compiler-mode lc --require-compiler
```

Result: `CI PASS`; source-generation stability passed. It covered 18 Python tests, 14 auto-discovered offline fixture files, 127 integrated core contract cases (0 failed), and compilation of 63 Luau files. `mock_review` passed 2/0; the live Model fixture reported 92 samples, 144 widgets and 21 palette tokens, with cursor enabled, information-i-only descriptions and owned cleanup.

Additional pinned-Lune focused checks passed: Input 12/0; widget edges 7/0; radial picker 6/0; interaction contract 15/0 in the local 1000×900 UI fixture; animation parallax/orbit 1/0. These are fixture evidence, not physical input or pixel evidence. Selected widget/radial/mock/animation tests also passed with installed Lune 0.10.5. The older-runtime interaction fixture reports five held-input assertions differently; pinned 0.11.2 is the CI toolchain and is authoritative here.

The generated bundle and contract source compile with the native Luau compiler using `--null`. The CI run checked freshness and byte-for-byte source stability.

## Review findings

The initial CodeRabbit review was attached to commit `98c5cb2` and contained 66 inline comments. Every comment was checked against the current local tree: 63 were addressed with source/test or tooling changes; three were verified as already correct/stale (autoload target validation order, layout-construction return/error behavior, and existing model-center derivation). Regressions were run against the relevant focused gates and the complete pinned gate above. A fresh CodeRabbit review and approval for the final local tree do not yet exist.

## Live Potassium evidence and limits

A separately staged preview from commit `c7369a3` was executed in the connected baseplate client. Its live snapshot reported 92 samples, 144 widgets, 21 palette tokens, one owned root, zero reported overlaps/containment issues/errors, and no gameplay calls. This is older than the current local source hash and is not final-generation native acceptance.

The final-source live contract/file smoke could not be run: the attached PID remained listed, but `potagent run info`/`caps` returned no output; a tagged read-only dispatch returned cursor 30 and `read_console` returned no new entries, indicating no usable DataModel. `potagent shot` reported no RobloxPlayerBeta window, and computer-use diagnostics reported Windows Session 0. Final current-source native acceptance is therefore blocked, and pixel inspection is blocked—not passed.

Still open:

- Physical RightShift hide/show through the real application event path, including text focus and minimized restore.
- Current-source native contracts and isolated real-file/read-back smoke.
- Current-generation rendered geometry/pixels, including cursor position, search, hold/release, radial picker and scaled popups.
- Fresh remote CI/review after the final source push. The PR must remain open; no merge or release is claimed.
- The repository has no LICENSE file. Distribution terms remain an owner decision.

Do not infer these gates from compilation, Lune, private dispatcher calls, the c7369a3 preview, or a GUI instance count. No numerical visual score or production approval is claimed.
