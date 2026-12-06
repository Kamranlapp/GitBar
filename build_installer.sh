#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/GitBar.app"
PKG="$ROOT/GitBarInstaller.pkg"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/gitbar-installer.XXXXXX")"
STAGE_DIR="$TMP_DIR/payload"
COMPONENT_PKG="$TMP_DIR/GitBar-component.pkg"
VERSION="${GITBAR_VERSION:-1.0.5}"
INSTALLER_SIGN_ID="${GITBAR_INSTALLER_SIGN_ID:-Developer ID Installer: Kamran Akh (YLAH9S8V4W)}"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

cd "$ROOT"
export COPYFILE_DISABLE=1
"$ROOT/build_app.sh"
xattr -cr "$APP"
mkdir -p "$STAGE_DIR"
ditto --norsrc --noextattr "$APP" "$STAGE_DIR/GitBar.app"
xattr -cr "$STAGE_DIR"
dot_clean -m "$STAGE_DIR"
find "$STAGE_DIR" -name "._*" -delete

rm -f "$ROOT"/GitBar*.pkg "$COMPONENT_PKG"
pkgbuild \
  --root "$STAGE_DIR" \
  --install-location "/Applications" \
  --identifier "local.gitbar" \
  --version "$VERSION" \
  --filter '\.DS_Store$' \
  --filter '(^|/)CVS($|/)' \
  --filter '(^|/)\.svn($|/)' \
  --filter '(^|/)\._' \
  "$COMPONENT_PKG"

productbuild \
  --sign "$INSTALLER_SIGN_ID" \
  --timestamp \
  --package "$COMPONENT_PKG" \
  "$PKG"

rm -rf "$APP"
echo "Built $PKG"
