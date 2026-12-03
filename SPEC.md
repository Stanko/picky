# Picky — spec

A small, native macOS color picker that lives in the menu bar.

- Swift + AppKit, SwiftUI for the settings window.
- macOS 14+.
- Open source, distributed via GitHub releases and Homebrew. No App Store.

## Menu bar

- **Left click** → opens the picker.
- **Right click** → opens the popover.
- **Icon**
  - A filled circle (15px diameter in an 18px image) in the last picked color, with a 1px outline. Updated after every pick, and when a history swatch is clicked.
  - The outline is the label color at 50% opacity, following the menu bar's effective appearance (light/dark, which changes with the wallpaper). It is opaque when Reduce Transparency or Increase Contrast is on.
  - The icon is redrawn when either changes.
  - Before anything is picked: a solid circle in the menu bar's label color, with no outline, matching other menu bar icons.
- No Dock icon.

## Global shortcut

- Default: `⌃⌥⌘P`.
- Configurable in settings.
- Opens the picker, the same as a left click on the icon.

## Picker

The picker is live and updates continuously, so it works on video and animations.

### Loupe

Colors follow the system appearance (there is no theme setting).

- A circle, sized from settings (100–300px, default 200).
- Inside: magnified screen pixels, sampled from physical pixels (Retina aware).
- **Pixel grid:** black with a slight blue tint, at 10% opacity, always visible. The same in light and dark mode.
- **Cell size (zoom):** min 4pt, max 20pt, default 8pt. One zoom step = 1pt.
  - The visible pixel count is always odd, so there is a true center pixel.
- **Center cell:** highlighted, because it is the pixel that gets picked.
- **Ring:** a 5px band at the circle's edge, drawn over the grid.
  - A 1px outer outline on its outer edge and a 1px inner outline on its inner edge, both drawn over the ring, so the outlines are never see-through.
  - The visible solid ring between the outlines is 3px.
  - Light mode: ring white; both outlines in the grid color, which reads as light gray over white.
  - Dark mode: ring `#1a1b1e`; both outlines opaque `#2c2e33`.
- **Draw order:** pixels → grid → center cell highlight → ring → outlines.
- The system cursor is hidden while picking.

### Info overlay

- A label with a 4px corner radius, showing a small swatch and the color code in the current format.
- Centered under the loupe. If there's no room below (screen edge), it moves above the loupe.
- Shifted horizontally as needed to stay on screen.

### Input

| Input | Action |
|---|---|
| Click | Pick: copy to clipboard, add to history, update the menu bar icon, close |
| Return / Enter | Same as click |
| Shift + click, Shift + Return | Pick, but keep the picker open (multi-pick). The clipboard holds the latest pick |
| Esc | Cancel |
| Arrow keys | Move exactly one physical pixel on the current screen, stopping at its edges. The mouse cursor moves with it |
| Shift + arrow keys | Move 10 physical pixels |
| `+` / `=`, `-` | Zoom in / out by one step |
| ⌘ + scroll | Zoom in / out (plain scroll does nothing). On a trackpad, about 6pt of scrolling = one step |

- Zoom changes made in the picker are saved to settings.

### Multiple displays

- One overlay window per display.
- Each display has its own scale factor and color profile.

### Overlay window

- A non-activating panel, so keyboard input works even when macOS doesn't bring Picky to the front (e.g. when opened with the global shortcut).

### Closing on its own

The picker closes by itself when:

- Displays change (connected, disconnected or rearranged).
- A capture stream stops (e.g. Screen Recording permission was revoked).
- The user switches to another app.

## Popover (right click)

- Format dropdown, with a "Color format" label above it.
- Color history: the last 20 colors in a 5×4 grid.
  - Separate rounded-square swatches with a 6px gap. Empty slots are outlined.
  - Ordered by most recently used.
  - Clicking a swatch copies it in the current format and profile, closes the popover, makes it the menu bar icon color, and moves it to the front of the history. No checkmark feedback.
  - History is kept between launches.
- Two menu-style rows at the bottom, highlighted on hover like native menu items:
  - "Preferences…" (⌘,)
  - "Quit Picky" (⌘Q)

## Color

### Profiles

The chosen profile sets the numbers; the format only sets the syntax.

- Display Native (no conversion, default)
- Display P3
- sRGB IEC61966-2.1
- Generic RGB
- Adobe RGB (1998)

### Formats

There is no alpha in any format, because screen pixels are always opaque.

| Format | Example |
|---|---|
| CSS HEX (default) | `#3a7bd5` |
| CSS RGB | `rgb(58 123 213)` |
| CSS OKLCH | `oklch(58.2% 0.155 258.4)` |
| CSS Display P3 | `color(display-p3 0.27 0.48 0.81)` |
| Plain RGB | `58, 123, 213` |

- OKLCH and Display P3 are computed from the absolute color, so they are correct regardless of the profile setting.

## Settings

A window with three tabs. There is no theme setting; the app always follows the system appearance.

- **Window title:** always "Picky", not the tab name.
- **Tab bar:** custom, not the system toolbar.
  - Each tab is a Lucide icon (20px) above a 12px label, with a gap between them. Tab buttons have 8px vertical and 10px horizontal padding.
  - A separator between the tab bar and the content, on every tab.
  - The title bar and tab bar share a slightly lighter background than the tab content below the separator, in both light and dark mode.
- **Size:** all tabs share one width (400px); the window height follows the selected tab.
- Reopens on the last selected tab.

### General (`settings` icon)

- Start at login (off by default).
  - If macOS needs the user's approval (they turned Picky off in Login Items before), the toggle stays on and System Settings › Login Items opens.
- Show settings at start (off by default).
- Picker shortcut (`⌃⌥⌘P`).
  - Shows "Click to set" when empty.
  - Clicking it starts recording and shows "Press shortcut" in the primary text color.
  - While recording: Esc cancels, Delete clears the shortcut, and the global shortcut is paused.
  - Rejects Command-only combinations (⌘C, ⌘V…) and Shift-only or Option-only combinations.
- Screen Recording permission row, shown only when it's missing, with a button to grant access (see Permissions).

### Picker (`pipette` icon)

- Size: slider, 100–300px, default 200.
- Zoom (cell size): slider, 4–20pt, default 8. Kept in sync with zoom changes made in the picker.
- Profile.
- Format.
- **Preview** at the very bottom: a static picker drawn exactly like the real one (loupe, ring, outlines, grid, center cell, color label) and updated live as the settings change.
  - Full window width, flush to the edges: just the image background, with no card, padding or rounded corners.
  - Fixed height that fits the largest picker (300px) plus its label underneath; it never resizes.
  - Image background (a color gradient for now).
  - No interaction.

### About (`info` icon)

- App icon, name and version.
- "Made by Stanko", with a link to https://muffinman.io.
- A link to the project on GitHub (https://github.com/Stanko/picky).

## Permissions

- **Screen Recording** is the only permission needed. Without it, the picker can't capture other apps' pixels.
  - The first request shows only the system prompt.
  - Later requests open System Settings › Privacy & Security › Screen Recording.
  - macOS checks access once per run, so a new grant only works after a restart. macOS offers "Quit & Reopen", but not always. After a request, the settings row says to restart and has "Open Settings…" and "Restart" buttons. Using the picker again in the same run shows that row and doesn't reopen System Settings.
  - If access is turned off while Picky runs, a refused capture marks it as missing until restart.
- The global shortcut uses Carbon hotkeys and needs no permission.
- Keyboard and scroll input while picking go to our own window and need no permission.
- macOS 15 periodically asks the user to re-confirm screen capture access. This is OS behavior we can't avoid.

## Architecture

| Area | Choice |
|---|---|
| Project | XcodeGen (`project.yml`); the generated `.xcodeproj` is not committed |
| Info.plist | Not a committed file: generated from build settings in `project.yml` (`GENERATE_INFOPLIST_FILE`, `INFOPLIST_KEY_*` for display name, `LSUIElement` and category; version from `MARKETING_VERSION`) |
| Signing | A shared `signing` setting group in `project.yml`; identity and team come from `Config/Signing.xcconfig` plus the git-ignored `Config/Local.xcconfig` |
| Tooling | `make build` (Debug; `make build CONFIG=Release` for Release), `make run` (quits a running Picky Dev, waits for it to exit, opens the new build; Debug builds are "Picky Dev" with their own bundle ID, so their Screen Recording permission is separate from the installed app), `make test` (color formatting unit tests in `PickyTests/`), `make install` (`scripts/install.sh`: Release build, quits Picky, replaces `/Applications/Picky.app`, launches it), `make release` and `make publish` (see Distribution), `make quit`, `make clean` |
| Formatting | swift-format, configured in `.swift-format` |
| Capture | ScreenCaptureKit `SCStream` per display, excluding our own windows |
| Rendering | Loupe redraws on every mouse move from the latest frame, so movement never waits on capture |
| Loupe drawing | Core Animation with nearest-neighbor magnification |
| Picker window | Non-activating `NSPanel` per display |
| Color pipeline | `CGColorSpace` / ColorSync conversion; own OKLCH math. Captured pixels use the color space the capture buffer is tagged with, falling back to the display's own |
| Settings storage | `UserDefaults` / `@AppStorage` |
| Launch at login | `SMAppService.mainApp` |
| Shortcut | `KeyboardShortcuts` (sindresorhus), via SwiftPM |
| Icons | Lucide SVGs in the asset catalog |

## Distribution

- GitHub releases plus a personal Homebrew tap (`Stanko/homebrew-apps`, shared by all my apps): `brew install --cask stanko/apps/picky`. No paid Apple Developer Program, so no Developer ID, no notarization and no official `homebrew/cask`.
- **Signing:** releases are signed with a self-signed "Picky Release" certificate, valid for 100 years, made once by `scripts/create-release-cert.sh`. macOS ties the Screen Recording permission to the signature, so every release must use the same certificate. If it's lost, every user has to grant the permission again. The `.p12` backup is kept outside the repo.
- **Quarantine:** without notarization, Gatekeeper blocks downloaded copies. The cask removes the quarantine flag after install (`postflight_steps` running `xattr`). Manual downloads need the same `xattr` command, documented in the README.
- **Release build:** `make release` builds Release for Apple Silicon and Intel, re-signs the app with the release certificate (hardened runtime, no entitlements), verifies the signature, zips it to `build/Picky-<version>.zip` and updates version and sha256 in `packaging/picky.rb`. `make publish` (`scripts/publish.sh`) then, after a confirmation: commits the cask and pushes the branch, tags and pushes `v<version>`, opens the GitHub "new release" page for you to attach the zip and publish, waits until the zip is online, and copies the cask to `Casks/picky.rb` in the tap and pushes it. `DRY_RUN=1` prints the commands instead. Only git and curl, no `gh`. Steps in `RELEASE.md`.
- **During development:** sign with a stable Apple Development identity. Ad-hoc signing changes the signature on each build, and macOS then resets the Screen Recording permission every time.

## Milestones

1. **Skeleton:** XcodeGen project, menu bar item, left vs right click, settings window, saved preferences, launch at login.
2. **Capture:** Screen Recording permission flow and the permissions section in settings.
3. **Picker:** overlay windows, live loupe, grid, center cell, zoom, keyboard input, pick and multi-pick.
4. **Color:** profiles, formats, info overlay.
5. **Popover:** format dropdown, history, Preferences and Quit rows.
6. **Polish:** tinted menu bar icon, global shortcut, multiple displays, placeholder app icon.
7. **Release:** release signing, GitHub release, Homebrew tap.
