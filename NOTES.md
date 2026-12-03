# Picky — notes

A simple native color picker for macOS. I had a license for Sip (https://sipapp.io) and still like its overall idea and UX, but it became really bloated. This is a much simpler picker.

Full details are in [SPEC.md](SPEC.md).

## High level features

* Lives in the menu bar, no Dock icon
* Click on the menu bar icon (or global shortcut) opens the picker
  * Default shortcut `⌃⌥⌘P`, configurable in settings
* Picker is a circle, the edge is a 5px ring with a 1px outline on its outer and inner edge, so the visible solid ring is 3px
  * Light mode: white ring, both outlines in the grid color (reads as light gray over white)
  * Dark mode: `#1a1b1e` ring, both outlines opaque `#2c2e33`
  * The ring is drawn over the grid, and the outlines over the ring, so they're never see-through
  * Inside is a pixel grid, black with a slight blue tint at 10% opacity, always visible (same in light and dark mode)
  * The center cell is highlighted, since that's the pixel that gets picked
  * The picker is live: it keeps updating, so it works on video and animations
* Zoom changes the grid cell size: min 4px, max 20px, default 8px, 1px per step
  * `+` / `-` keys, or ⌘ + mouse/trackpad scroll (on a trackpad ~6pt of scrolling = one step)
  * A modifier is required, so plain scroll doesn't change the zoom by accident
* Picking
  * Click or Return picks: copies to the clipboard, adds to history, updates the menu bar icon, closes the picker
  * Shift + click or Shift + Return picks and keeps the picker open (multi-pick); the clipboard holds the latest pick
  * Arrow keys nudge exactly one physical pixel, Shift + arrows 10, stopping at the screen's edges; the mouse cursor follows
  * Esc cancels
  * It closes on its own when displays change (connected/disconnected/rearranged), when capture stops (e.g. permission revoked), or when I switch to another app
  * Keyboard works even if macOS doesn't bring Picky to the front (e.g. opened with the global shortcut)
* Under the picker, centered, there is a small label, rounded corners (4px), showing a small color swatch and the color code
  * If there's no room below (screen edge), it moves above the picker, and it shifts sideways to stay on screen
* Permissions: Screen Recording is the only one needed
  * The first request shows just the system prompt; later ones open System Settings › Privacy & Security › Screen Recording
  * Zooming, keyboard input and the global shortcut don't need any permission
* Picked colors use the color space the captured frame is tagged with, falling back to the display's own
* No theme setting, the app always follows the system appearance
* Settings — three tabs, reopens on the last selected tab
  * Window title is always "Picky", not the tab name
  * Custom tab bar, not the system toolbar: 20px Lucide icons with a gap above a 12px label, 8px vertical / 10px horizontal padding around each tab, and a separator between the tabs and the content
  * The title bar and tab bar share a slightly lighter background than the content below the separator (light and dark mode)
  * All tabs are the same width (460px); the window height follows the tab
  * General (settings icon)
    * Start at login — off by default
      * If macOS needs my approval (I turned Picky off in Login Items before), the toggle stays on and System Settings › Login Items opens
    * Show settings at start — on by default
    * Picker shortcut — `⌃⌥⌘P`
      * Shows "Click to set" when empty; after clicking it shows "Press shortcut" (primary text color) while recording
      * While recording, Esc cancels, Delete clears it, and the global shortcut is paused
      * Command-only (⌘C, ⌘V…) and Shift/Option-only combinations are rejected
    * Permissions — only shown if missing: a button to grant Screen Recording access
  * Picker (pipette icon)
    * The size of the picker, slider between 100-300px, 200 default
    * The zoom of the picker, slider between 4-20px, 8 default; when changed in the picker itself it is saved here too
    * Color profiles — default Display Native
      * Display Native
      * Display P3
      * sRGB IEC61966-2.1
      * Generic RGB
      * Adobe RGB
    * Pick formats — no alpha anywhere, screen pixels are always opaque. Default CSS HEX
      * CSS HEX `#3a7bd5`
      * CSS RGB `rgb(R G B)`
      * CSS OKLCH `oklch(L C H)`
      * CSS Display P3 `color(display-p3 r g b)`
      * Plain RGB `R G B`
    * At the very bottom, a live preview of the picker (loupe, edge, outlines, grid, center cell, color label), updating as the settings change
      * Full window width, flush to the edges: just the image background, no card, padding or rounded corners
      * Tall enough for the largest picker (300px) plus its label underneath, never resizes
      * Image background, a color gradient for now
      * No interaction
  * About (info icon)
    * App icon, name and version
    * "Made by Stanko", link to https://muffinman.io
    * GitHub link to the project (https://github.com/Stanko/picky)

* Right click opens the popover
  * Format dropdown, with a "Color format" label above it
  * Color history, last 20 swatches in a 5x4 grid: separate rounded squares with a 6px gap, empty slots outlined
    * Most recently used first
    * Clicking a swatch copies it in the current format/profile, closes the popover, makes it the menu bar icon color and moves it to the front. No checkmark
  * Two menu-style rows at the bottom, highlighted on hover like native menu items: "Preferences…" (⌘,) and "Quit Picky" (⌘Q)
* When you need icons, use https://lucide.dev/icons/
* The menu icon changes color to the last one picked. It's a 15px circle in an 18px image. It still has an outline, to keep it visible when the color is similar to the background: the label color at 50% opacity, opaque when Reduce Transparency or Increase Contrast is on.
  * Before anything is picked, it's a solid circle in the menu bar's label color, no outline, like other menu bar icons
* App icon is a placeholder for now. I'll design one.

## Decisions

* Swift + AppKit, SwiftUI for settings. Not Rust: almost everything is macOS-only API anyway, and the shareable part (color conversion and formatting) is small enough to port later
* macOS 14+
* `make build` (Debug, or `make build CONFIG=Release`) / `make run` / `make test` / `make quit` / `make clean`
  * `make run` quits a running Picky, waits for it to exit, then opens the new build
* `make install` builds Release, quits Picky, replaces /Applications/Picky.app and launches it (`scripts/install.sh`)
* No committed Info.plist, it's generated from build settings in `project.yml`; signing identity/team live in `Config/Signing.xcconfig` + git-ignored `Config/Local.xcconfig`
* swift-format, config in `.swift-format`
* Open source, released on GitHub and Homebrew, no App Store
  * Signed with Developer ID and notarized, which the official Homebrew cask requires
