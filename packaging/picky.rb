# Homebrew cask for Picky. scripts/release.sh updates version and sha256;
# scripts/publish.sh copies it to Casks/picky.rb in the Stanko/homebrew-apps tap.
cask "picky" do
  version "0.1.7"
  sha256 "38da0f754a818fb32296d58ceb72e2062ebebb25b13329e811186fe9025d3200"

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
