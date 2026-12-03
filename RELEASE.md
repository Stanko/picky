# Releasing Picky

Replace `0.1.0` below with the version you are releasing.

## Once

1. Create the signing certificate:

   ```bash
   scripts/create-release-cert.sh
   ```

   Save the `.p12` file it writes and its password somewhere safe (a password manager), then delete the file. Every release must be signed with this certificate. With a new one, users have to grant the Screen Recording permission again.

2. Create a public `homebrew-apps` repo on GitHub and clone it next to this one:

   ```bash
   git clone git@github.com:Stanko/homebrew-apps.git ../homebrew-apps
   ```

## Every release

1. Set the new version (`MARKETING_VERSION`) in `project.yml` and commit.

2. Build, sign and zip the app. This also updates the version and checksum in `packaging/picky.rb`.

   ```bash
   make release
   ```

3. Commit the cask, tag the release and push both:

   ```bash
   git commit -m "Release 0.1.0" packaging/picky.rb
   git tag v0.1.0
   git push origin HEAD v0.1.0
   ```

4. Open [github.com/Stanko/picky/releases/new](https://github.com/Stanko/picky/releases/new), pick the `v0.1.0` tag, attach `build/Picky-0.1.0.zip` and publish. Don't rename the zip, the cask expects that name.

5. Update the tap:

   ```bash
   mkdir -p ../homebrew-apps/Casks
   cp packaging/picky.rb ../homebrew-apps/Casks/picky.rb
   git -C ../homebrew-apps add Casks
   git -C ../homebrew-apps commit -m "picky 0.1.0"
   git -C ../homebrew-apps push origin HEAD
   ```

6. Check that it installs:

   ```bash
   brew update
   brew install --cask stanko/apps/picky
   ```

   Use `brew upgrade --cask picky` if it's already installed.
