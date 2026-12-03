# Picky

A lightweight color picker for macOS.

I tried a lot of pickers and they either got too bloated or I didn't like the user experience. I decided to build one (with the help of AI) to match my needs.

<img src="./screenshot.png" alt="Picky in action" width="445">

## Features

- Lives in the menu bar, no dock icon
- Open it with a global shortcut (configurable) or by clicking the menu bar icon
- Picking copies the color to the clipboard
- Zoom in / out using `⌘` + scroll or `+` / `-`
- Shift + click to pick multiple colors without closing the picker
- Keyboard controls
  - Move the picker with the arrow keys (hold Shift to jump quicker)
  - Enter to select
- Choose the output format (hex, RGB, OKLCH, …) and color profile (sRGB, Display P3, …)
- Recent colors are shown in the popover, click one to copy it again

## Requirements

- macOS 14 or newer.
- Screen Recording permission. macOS needs it to let the app read colors from the screen. Picky asks for it the first time you use the picker.

## Install

```bash
brew install --cask stanko/apps/picky
```

Or download the zip from [Releases](https://github.com/Stanko/picky/releases) and move `Picky.app` to `/Applications`.

The first time you pick a color, macOS asks for the Screen Recording permission. Turn it on for Picky in System Settings → Privacy & Security → Screen & System Audio Recording.

### "Picky can't be opened"

Picky is not notarized by Apple (notarization requires a paid developer account), so macOS blocks it when it's downloaded from the internet. The Homebrew cask takes care of that. If you downloaded the zip yourself, run:

```bash
xattr -dr com.apple.quarantine /Applications/Picky.app
```

## Build from source

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
brew install xcodegen
```

Then build and install it to `/Applications`:

```bash
make install
```

## Development

Build and run:

```bash
make run
```

Run tests:

```bash
make test
```

### Releasing

1. Once: create the signing certificate with `scripts/create-release-cert.sh` (back up the `.p12` it writes) and the tap repo with `gh repo create Stanko/homebrew-apps --public`.
2. Bump `MARKETING_VERSION` (and `CURRENT_PROJECT_VERSION`) in `project.yml` and commit.
3. `make release` builds, signs and zips the app, and updates the cask.
4. `make publish` commits the cask, tags the version, creates the GitHub release and updates the tap. It asks before changing anything; `DRY_RUN=1 make publish` only prints the commands.

### App icon

The app icon is drawn in code by `scripts/create-icon.swift`. To change it, edit the script and regenerate every size in `Picky/Resources/Assets.xcassets/AppIcon.appiconset`:

```bash
swift scripts/create-icon.swift
```

### Signing

The build is ad-hoc signed by default, so anyone can build it. The catch is that macOS forgets the Screen Recording permission after every rebuild.

To keep the permission, sign with your own Apple Development identity. Create `Config/Local.xcconfig` (it's git-ignored) with:

```
PICKY_SIGN_IDENTITY = Apple Development
PICKY_TEAM = <your team ID>
```

## Contributing

Contributions are welcome, but I plan to keep it very light on purpose.
