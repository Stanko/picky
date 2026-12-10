# Releasing Picky

Replace `0.1.0` below with the version you are releasing.

## Once

1. Create the signing certificate:

   ```bash
   scripts/create-release-cert.sh
   ```

   Save the `.p12` file it writes and its password somewhere safe (a password manager), then delete the file. Every release must be signed with this certificate. With a new one, users have to grant the Screen Recording permission again.

2. Create a public, empty `homebrew-apps` repo on GitHub. This is the Homebrew tap.

3. Install the GitHub CLI (`gh`) and run `gh auth login` with an account that can publish releases. Git must also have SSH push access to both repositories.

## Every release

1. Set the new version (`MARKETING_VERSION`) in `project.yml` and commit.

2. Build, sign and zip the app. This also updates the version and checksum in `packaging/picky.rb`.

   ```bash
   make release
   ```

3. Publish:

   ```bash
   make publish
   ```

   The script commits the cask, pushes the branch and tag, and uses `gh` to upload `build/Picky-0.1.0.zip` and publish the GitHub release. After verifying the uploaded checksum, it updates the Homebrew tap. If a step fails, rerun `make publish` with the same zip to finish the release.

   `DRY_RUN=1 make publish` only prints what it would do.

4. Check that it installs:

   ```bash
   brew update
   brew install --cask stanko/apps/picky
   ```

   Use `brew upgrade --cask picky` if it's already installed.
