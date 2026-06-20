#!/bin/zsh
set -euo pipefail

# Builds a distributable .dmg from the Countdown.app bundle.
# Usage: ./scripts/make-dmg.sh [version]
#   version: optional, e.g. "1.1". Defaults to CFBundleShortVersionString
#            from the built bundle, or "dev" if unavailable.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Countdown"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/$APP_NAME.app"

# Build the app bundle if it isn't already present.
if [[ ! -d "$APP_DIR" ]]; then
    "$ROOT_DIR/scripts/build-app.sh"
fi

VERSION="${1:-}"
if [[ -z "$VERSION" ]]; then
    VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_DIR/Contents/Info.plist" 2>/dev/null || echo dev)"
fi

DMG_PATH="$DIST_DIR/$APP_NAME-$VERSION.dmg"
STAGING_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGING_DIR"' EXIT

echo "Staging DMG contents for version $VERSION..."
# Copy the app and add a drag-to-install shortcut to /Applications.
ditto "$APP_DIR" "$STAGING_DIR/$APP_NAME.app"
ln -s /Applications "$STAGING_DIR/Applications"

rm -f "$DMG_PATH"

echo "Creating $DMG_PATH..."
hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$STAGING_DIR" \
    -fs HFS+ \
    -format UDZO \
    -ov \
    "$DMG_PATH" >/dev/null

echo "Built DMG at:"
echo "$DMG_PATH"
