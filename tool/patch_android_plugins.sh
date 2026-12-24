#!/usr/bin/env bash
# Some plugins' Android builds predate Android Gradle Plugin 9 / Gradle 9.
# Patch the resolved copies in place; run after `flutter pub get` (safe to
# rerun):
#  - stockfish 1.8.x: jcenter() and lintOptions {} no longer exist.
#  - onnxruntime 1.4.x: compileSdk 33 is below the AndroidX libraries it pulls.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="$ROOT/.dart_tool/package_config.json"

package_dir() {
  python3 - "$CONFIG" "$1" <<'PY'
import json, sys
from urllib.parse import urlparse, unquote
for p in json.load(open(sys.argv[1]))["packages"]:
    if p["name"] == sys.argv[2]:
        print(unquote(urlparse(p["rootUri"]).path))
PY
}

patch() {
  local package="$1"; shift
  local gradle
  gradle="$(package_dir "$package")/android/build.gradle"
  if [[ ! -f "$gradle" ]]; then
    echo "$package not found; skipped"
    return
  fi
  for expr in "$@"; do
    sed -i.bak -E "$expr" "$gradle"
  done
  rm -f "$gradle.bak"
  echo "patched $gradle"
}

patch stockfish \
  "s/jcenter\(\)/mavenCentral()/g" \
  "s/^([[:space:]]*)lintOptions[[:space:]]*\{/\1lint {/"

# Flutter 3.50 compiles the app against SDK 36; 34 is the floor those AARs need.
patch onnxruntime \
  "s/compileSdkVersion 33/compileSdkVersion 36/"
