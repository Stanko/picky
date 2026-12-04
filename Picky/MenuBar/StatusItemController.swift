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
            popover.show(relativeTo: anchorRect(for: button), of: button, preferredEdge: .minY)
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

    /// The button's bounds, cut off at the menu bar's bottom edge. On macOS 27
    /// the popover shows up ~20pt too low, possibly because the button reaches
    /// below the menu bar. Elsewhere this is just the button's bounds.
    private func anchorRect(for button: NSStatusBarButton) -> NSRect {
        guard let window = button.window, let screen = window.screen else { return button.bounds }
        var rect = window.convertToScreen(button.convert(button.bounds, to: nil))
        let menuBarBottom = screen.visibleFrame.maxY
        // Skip when the menu bar auto-hides (no height) or the button is fully inside it.
        guard menuBarBottom < screen.frame.maxY, rect.minY < menuBarBottom, menuBarBottom < rect.maxY
        else { return button.bounds }
        rect.size.height = rect.maxY - menuBarBottom
        rect.origin.y = menuBarBottom
        return button.convert(window.convertFromScreen(rect), from: nil)
    }

    func popoverDidClose(_ notification: Notification) {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
        MemoryRelief.soon()
    }
}
