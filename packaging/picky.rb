# Homebrew cask for Picky. scripts/release.sh updates version and sha256;
# scripts/publish.sh copies it to Casks/picky.rb in the Stanko/homebrew-apps tap.
cask "picky" do
  version "0.1.2"
  sha256 "b897dc66ec49d1fb3be9a89a574ecf3b119ba5315d45a3f3c0d01e0db16b641e"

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
