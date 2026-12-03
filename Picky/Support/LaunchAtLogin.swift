import Foundation
import ServiceManagement

/// The system login item registration is the source of truth, not UserDefaults.
enum LaunchAtLogin {
    /// Registered, including when macOS still waits for the user's approval.
    static var isEnabled: Bool {
        let status = SMAppService.mainApp.status
        return status == .enabled || status == .requiresApproval
    }

    static func set(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Picky: launch at login \(enabled ? "register" : "unregister") failed: \(error)")
        }
        // The user turned Picky off in Login Items before: only they can allow it again.
        if enabled, SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}
