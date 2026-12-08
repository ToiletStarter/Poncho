# Verification — integrated QoL candidate

## Execution boundary

The user requested no more interim live execution until all requested features are integrated and polished offline. The current source has NOT been loaded into the client since that boundary. Final native, physical-key and pixel acceptance remain open. Previous rc.1/rc.2/rc.3 live results are historical evidence, not certification of this source.

## Current local gate

The portable runner is `python tools/ci.py --compiler <native-compiler> --require-compiler`. It verifies exact bundle/contract freshness, module closure, Python tooling tests, every offline runner, all compatible integrated core contracts, Luau compilation and source stability. It fails rather than silently omitting a requested suite.

Latest completed full local run passed 80 command stages, including 62 compiled Luau targets, 13 Python tests, 13 executable offline fixture runners and 92 integrated core fixture cases. These are different evidence categories; they must not be added into a fabricated unique test total. Later source edits require rerunning the gate and updating the artifact identity.

The executable Model fixture demonstrated 92 numbered samples, 143 widgets and 21 semantic tokens, cursor enabled, i-only descriptions, reload from a minimized state and zero owned runtime work/roots after unload. This is an offline fixture, not a rendered pixel/layout certificate.

## Review findings reconciled

A bounded independent lifecycle review identified two P2 blockers. Parent tests reproduced both red before fixing them:

- Audio now stops on UI hide and before reload; rejected reload clears the old content ID and cannot play the old source.
- A directly imported BasePart root now receives the same anchored/noncollidable/no-touch/no-query sanitization as descendants, without modifying the source.

The corrected Extras suite passed 7/0 locally. Parent also found and fixed Model reload preserving the old minimized state; the actual sample must open fully for final feedback.

## Evidence levels

1. Python tooling tests and native compiler: artifact/syntax checks, not strict Roblox type analysis.
2. Lune contracts: explicit GUI, service, input, file and selected tween fixtures; not physical input.
3. Native contracts: actual Roblox instances/types/tweens with explicitly isolated singleton and config transports, requiring a fresh run ID and matching staged bytes.
4. Real-file smoke: actual executor write/read-back, separate from memory fixtures.
5. Physical input and screenshots: final current-generation acceptance, still pending.

## Open acceptance

- Physical/event-path RightShift hide/show, including text focus and minimized state. Earlier private-dispatcher tests do not resolve the user's report.
- Final native contracts and file smoke from the exact source generation.
- Current rendered search alignment, text-sized tree highlights, cursor, radial wheel, growing slider thumb, glowing hold/release, full minimize and TV pinch.
- Base-layout containment/overlap across all pages at supported widths/scales.
- Final review/CI and source upload through the repository PR workflow.

Artifact hashes belong in `dist/manifest.json` after the frozen build. Local diagnostic reports and user screenshots are excluded from public Git by default. No final visual score or production approval is claimed.
