import SwiftUI

struct GeneralSettingsView: View {
    @AppStorage(Prefs.Key.showSettingsAtStart) private var showSettingsAtStart = false
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @StateObject private var screenRecording = ScreenRecordingPermission()

    var body: some View {
        Form {
            Section {
                // A binding rather than onChange: re-reading the real status
                // must not trigger another register/unregister.
                Toggle(
                    "Start at login",
                    isOn: Binding(
                        get: { launchAtLogin },
                        set: { enabled in
                            LaunchAtLogin.set(enabled)
                            launchAtLogin = LaunchAtLogin.isEnabled
                        }
                    ))
                Toggle("Show settings at start", isOn: $showSettingsAtStart)
                LabeledContent("Picker shortcut") {
                    ShortcutRecorder(name: .openPicker)
                }
            }

            if !screenRecording.isGranted {
                Section("Permissions") {
                    LabeledContent {
                        Button("Grant Access…") { screenRecording.request() }
                    } label: {
                        Text("Screen Recording")
                        Text("Needed to read colors from the screen.")
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: SettingsRootView.width)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            launchAtLogin = LaunchAtLogin.isEnabled
            screenRecording.refresh()
        }
    }
}
