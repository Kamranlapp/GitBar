#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
VERSION="${GITBAR_VERSION:-1.3}"
BUILD_DIR="${GITBAR_BUILD_DIR:-/private/tmp/gitbar-build-$UID}"
OUTPUT="${GITBAR_UPDATE_DIR:-$ROOT/update-build}"

cd "$ROOT"
"$ROOT/build_app.sh"
mkdir -p "$OUTPUT"
if [[ -f "$ROOT/appcast.xml" && ! -f "$OUTPUT/appcast.xml" ]]; then
  cp "$ROOT/appcast.xml" "$OUTPUT/appcast.xml"
fi
ditto -c -k --sequesterRsrc --keepParent "$ROOT/GitBar.app" "$OUTPUT/GitBar-$VERSION.zip"
"$BUILD_DIR/artifacts/sparkle/Sparkle/bin/generate_appcast" \
  --download-url-prefix "https://github.com/Kamranlapp/GitBar/releases/download/$VERSION/" \
  "$OUTPUT"
echo "Built update archive and appcast in $OUTPUT"
