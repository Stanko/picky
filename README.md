# Picky

A simple color picker for MacOS.

I tried a lot of pickers and they either got too bloated or I didn't like the user experience. I decided to build one (with the help of AI) to match my needs.

<img src="./screenshot.png" alt="Picky in action" width="445">

## Features

- Lives in the menu bar, no dock icon
- Open it by the global shortcut or clicking the menu bar icon
- Zoom in / out using `⌘` + scroll or `+` / `-`
- Shift + Click to select multiple time
- Keyboard controls
  - Move it using arrows (hold Shift to jump quicker)
  - Enter to select
- Select a color profile and color format

## Shortcuts

## Requirements

- MacOS 14 or newer.
- Screen Recording permission. MacOS needs it to let the app read colors from the screen. Picky asks for it the first time you use the picker.

## Install

```bash
brew install --cask stanko/tap/picky
```

Or download the zip from [Releases](https://github.com/Stanko/picky/releases) and move `Picky.app` to `/Applications`.

The first time you pick a color, macOS asks for the Screen Recording permission. Turn it on for Picky in System Settings → Privacy & Security → Screen & System Audio Recording.

Picky is not notarized by Apple (that needs a paid developer account), so macOS blocks it when it's downloaded from the internet. The Homebrew cask takes care of that. If you downloaded the zip yourself, run:

```bash
xattr -dr com.apple.quarantine /Applications/Picky.app
```

## Build from source

Build it from source.

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
brew install xcodegen
```

Then build and install it to `/Applications`:

```bash
make install
```

## Development

```bash
make run
```

```bash
make test
```

The build is ad-hoc signed by default, so anyone can build it. The catch is that MacOS forgets the Screen Recording permission after every rebuild. To avoid that, sign with your own Apple Development identity. See [Config/Signing.xcconfig](Config/Signing.xcconfig).
