#!/bin/bash
# Builds a universal Release copy of Picky, signs it with the release
# certificate, zips it for GitHub and updates the Homebrew cask in
# packaging/picky.rb with the new version and checksum.
# Run: scripts/release.sh   (or: make release)
#
# The certificate comes from scripts/create-release-cert.sh. Always sign with
# the same one, or users lose the Screen Recording permission on update.
# PICKY_RELEASE_IDENTITY picks another identity. Its keychain must be in the
# keychain search list (the login keychain is).

set -euo pipefail

cd "$(dirname "$0")/.."

IDENTITY="${PICKY_RELEASE_IDENTITY:-Picky Release}"

BUILT_APP=build/Build/Products/Release/Picky.app
STAGE=build/release
APP="$STAGE/Picky.app"
CASK=packaging/picky.rb

if [[ -n "$(git status --porcelain)" ]]; then
  echo "Warning: the working tree has uncommitted changes, they will be in the build." >&2
fi

echo "==> Building Release (Apple Silicon + Intel)"
make build CONFIG=Release DESTINATION=generic/platform=macOS

rm -rf "$STAGE"
mkdir -p "$STAGE"
ditto "$BUILT_APP" "$APP"

echo "==> Signing with \"$IDENTITY\""
# Re-sign the whole app. No entitlements are needed, and this drops the
# get-task-allow entitlement Xcode adds to ad-hoc builds.
codesign --force --options runtime --timestamp=none \
  --sign "$IDENTITY" "$APP"

echo "==> Verifying"
codesign --verify --strict --verbose=2 "$APP"
if [[ "$(codesign -dvv "$APP" 2>&1)" != *$'\n'"Authority=$IDENTITY"$'\n'* ]]; then
  echo "Not signed by \"$IDENTITY\"" >&2
  exit 1
fi
echo "Architectures: $(lipo -archs "$APP/Contents/MacOS/Picky")"

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
ZIP="build/Picky-$VERSION.zip"

echo "==> Zipping $ZIP"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
SHA=$(shasum -a 256 "$ZIP" | cut -d' ' -f1)

sed -i '' -E \
  -e "s/^  version \".*\"/  version \"$VERSION\"/" \
  -e "s/^  sha256 \".*\"/  sha256 \"$SHA\"/" \
  "$CASK"

cat <<MSG

Picky $VERSION
  zip:     $ZIP
  version: "$VERSION"
  sha256:  "$SHA"

Updated $CASK. To publish:

  git tag v$VERSION && git push origin v$VERSION
  gh release create v$VERSION $ZIP --repo Stanko/picky --title "Picky $VERSION" --generate-notes

Then copy $CASK to Casks/picky.rb in the Stanko/homebrew-tap repo, commit and push.
MSG
