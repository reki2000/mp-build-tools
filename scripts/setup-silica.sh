#!/usr/bin/env bash
# Install the Silica compiler (slc) from a pinned commit, below $RUNNER_TEMP/silica.
set -euo pipefail

root="${RUNNER_TEMP:?}/silica"
binary="$root/bin/slc"
if [[ "$RUNNER_OS" == Windows ]]; then
  root=$(cygpath -m "$root")
  binary="$root/bin/slc.exe"
fi

case "${1:?Expected validate, fetch, build or export}" in
  validate)
    # A branch, a tag or a short SHA would make the cache key and the result change over time.
    if [[ ! "$SILICA_VERSION" =~ ^[0-9a-f]{40}$ ]]; then
      echo "silica-version must be a full lowercase commit SHA: $SILICA_VERSION" >&2
      exit 1
    fi
    ;;
  fetch)
    git init --quiet "$root/source"
    git -C "$root/source" -c core.autocrlf=false fetch --quiet --depth 1 \
      "${SILICA_REPOSITORY:-https://github.com/reki2000/silica.git}" "$SILICA_VERSION"
    git -C "$root/source" -c core.autocrlf=false checkout --quiet --detach FETCH_HEAD
    test "$(git -C "$root/source" rev-parse HEAD)" = "$SILICA_VERSION"
    ;;
  build)
    # The repository has the C code of the compiler, which needs GCC or Clang.
    cd "$root/source"
    mkdir -p "$root/bin"
    if [[ "$RUNNER_OS" == Windows ]]; then
      clang -std=gnu11 -O2 -w bootstrap/slc_boot.c -o "$binary" -Xlinker /STACK:16777216
    else
      "${CC:-cc}" -std=gnu11 -O2 -w bootstrap/slc_boot.c -lm -o "$binary"
    fi
    # slc looks for the standard library beside itself.
    cp -R stdlib "$root/bin/"
    ;;
  export)
    "$binary" --version
    bin="$root/bin"
    if [[ "$RUNNER_OS" == Windows ]]; then bin=$(cygpath -w "$bin"); fi
    # Dart build hooks receive PATH but not SLC, so hooks must run slc by name.
    echo "$bin" >> "$GITHUB_PATH"
    echo "SLC=$binary" >> "$GITHUB_ENV"
    echo "slc=$binary" >> "$GITHUB_OUTPUT"
    ;;
  *) echo 'Expected validate, fetch, build or export' >&2; exit 1 ;;
esac
