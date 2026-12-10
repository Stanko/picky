#!/bin/bash
# Publishes the release built by scripts/release.sh (make release):
#   1. commits the updated cask (packaging/picky.rb) and pushes the branch,
#   2. tags v<version> and pushes the tag,
#   3. creates the GitHub release, uploads the zip, and publishes it with gh,
#   4. copies the cask to Casks/picky.rb in the Homebrew tap repo and pushes it.
# Requires GitHub CLI authentication and SSH access to the repositories.
# Run: scripts/publish.sh   (or: make publish)
#
# DRY_RUN=1 prints the commands instead of running them.
# APP_REPO / TAP_REPO override the GitHub repos.

set -euo pipefail
export GH_PROMPT_DISABLED=1 GIT_TERMINAL_PROMPT=0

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
ASSET="Picky-$VERSION.zip"
ZIP="build/$ASSET"
BRANCH=$(git branch --show-current)

# Everything must match the release that was built.
[[ -f "$ZIP" ]] || fail "$ZIP not found. Run make release first."
grep -Fxq "  version \"$VERSION\"" "$CASK" || fail "$CASK isn't at version $VERSION. Run make release first."
SHA=$(shasum -a 256 "$ZIP" | cut -d' ' -f1)
grep -Fxq "  sha256 \"$SHA\"" "$CASK" || fail "$CASK's sha256 doesn't match $ZIP. Run make release again."

# Only the cask may be uncommitted: anything else wasn't meant to be in the release.
OTHER_CHANGES=$(git status --porcelain | grep -v " $CASK\$" || true)
[[ -z "$OTHER_CHANGES" ]] || fail "uncommitted changes besides $CASK:
$OTHER_CHANGES"

[[ -n "$BRANCH" ]] || fail "not on a branch."

# An existing tag is fine only when an earlier run got that far: the tag is on
# HEAD and HEAD has this cask. Then the run picks up where it stopped.
LOCAL_TAG=$(git rev-parse -q --verify "refs/tags/$TAG^{commit}" || true)
REMOTE_TAG=""
if [[ -z "${DRY_RUN:-}" ]]; then
  command -v gh >/dev/null || fail "install GitHub CLI (gh) before publishing."
  gh auth status --hostname github.com >/dev/null 2>&1 || fail "sign in with gh auth login before publishing."
  git ls-remote "$TAP_URL" >/dev/null || fail "couldn't access tap repo $TAP_REPO."
  # The last line is the commit an annotated tag points to.
  REMOTE_TAG=$(git ls-remote --tags origin "refs/tags/$TAG" "refs/tags/$TAG^{}" | tail -1 | cut -f1)
fi

if [[ -d "$TAP_DIR/.git" ]]; then
  [[ "$(git -C "$TAP_DIR" config --get remote.origin.url)" == "$TAP_URL" ]] ||
    fail "$TAP_DIR is a checkout of a different tap."
  [[ -z "$(git -C "$TAP_DIR" status --porcelain -- Casks/picky.rb)" ]] ||
    cmp -s "$CASK" "$TAP_DIR/Casks/picky.rb" ||
    fail "$TAP_DIR/Casks/picky.rb has changes that would be overwritten."
fi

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
  - upload $ZIP and publish $TAG on GitHub
  - update Casks/picky.rb in $TAP_REPO and push it
MSG
[[ -z "$RESUME" ]] || echo "Tag $TAG already exists on HEAD: finishing an earlier, partial publish."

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
create_release=(gh release create "$TAG" --repo "$APP_REPO" --verify-tag --title "Picky $VERSION" --generate-notes --draft)
upload_asset=(gh release upload "$TAG" "$ZIP" --repo "$APP_REPO")
publish_release=(gh release edit "$TAG" --repo "$APP_REPO" --draft=false)

release_status() {
  gh release view "$TAG" --repo "$APP_REPO" --json isDraft,assets \
    --jq "[.isDraft, ([.assets[] | select(.name == \"$ASSET\") | (.digest // \"missing digest\")][0] // \"\")] | @tsv"
}

if [[ -n "${DRY_RUN:-}" ]]; then
  run "${create_release[@]}"
  run "${upload_asset[@]}"
  run "${publish_release[@]}"
else
  # A retry can find a draft with or without the asset, or a published release.
  if ! RELEASE_STATUS=$(release_status 2>/dev/null); then
    "${create_release[@]}"
    RELEASE_STATUS=$(release_status)
  fi
  IFS=$'\t' read -r IS_DRAFT ASSET_DIGEST <<< "$RELEASE_STATUS"
  if [[ -z "$ASSET_DIGEST" ]]; then
    "${upload_asset[@]}"
    RELEASE_STATUS=$(release_status)
    IFS=$'\t' read -r IS_DRAFT ASSET_DIGEST <<< "$RELEASE_STATUS"
  fi
  [[ "$ASSET_DIGEST" == "sha256:$SHA" ]] ||
    fail "GitHub asset $ASSET doesn't match $ZIP."
  if [[ "$IS_DRAFT" == true ]]; then
    "${publish_release[@]}"
  else
    echo "  already published"
  fi
fi

echo "==> Updating the tap ($TAP_REPO)"
if [[ -d "$TAP_DIR/.git" ]]; then
  # The first push into the empty tap may have failed: no main to pull yet.
  # Named in full, since that failed push never set the upstream.
  if [[ -n "${DRY_RUN:-}" ]] || git -C "$TAP_DIR" ls-remote --exit-code --heads origin main >/dev/null; then
    run git -C "$TAP_DIR" pull --ff-only origin main
  fi
else
  run git clone "$TAP_URL" "$TAP_DIR"
fi
run mkdir -p "$TAP_DIR/Casks"
run cp "$CASK" "$TAP_DIR/Casks/picky.rb"
run git -C "$TAP_DIR" add Casks/picky.rb
# Nothing to commit when an earlier run already updated the tap.
if [[ -n "${DRY_RUN:-}" ]] || ! git -C "$TAP_DIR" diff --cached --quiet -- Casks/picky.rb; then
  run git -C "$TAP_DIR" commit -m "picky $VERSION" -- Casks/picky.rb
fi
# Always to main: the first push into the new, empty tap creates the branch
# (whatever the local git default branch is) and sets it as upstream.
run git -C "$TAP_DIR" push -u origin HEAD:main

[[ -z "${DRY_RUN:-}" ]] || exit 0
echo
echo "Published Picky $VERSION. Install or update with:"
echo "  brew update && brew upgrade --cask picky   (or: brew install --cask stanko/apps/picky)"
