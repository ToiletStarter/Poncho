# Portable verification and CI

Poncho's portable verification command is:

```text
python tools/ci.py
```

It uses only Python's standard library plus a Lune executable. Add a compiler when one is available or required:

```text
python tools/ci.py --lune lune --compiler luau-compile --compiler-mode luau-compile --require-compiler
```

`LUNE` and `LUAU_COMPILER` environment variables are also supported. The runner never assumes a developer-specific absolute path. A missing Lune executable fails setup. A missing compiler is reported as a skipped compile gate unless `--require-compiler` is supplied; CI always supplies that flag.

## What `tools/ci.py` runs

The runner continues after an individual failure so a single invocation exposes independent failures, then exits nonzero if any gate failed.

| Gate | Command or behavior | What it establishes |
| --- | --- | --- |
| Bundle freshness | `python tools/bundle.py --check` | `dist/Poncho.luau` exactly matches current modular source. |
| Contract-artifact freshness | `python tools/build_tests.py --check` | `dist/PonchoContracts.luau` exactly matches the supported contract builder inputs. |
| Bundle verification | `python tools/verify_bundle.py` | Module set, dependency references, entry point, and generated body agree with source. |
| Python tooling tests | `python -m unittest discover -s tests -p test_*.py` | Tooling behavior, including CI runner command selection and fail-closed suite lookup. |
| Lune fixtures | Every executable `tests/offline/*.luau` file in lexical order, excluding only `mock_ui.luau` | Offline fixture behavior, including new fixture files added to that directory. |
| Luau compilation | Every `src`, `tests`, `examples`, and `dist` Luau file when a compiler is available | Parser/bytecode compilation under the selected compiler contract. |
| Source-generation stability | SHA-256 of sorted `src/*.luau` names and bytes before and after all gates | The source inputs did not change during the verification run. |

`run_native.luau` is invoked with every compatible integrated core suite, including radial picker, widget UX, extras, window UX and interaction polish. A tooling regression test prevents silently reverting to its two-suite default.

`model_review.luau` is an auto-discovered Lune fixture. It executes `examples/Model.luau` through its explicit offline executor fixture and checks that the model enables its cursor, covers its declared extras, keeps descriptions on the information control rather than ordinary control hover, and cleans up owned UI/runtime state. This is still Lune fixture evidence, not native Roblox-engine or physical-input evidence.

Use `--offline-suite NAME` one or more times to run named fixture files such as `tests/offline/widget_review.luau`. The selector accepts a suite stem only, rejects helpers, invalid names, and missing fixture files, and deduplicates repeated names. A missing requested suite is a setup failure, not a silent skip.

The runner understands two compiler invocation contracts:

| Mode | Invocation |
| --- | --- |
| `lc` | `<compiler> --null <file>` |
| `luau-compile` | `<compiler> <file>` with compiler bytecode stdout discarded |

`auto` selects `luau-compile` when the executable is named `luau-compile` or `luau-compile.exe`; otherwise it selects `lc`. Suppressing compiler bytecode output preserves diagnostics without treating emitted bytecode as a test result.

## CI toolchain pinning

`.github/workflows/ci.yml` has no package installation, repository token use, or third-party review action. It downloads two official release archives, verifies their SHA-256 digest before extraction, and invokes the same runner with compilation required.

| Item | Pin |
| --- | --- |
| Lune | `lune-org/lune` release `v0.11.2`, Linux x86_64 archive SHA-256 `319d7ffaca3a0c18ce3bea918f05a9c4d92baec66b9dde4b497d528bdead6b7e` |
| Luau compiler | `luau-lang/luau` release `0.749`, Ubuntu archive SHA-256 `f568cabf32f3ab69ce164de023cc0a089027092395b03ac66ec7093570f11bc4` |
| Checkout action | `actions/checkout` `v7.0.1` commit `3d3c42e5aac5ba805825da76410c181273ba90b1` |
| Python setup action | `actions/setup-python` `v7.1.0` commit `6d4fd22b20465ccc0f7354476588e8df7c9ca0e0` |

The archive URLs and the matching digest checks are visible in the workflow itself. Do not replace a checksum-verified download with a shell installer or an unpinned package fetch without a new review.

## Evidence levels

These gates are deliberately not collapsed into a single claim.

| Evidence level | It can support | It cannot support |
| --- | --- | --- |
| Python tooling and generated-artifact checks | Deterministic bundle and runner behavior | Roblox UI behavior, executor permissions, or pixel quality |
| Lune fixtures | Behavior exercised in the repository's Lune/mock fixture environment | A native Roblox engine, Potassium executor, physical input device, or live filesystem claim |
| Luau compilation | Syntax/bytecode acceptance for the selected Luau compiler | Roblox strict typechecking, runtime behavior, or visual acceptance |
| Native Potassium/Roblox run | A separately staged run with a new run ID and matching artifact hashes | Pixel quality unless a real window capture is reviewed |
| Physical input and pixel inspection | Actual event-path and rendered-window acceptance | General correctness outside what was exercised |

In particular, Lune must never be described as native Roblox-engine evidence. It is an offline fixture gate. The physical RightShift hide/show acceptance remains **unresolved** until it is exercised through a real event path; dispatcher or fixture behavior is not a substitute. A visual score or release approval must not be inferred from compilation, fixture success, or API construction.

## Working with generated artifacts

If either freshness check fails after source changes, regenerate the corresponding artifact with the existing builder, inspect the resulting diff, and rerun the runner. Do not make CI pass by removing a freshness gate. The current development status remains the source of truth for whether final integrated native and visual acceptance has occurred.

## CodeRabbit review request

`.coderabbit.yaml` is validated against CodeRabbit's published v2 schema and enables automatic PR review when the CodeRabbit GitHub App is installed and authorized for this repository. The file does not install the app, grant permissions, send an API request, or prove that a bot review happened.

For a pull request, verify the actual review status in GitHub. If the app is installed and a manual request is appropriate, request it through the PR with `@coderabbitai review`. If it is not installed or authorized, record that plainly and obtain the required human review instead. Do not mark a PR ready to merge merely because the configuration file exists.

Before merge, require the CI workflow result, review the exact diff, and keep native/pixel acceptance separate where the release criteria require it.