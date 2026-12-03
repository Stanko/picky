#!/bin/bash
# Builds a Release copy of Picky and installs it to /Applications.
# Run: scripts/install.sh   (or: make install)
#
# The build includes whatever is in the working tree, committed or not.
# Sign with a stable identity (see Config/Signing.xcconfig) so the Screen
# Recording permission survives reinstalls.

set -euo pipefail

cd "$(dirname "$0")/.."

APP_NAME=Picky
BUILT_APP="build/Build/Products/Release/$APP_NAME.app"
DEST="/Applications/$APP_NAME.app"

echo "==> Building Release"
make build CONFIG=Release

echo "==> Quitting running $APP_NAME"
make quit CONFIG=Release

echo "==> Installing to $DEST"
# Remove the old copy first so files deleted from the project don't linger.
rm -rf "$DEST"
ditto "$BUILT_APP" "$DEST"

echo "==> Launching"
open "$DEST"

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$DEST/Contents/Info.plist")
echo "Installed $APP_NAME $VERSION"
