#!/bin/bash
# Publishes the release built by scripts/release.sh (make release):
#   1. commits the updated cask (packaging/picky.rb) and pushes the branch,
#   2. tags v<version> and pushes the tag,
#   3. creates the GitHub release with build/Picky-<version>.zip,
#   4. copies the cask to Casks/picky.rb in the Homebrew tap repo and pushes it.
# Asks for confirmation before changing anything.
# Run: scripts/publish.sh   (or: make publish)
#
# DRY_RUN=1 prints the commands instead of running them.
# APP_REPO / TAP_REPO override the GitHub repos.

set -euo pipefail

cd "$(dirname "$0")/.."

APP_REPO="${APP_REPO:-Stanko/picky}"
TAP_REPO="${TAP_REPO:-Stanko/homebrew-apps}"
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
command -v gh >/dev/null || fail "the GitHub CLI (gh) is required: brew install gh"
gh auth status >/dev/null 2>&1 || fail "gh isn't logged in: gh auth login"
gh repo view "$TAP_REPO" >/dev/null 2>&1 || fail "tap repo $TAP_REPO not found. Create it: gh repo create $TAP_REPO --public"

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
  - create the GitHub release $TAG on $APP_REPO with $ZIP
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

echo "==> Creating the GitHub release"
if gh release view "$TAG" --repo "$APP_REPO" >/dev/null 2>&1; then
  echo "  already exists"
else
  run gh release create "$TAG" "$ZIP" --repo "$APP_REPO" --title "Picky $VERSION" --generate-notes
fi

echo "==> Updating the tap ($TAP_REPO)"
if [[ -d "$TAP_DIR/.git" ]]; then
  run git -C "$TAP_DIR" pull --ff-only
else
  run rm -rf "$TAP_DIR"
  run gh repo clone "$TAP_REPO" "$TAP_DIR"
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
