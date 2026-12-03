import AppKit

@main
enum PickyMain {
    @MainActor private static let delegate = AppDelegate()

    @MainActor
    static func main() {
        let app = NSApplication.shared
        // Tests run inside the app. Skip the setup (menu bar icon, shortcut,
        // permission checks), so a test run doesn't act like a real Picky.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            app.delegate = delegate
        }
        app.run()
    }
}
