import AppKit
import Combine
import SwiftUI

@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let history: ColorHistory
    private let onPick: () -> Void
    private let onOpenSettings: () -> Void
    private var fill: NSColor?
    private var cancellables: Set<AnyCancellable> = []
    private var popover: NSPopover?
    private var outsideClickMonitor: Any?

    init(history: ColorHistory, onPick: @escaping () -> Void, onOpenSettings: @escaping () -> Void) {
        self.history = history
        self.onPick = onPick
        self.onOpenSettings = onOpenSettings
        super.init()

        if let button = statusItem.button {
            button.setAccessibilityLabel("Picky")
            button.target = self
            button.action = #selector(buttonClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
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
            popover?.performClose(nil)
            onPick()
        }
    }

    private func togglePopover(from button: NSStatusBarButton) {
        if let popover {
            popover.performClose(nil)
            return
        }

        NSApp.activate()
        // Use a fresh popover so opening starts with the current button position.
        let popover = NSPopover()
        popover.behavior = .transient
        popover.delegate = self
        if #available(macOS 27, *) {
            // On macOS 27 the close animation can slide the popover offscreen.
            popover.animates = false
        }

        let hosting = NSHostingController(
            rootView: PopoverView(
                history: history,
                onSelect: { [history, weak popover] color in
                    // Most recently used goes to the front, which also recolors the icon.
                    history.add(color)
                    popover?.performClose(nil)
                },
                openSettings: { [onOpenSettings, weak popover] in
                    popover?.performClose(nil)
                    onOpenSettings()
                },
                quit: { NSApp.terminate(nil) }
            ))
        popover.contentViewController = hosting
        // Size it before showing it so it sits directly below the icon on macOS 27.
        popover.contentSize = hosting.view.fittingSize
        self.popover = popover
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        guard popover.isShown else {
            self.popover = nil
            return
        }

        // On macOS 27 `.transient` alone doesn't close the popover when
        // clicking other apps or the menu bar. Clicks on Picky's own icon
        // don't reach this monitor.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak popover] _ in
            popover?.performClose(nil)
        }

        let window = hosting.view.window
        // A menu bar click can leave the popover inactive even after requesting app activation.
        window?.makeKey()
        // No initial focus ring on the format dropdown.
        window?.makeFirstResponder(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
        let closedPopover = popover
        popover = nil
        // Let any SwiftUI action that closed the popover finish before detaching its content.
        DispatchQueue.main.async {
            closedPopover?.contentViewController = nil
        }
        MemoryRelief.soon()
    }
}
