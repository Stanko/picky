import AppKit
import CoreGraphics

@MainActor
final class ScreenRecordingPermission: ObservableObject {
    @Published private(set) var isGranted = CGPreflightScreenCaptureAccess()

    private var observer: NSObjectProtocol?

    init() {
        // Re-check whenever the app comes back to front, e.g. after the user
        // toggles access in System Settings.
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    func refresh() {
        isGranted = CGPreflightScreenCaptureAccess()
    }

    func request() {
        Self.requestAccess()
    }

    /// The first time, only the system prompt (it returns false while the prompt
    /// is still showing). After that macOS no longer prompts and access can only
    /// be given in System Settings, so open that pane.
    static func requestAccess() {
        let askedKey = "askedForScreenRecording"
        guard UserDefaults.standard.bool(forKey: askedKey) else {
            UserDefaults.standard.set(true, forKey: askedKey)
            CGRequestScreenCaptureAccess()
            return
        }
        if CGRequestScreenCaptureAccess() { return }
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
        NSWorkspace.shared.open(url)
    }
}
