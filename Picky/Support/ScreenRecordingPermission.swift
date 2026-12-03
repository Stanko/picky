import AppKit
import Combine
import CoreGraphics

/// Screen Recording access, as far as this run of the app can tell.
///
/// macOS decides access once per process. Turning it on in System Settings
/// only takes effect after Picky restarts, and turning it off while running
/// isn't reflected by `CGPreflightScreenCaptureAccess()` either. macOS offers
/// "Quit & Reopen" when access is turned on, but not always, so the settings
/// window offers a restart too.
@MainActor
final class ScreenRecordingPermission: ObservableObject {
    static let shared = ScreenRecordingPermission()

    @Published private(set) var isGranted = CGPreflightScreenCaptureAccess()
    /// Access was requested during this run. If it's turned on now, it only
    /// works after a restart.
    @Published private(set) var wasRequested = false

    /// A capture was refused during this run, so access was turned off while
    /// running. The preflight check keeps saying yes until a restart.
    private var wasRevoked = false

    private init() {
        // Re-check whenever the app comes back to front, e.g. after the user
        // toggles access in System Settings.
        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
            .store(in: &subscriptions)
    }

    private var subscriptions: Set<AnyCancellable> = []

    func refresh() {
        isGranted = CGPreflightScreenCaptureAccess() && !wasRevoked
    }

    func markRevoked() {
        wasRevoked = true
        refresh()
    }

    /// The first time ever, only the system prompt (it returns false while the
    /// prompt is still showing). After that macOS no longer prompts and access
    /// can only be given in System Settings, so open that pane.
    func request() {
        wasRequested = true
        let askedKey = "askedForScreenRecording"
        guard UserDefaults.standard.bool(forKey: askedKey) else {
            UserDefaults.standard.set(true, forKey: askedKey)
            CGRequestScreenCaptureAccess()
            return
        }
        if CGRequestScreenCaptureAccess() { return }
        openSystemSettings()
    }

    func openSystemSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
        NSWorkspace.shared.open(url)
    }

    /// Quits and opens Picky again, once this process has fully exited.
    func restartApp() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = [
            "-c", "while /bin/kill -0 \"$1\" 2>/dev/null; do /bin/sleep 0.1; done; /usr/bin/open \"$2\"",
            "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath,
        ]
        do {
            try task.run()
        } catch {
            NSLog("Picky: can't restart: \(error)")
            return
        }
        NSApp.terminate(nil)
    }
}
