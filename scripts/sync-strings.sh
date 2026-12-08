#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
swift build --scratch-path "$scratch/build" \
  -Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path -Xswiftc "$scratch/strings"
xcrun xcstringstool sync Resources/Localizable.xcstrings --stringsdata "$scratch"/strings/*.stringsdata
