# mp-build-tools

Shared Flutter build, test, release and Pages workflows. Pin consumers to a reviewed commit SHA. Defaults: the SDK in [.flutter-version](.flutter-version), root `pubspec.yaml` version, application at `.`, 90-day artifacts.

## Build

```yaml
jobs:
  ci:
    permissions:
      contents: write
    uses: reki2000/mp-build-tools/.github/workflows/build.yaml@<commit-sha>
    with:
      artifact-name: my-app
      app-directory: example # Omit for a root application.
      exclude: '["windows-arm64"]' # Or include: '["android", "web-wasm"]'.
```

Define push/PR/manual triggers and cancellation in the caller. Keep project test commands in `.github/scripts/test.sh`, accepting `vm`, `js` and `wasm`; call `$MP_BUILD_SCRIPTS/test.sh <flutter|dart> <runtime> [paths...]` for shared flags and Flutter VM/browser suite selection. See [fnesemu](https://github.com/reki2000/fnesemu/pull/108/files), [picker](https://github.com/reki2000/mp_bigfile_picker/pull/3/files) and [audio](https://github.com/reki2000/mp-audio-stream/pull/41/files).

- Builds pass `--dart-define` values `APP_VERSION` (the root version), `GIT_COMMIT` (the built commit) and `BUILD_TIME` (UTC, ISO 8601), which the app reads with `String.fromEnvironment`.
- [platforms.json](platforms.json) owns build IDs, runners and test hosts. Empty filters select all; `include` and `exclude` are mutually exclusive JSON arrays. Unknown IDs, duplicates and an empty selection fail.
- VM tests run on every host needed by the selected native platforms; the universal macOS build is tested on ARM64 only. `web-js` (dart2js) and `web-wasm` (dart2wasm, no JavaScript fallback) are independent platforms: each builds, then smoke-tests its built archive and runs its Chrome tests in `browser-tests` on the Web build host. Native hosts are not added. A Web-only selection runs VM tests on that host. Filesystem/tool tests stay on the VM.
- PR/develop builds Web. Main/manual builds every selected platform. Add `ci:full` for native PR builds and remove it after verification. Which platforms build and test only on those full runs is the consumer's choice: pass them as `release-only: '["windows-arm64"]'` and ordinary plans skip their builds and test hosts.
- Mobile binaries are compiled; mocked unit/widget tests do not validate device dialogs, audio hardware or provisioning. Verify those internally before tagging.
- Pages deploys the successful `web-wasm` push build: main at `/`, develop at `/develop/`; PR uses a dry run and manual runs do not deploy. Existing `develop/` and `CNAME` are retained.

## Silica

Set `silica-version` to a full commit SHA of [silica](https://github.com/reki2000/silica) to install its compiler `slc` in every build and test job. The default is empty and installs nothing.

```yaml
    with:
      artifact-name: my-app
      silica-version: <silica-commit-sha>
```

- [setup-silica](setup-silica/action.yml) builds the compiler from the C code in the repository with GCC or Clang, caches the binary by host and commit, adds it to `PATH` and sets `SLC` to its absolute path.
- The commit must be b47f072 or later. Older ones need Go, do not find the standard library or pass wrong arguments to threads.
- Dart build hooks receive `PATH` but not `SLC`, so `hook/build.dart` must run `slc` by name.
- Use [test/silica/hook/build.dart](test/silica/hook/build.dart) as the template of the hook. It runs `slc build --emit-c --portable-c` and compiles the C file for the target. The C file is the same for every target.
- Linux, Android, macOS and iOS use the compiler that `CBuilder` of `native_toolchain_c` selects.
- Windows needs Clang, because `CBuilder` uses MSVC there and MSVC does not accept the generated C. The GitHub runners have Clang. On other machines install the "C++ Clang Compiler for Windows" component of Visual Studio, or LLVM.
- `std.gpu` needs no GPU library. A module writes into memory that the host passes to it, and the host or another package calls Vulkan, Metal, Direct3D or WebGPU.
- The Wasm targets of `slc` need `wasm-ld` of LLVM, which `setup-silica` does not install.
- `slc build` without `--emit-c` calls Clang with `-std=c23`, which fails with the Clang of the Ubuntu 22.04 runners.
- Browser test jobs install `slc` too, because `dart test` runs the build hooks for the host even with `--platform chrome`.

## Release

Download the `release-*` artifacts from a successful full main/manual run, verify internally, then tag that exact commit with its root version excluding `+build`:

```sh
git tag v1.0.0 <verified-commit-sha>
git push origin v1.0.0
```

Call [.github/workflows/release.yaml](.github/workflows/release.yaml) with `tag`, `artifact-name` and optional `build-run-id`, granting `actions: read` and `contents: write`. It checks the source commit, successful main/manual run, recorded platform selection, complete artifacts and digests, then publishes after every upload succeeds. Binaries are never rebuilt or re-signed. Checksums and build metadata accompany assets; published releases are retained. Expired artifacts require rebuilding and internal verification.

## Signing and installation

Map these optional repository secrets explicitly into the build workflow; configure all four for a platform. PR builds skip release signing, partial configuration fails, and signing files are cleaned afterward.

- Android: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` (JKS/PKCS12).
- iOS: `IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROFILE_BASE64`, `IOS_EXPORT_OPTIONS_BASE64` (distribution P12, matching profile and ExportOptions.plist).

| Target | Distribution |
|---|---|
| Android | ARM32/ARM64/x86-64 APKs and store AAB; use a persistent key for installable updates. Default keys are temporary. |
| iOS | IPA; unsigned files require signing, signed files follow the provisioning profile. |
| iOS simulator | ARM64 debug app ZIP; install with `xcrun simctl install`. |
| macOS | Universal app ZIP, ad-hoc signed without notarization. |
| Windows / Linux | x64/ARM64 archives; extract the entire directory and run the executable. |
| Web (`web-wasm`) | Wasm only, no JavaScript fallback; serve over HTTP(S), not `file://`. |
| Web (`web-js`) | dart2js build; serve over HTTP(S), not `file://`. |

Standalone Actions remain available: [flutter-build](flutter-build/action.yml), [setup-flutter](setup-flutter/action.yml), [setup-silica](setup-silica/action.yml), [build-plan](build-plan/action.yml), [read-version](read-version/action.yml), [release-binaries](release-binaries/action.yml), [deploy-pages](deploy-pages/action.yml). Reusable workflows use GitHub.com's `$/` self references so internal Actions follow the same pinned commit.
