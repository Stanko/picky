import AppKit
import Combine
import SwiftUI

@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private let onPick: () -> Void
    private var fill: NSColor?
    private var cancellables: Set<AnyCancellable> = []
    private var appearanceObservation: NSKeyValueObservation?
    private var outsideClickMonitor: Any?

    init(history: ColorHistory, onPick: @escaping () -> Void, onOpenSettings: @escaping () -> Void) {
        self.onPick = onPick
        super.init()

        if let button = statusItem.button {
            button.setAccessibilityLabel("Picky")
            button.target = self
            button.action = #selector(buttonClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])

            // The menu bar's appearance follows the wallpaper, not the app theme.
            appearanceObservation = button.observe(\.effectiveAppearance) { [weak self] _, _ in
                DispatchQueue.main.async { self?.redrawIcon() }
            }
        }

        // Icon shows the most recent pick.
        history.$colors
            .map { $0.first?.nsColor }
            .sink { [weak self] color in
                self?.fill = color
                self?.redrawIcon()
            }
            .store(in: &cancellables)

        NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
            .sink { [weak self] _ in self?.redrawIcon() }
            .store(in: &cancellables)

        popover.behavior = .transient
        popover.delegate = self
        popover.contentViewController = NSHostingController(
            rootView: PopoverView(
                history: history,
                onSelect: { [weak self] color in
                    // Most recently used goes to the front, which also recolors the icon.
                    history.add(color)
                    self?.popover.performClose(nil)
                },
                openSettings: { [weak self] in
                    self?.popover.performClose(nil)
                    onOpenSettings()
                },
                quit: { NSApp.terminate(nil) }
            ))
    }

    #if DEBUG
        /// For screenshots during development: `open Picky.app --args --show-popover`.
        func showPopoverForDebugging() {
            guard let button = statusItem.button else { return }
            togglePopover(from: button)
        }
    #endif

    private func redrawIcon() {
        statusItem.button?.image = MenuBarIcon.image(fill: fill)
    }

    @objc private func buttonClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        let isSecondary = event.type == .rightMouseUp || event.modifierFlags.contains(.control)
        if isSecondary {
            togglePopover(from: sender)
        } else {
            popover.performClose(nil)
            onPick()
        }
    }

    private func togglePopover(from button: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            NSApp.activate()
            // Size it up front. Otherwise it resizes after opening, which
            // could undo the position fix below.
            if let view = popover.contentViewController?.view {
                popover.contentSize = view.fittingSize
            }
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            closeGapBelowIcon(button)
            logGeometry(button, "after fix")
            // Again later, in case macOS moves the popover after it opens.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.logGeometry(button, "0.5s later")
            }
            // No initial focus ring on the format dropdown.
            popover.contentViewController?.view.window?.makeFirstResponder(nil)

            // On macOS 27 `.transient` alone doesn't close the popover when
            // clicking other apps or the menu bar, so watch for those clicks.
            // Clicks on Picky's own icon don't reach this monitor.
            outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
                matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
            ) { [weak self] _ in
                self?.popover.performClose(nil)
            }
        }
    }

    /// macOS 27 shows the popover ~20pt below the icon. Move it up so its top
    /// touches the icon's bottom edge, as on earlier versions (gap is 0 there).
    private func closeGapBelowIcon(_ button: NSStatusBarButton) {
        guard let buttonWindow = button.window,
            let popoverWindow = popover.contentViewController?.view.window
        else { return }
        let iconBottom = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil)).minY
        let gap = iconBottom - popoverWindow.frame.maxY
        logGeometry(button, "before fix, gap \(gap)")
        guard gap > 2 else { return }
        popoverWindow.setFrameOrigin(NSPoint(x: popoverWindow.frame.minX, y: popoverWindow.frame.minY + gap))
    }

    // TEMP: popover position on macOS 27, written to ~/Library/Logs/Picky/popover.log.
    // Remove once the position is confirmed.
    private func logGeometry(_ button: NSStatusBarButton, _ label: String) {
        guard let window = button.window, let screen = window.screen else { return }
        func str(_ rect: NSRect?) -> String { rect.map(NSStringFromRect) ?? "nil" }
        let line = """
            \(Date()) \(label)
              os \(ProcessInfo.processInfo.operatingSystemVersionString)
              screen \(str(screen.frame)) visible \(str(screen.visibleFrame)) safeTop \(screen.safeAreaInsets.top)
              buttonWindow \(str(window.frame)) button \(str(window.convertToScreen(button.convert(button.bounds, to: nil))))
              popoverWindow \(str(popover.contentViewController?.view.window?.frame))

            """
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Picky")
        let file = dir.appendingPathComponent("popover.log")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: file)
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
        MemoryRelief.soon()
    }
}
