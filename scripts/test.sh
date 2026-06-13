#!/usr/bin/env bash
# Run the test suite (swift-testing).
#
# swift-testing ships inside the active developer toolchain. With full Xcode it's
# on the default search path and `swift test` finds it automatically. With only
# the Command Line Tools installed, it lives under the CLT Frameworks dir and
# must be pointed at explicitly — this script does that transparently so the same
# command works in both environments.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

DEV_DIR="$(xcode-select -p 2>/dev/null || true)"
CLT_FRAMEWORKS="$DEV_DIR/Library/Developer/Frameworks"

EXTRA=()
if [[ -n "$DEV_DIR" && -d "$CLT_FRAMEWORKS/Testing.framework" ]]; then
    EXTRA=(-Xswiftc -F -Xswiftc "$CLT_FRAMEWORKS"
           -Xlinker -F -Xlinker "$CLT_FRAMEWORKS"
           -Xlinker -rpath -Xlinker "$CLT_FRAMEWORKS")
fi

exec swift test "${EXTRA[@]}" "$@"
