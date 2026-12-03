import AppKit
import KeyboardShortcuts

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settingsWindow = SettingsWindowController()
    private let picker = PickerController()
    private let history = ColorHistory()
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Prefs.registerDefaults()
        installMainMenu()

        picker.onPick = { [weak self] color in
            self?.history.add(color)
        }
        picker.onPermissionMissing = { [weak self] in
            // General holds the permission notice and its buttons.
            self?.settingsWindow.show(tab: .general)
            // Asked already in this run: the settings window offers a restart
            // and a way back to System Settings, so don't open it again.
            let permission = ScreenRecordingPermission.shared
            if !permission.wasRequested {
                permission.request()
            }
        }

        statusItem = StatusItemController(
            history: history,
            onPick: { [weak self] in self?.openPicker() },
            onOpenSettings: { [weak self] in self?.settingsWindow.show() }
        )

        KeyboardShortcuts.onKeyUp(for: .openPicker) { [weak self] in
            self?.openPicker()
        }

        if Prefs.showSettingsAtStart {
            // Wait for launch to finish, so the window can come to the front.
            DispatchQueue.main.async { [weak self] in
                self?.settingsWindow.show()
            }
        }

        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--show-popover") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                    self?.statusItem?.showPopoverForDebugging()
                }
            }
        #endif
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsWindow.show()
        return false
    }

    /// Never shown (Picky has no menu bar), but macOS takes ⌘W and ⌘Q
    /// from the main menu, so without one they do nothing.
    private func installMainMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        menu.addItem(withTitle: "Quit Picky", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let item = NSMenuItem()
        item.submenu = menu
        NSApp.mainMenu = NSMenu()
        NSApp.mainMenu?.addItem(item)
    }

    private func openPicker() {
        if picker.isActive {
            picker.close()
        } else {
            picker.open()
        }
    }
}
