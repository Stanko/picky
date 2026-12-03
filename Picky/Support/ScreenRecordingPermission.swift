import AppKit
import Combine
import CoreGraphics

@MainActor
final class ScreenRecordingPermission: ObservableObject {
    @Published private(set) var isGranted = CGPreflightScreenCaptureAccess()

    init() {
        // Re-check whenever the app comes back to front, e.g. after the user
        // toggles access in System Settings.
        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            .map { _ in CGPreflightScreenCaptureAccess() }
            .assign(to: &$isGranted)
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
