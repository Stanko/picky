# Releasing Picky

Replace `0.1.0` below with the version you are releasing.

## Once

1. Create the signing certificate:

   ```bash
   scripts/create-release-cert.sh
   ```

   Save the `.p12` file it writes and its password somewhere safe (a password manager), then delete the file. Every release must be signed with this certificate. With a new one, users have to grant the Screen Recording permission again.

2. Create a public, empty `homebrew-apps` repo on GitHub. This is the Homebrew tap.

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

   It commits the cask, tags `v0.1.0` and pushes both. Then it opens the GitHub release page and shows the zip in Finder. Attach `build/Picky-0.1.0.zip` (don't rename it), publish, and press Enter in the terminal. Last, it copies the cask into the tap and pushes it.

   `DRY_RUN=1 make publish` only prints what it would do.

4. Check that it installs:

   ```bash
   brew update
   brew install --cask stanko/apps/picky
   ```

   Use `brew upgrade --cask picky` if it's already installed.
