# Homebrew cask for Picky. scripts/release.sh updates version and sha256;
# scripts/publish.sh copies it to Casks/picky.rb in the Stanko/homebrew-apps tap.
cask "picky" do
  version "0.1.0"
  sha256 "1ee234296645afc6519c2a9351e31b7f44912096e532c77d37b90a83d82faf20"

  url "https://github.com/Stanko/picky/releases/download/v#{version}/Picky-#{version}.zip"
  name "Picky"
  desc "Color picker for the menu bar"
  homepage "https://github.com/Stanko/picky"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  app "Picky.app"

  # Picky isn't notarized, so macOS would block it on first launch.
  # Remove the quarantine flag the download got.
  postflight_steps do
    run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{appdir}}/Picky.app"]
  end

  uninstall quit: "io.muffinman.Picky"

  zap trash: "~/Library/Preferences/io.muffinman.Picky.plist"
end
