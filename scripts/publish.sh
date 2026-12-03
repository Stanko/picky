#!/bin/bash
# Publishes the release built by scripts/release.sh (make release):
#   1. commits the updated cask (packaging/picky.rb) and pushes the branch,
#   2. tags v<version> and pushes the tag,
#   3. opens the GitHub "new release" page, where you attach
#      build/Picky-<version>.zip and publish, and waits until the zip is online,
#   4. copies the cask to Casks/picky.rb in the Homebrew tap repo and pushes it.
# Uses only git and curl, no GitHub CLI.
# Asks for confirmation before changing anything.
# Run: scripts/publish.sh   (or: make publish)
#
# DRY_RUN=1 prints the commands instead of running them.
# APP_REPO / TAP_REPO override the GitHub repos.

set -euo pipefail

cd "$(dirname "$0")/.."

APP_REPO="${APP_REPO:-Stanko/picky}"
TAP_REPO="${TAP_REPO:-Stanko/homebrew-apps}"
TAP_URL="git@github.com:$TAP_REPO.git"
CASK=packaging/picky.rb
TAP_DIR=build/tap

run() {
  if [[ -n "${DRY_RUN:-}" ]]; then
    echo "  [dry run] $*"
  else
    "$@"
  fi
}

fail() {
  echo "Error: $*" >&2
  exit 1
}

VERSION=$(sed -nE 's/^[[:space:]]+MARKETING_VERSION:[[:space:]]*"?([^"[:space:]]+)"?.*/\1/p' project.yml | head -1)
[[ -n "$VERSION" ]] || fail "couldn't read MARKETING_VERSION from project.yml."
TAG="v$VERSION"
ZIP="build/Picky-$VERSION.zip"
# Where the cask downloads the zip from.
ZIP_URL="https://github.com/$APP_REPO/releases/download/$TAG/Picky-$VERSION.zip"
NEW_RELEASE_URL="https://github.com/$APP_REPO/releases/new?tag=$TAG&title=Picky+$VERSION"
BRANCH=$(git branch --show-current)

# Everything must match the release that was built.
[[ -f "$ZIP" ]] || fail "$ZIP not found. Run make release first."
grep -q "^  version \"$VERSION\"" "$CASK" || fail "$CASK isn't at version $VERSION. Run make release first."
SHA=$(shasum -a 256 "$ZIP" | cut -d' ' -f1)
grep -q "^  sha256 \"$SHA\"" "$CASK" || fail "$CASK's sha256 doesn't match $ZIP. Run make release again."

# Only the cask may be uncommitted: anything else wasn't meant to be in the release.
OTHER_CHANGES=$(git status --porcelain | grep -v " $CASK\$" || true)
[[ -z "$OTHER_CHANGES" ]] || fail "uncommitted changes besides $CASK:
$OTHER_CHANGES"

[[ -n "$BRANCH" ]] || fail "not on a branch."
git ls-remote "$TAP_URL" >/dev/null 2>&1 || fail "tap repo $TAP_REPO not found. Create it on github.com (public)."

# GitHub answers 302 (a redirect to the file) once the release has the zip.
release_is_online() {
  [[ "$(curl -s -o /dev/null -w '%{http_code}' -I "$ZIP_URL")" == 302 ]]
}

# An existing tag is fine only when an earlier run got that far: the tag is on
# HEAD and HEAD has this cask. Then the run picks up where it stopped.
LOCAL_TAG=$(git rev-parse -q --verify "refs/tags/$TAG^{commit}" || true)
# The last line is the commit an annotated tag points to.
REMOTE_TAG=$(git ls-remote --tags origin "refs/tags/$TAG" "refs/tags/$TAG^{}" 2>/dev/null | tail -1 | cut -f1 || true)
RESUME=""
if [[ -n "$LOCAL_TAG$REMOTE_TAG" ]]; then
  HEAD_COMMIT=$(git rev-parse HEAD)
  for commit in $LOCAL_TAG $REMOTE_TAG; do
    [[ "$commit" == "$HEAD_COMMIT" ]] || fail "tag $TAG already exists on another commit. Bump MARKETING_VERSION in project.yml."
  done
  git diff --quiet HEAD -- "$CASK" || fail "tag $TAG already exists, but $CASK has changed since. Bump MARKETING_VERSION in project.yml."
  RESUME=1
fi

cat <<MSG
Publish Picky $VERSION:
  - commit $CASK and push $BRANCH to origin
  - tag $TAG and push it
  - open the GitHub release page for $TAG, where you attach $ZIP and publish
  - update Casks/picky.rb in $TAP_REPO and push it
MSG
[[ -z "$RESUME" ]] || echo "Tag $TAG already exists on HEAD: finishing an earlier, partial publish."
read -r -p "Continue? [y/N] " answer
[[ "$answer" == [yY] ]] || fail "cancelled, nothing was changed."

echo "==> Committing the cask"
# Against HEAD, so a staged cask counts too.
if ! git diff --quiet HEAD -- "$CASK"; then
  run git commit -m "Release $VERSION" -- "$CASK"
fi
run git push origin "$BRANCH"

echo "==> Tagging $TAG"
[[ -n "$LOCAL_TAG" ]] || run git tag "$TAG"
[[ -n "$REMOTE_TAG" ]] || run git push origin "$TAG"

echo "==> GitHub release"
if release_is_online; then
  echo "  already published"
elif [[ -n "${DRY_RUN:-}" ]]; then
  echo "  [dry run] open $NEW_RELEASE_URL"
else
  open "$NEW_RELEASE_URL"
  open -R "$ZIP"
  echo "  In the browser: attach $ZIP (shown in Finder, don't rename it) and publish."
  until release_is_online; do
    read -r -p "  Press Enter once the release is published. " _
    release_is_online || echo "  $ZIP_URL isn't online yet."
  done
  echo "  published"
fi

echo "==> Updating the tap ($TAP_REPO)"
if [[ -d "$TAP_DIR/.git" ]]; then
  # The first push into the empty tap may have failed: no main to pull yet.
  # Named in full, since that failed push never set the upstream.
  if git -C "$TAP_DIR" ls-remote --exit-code --heads origin main >/dev/null; then
    run git -C "$TAP_DIR" pull --ff-only origin main
  fi
else
  run rm -rf "$TAP_DIR"
  run git clone "$TAP_URL" "$TAP_DIR"
fi
run mkdir -p "$TAP_DIR/Casks"
run cp "$CASK" "$TAP_DIR/Casks/picky.rb"
run git -C "$TAP_DIR" add Casks/picky.rb
# Nothing to commit when an earlier run already updated the tap.
if [[ -n "${DRY_RUN:-}" ]] || ! git -C "$TAP_DIR" diff --cached --quiet; then
  run git -C "$TAP_DIR" commit -m "picky $VERSION"
fi
# Always to main: the first push into the new, empty tap creates the branch
# (whatever the local git default branch is) and sets it as upstream.
run git -C "$TAP_DIR" push -u origin HEAD:main

echo
echo "Published Picky $VERSION. Install or update with:"
echo "  brew update && brew upgrade --cask picky   (or: brew install --cask stanko/apps/picky)"
