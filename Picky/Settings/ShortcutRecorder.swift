import AppKit
import KeyboardShortcuts
import SwiftUI

/// Click to record a shortcut. Shows "Click to set" when empty and
/// "Press shortcut" while recording. Esc cancels, Delete clears.
struct ShortcutRecorder: View {
    let name: KeyboardShortcuts.Name

    @State private var shortcut: KeyboardShortcuts.Shortcut?
    @State private var isRecording = false
    @State private var monitor: Any?

    private var label: String {
        if isRecording { return "Press shortcut" }
        return shortcut?.description ?? "Click to set"
    }

    var body: some View {
        HStack(spacing: 4) {
            // A plain button rather than a tap gesture on the field: inside a
            // Form, a click on the text would otherwise select it.
            Button {
                if !isRecording { startRecording() }
            } label: {
                Text(label)
                    .foregroundStyle(isRecording || shortcut != nil ? .primary : .secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusable(false)
            if shortcut != nil, !isRecording {
                Button {
                    save(nil)
                } label: {
                    Image("lucide-circle-x")
                        .resizable()
                        .frame(width: 14, height: 14)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Clear shortcut")
            }
        }
        .padding(.horizontal, 8)
        .frame(width: 150, height: 24)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(
            RoundedRectangle(cornerRadius: 6).strokeBorder(
                isRecording ? Color.accentColor : Color(nsColor: .separatorColor),
                lineWidth: isRecording ? 2 : 1
            )
        )
        .onAppear { shortcut = KeyboardShortcuts.getShortcut(for: name) }
        .onDisappear { stopRecording() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            stopRecording()
        }
    }

    private func save(_ new: KeyboardShortcuts.Shortcut?) {
        KeyboardShortcuts.setShortcut(new, for: name)
        shortcut = new
    }

    private func startRecording() {
        isRecording = true
        // Don't fire the current shortcut while recording a new one.
        KeyboardShortcuts.isEnabled = false
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { event in
            guard event.type == .keyDown else {
                stopRecording()
                return event
            }
            handle(event)
            return nil
        }
    }

    private func handle(_ event: NSEvent) {
        let modifiers = event.modifierFlags
            .intersection(.deviceIndependentFlagsMask)
            .subtracting([.capsLock, .numericPad, .function])

        if modifiers.isEmpty {
            switch KeyboardShortcuts.Key(rawValue: Int(event.keyCode)) {
            case .escape:
                stopRecording()
            case .delete, .deleteForward:
                save(nil)
                stopRecording()
            default:
                NSSound.beep()
            }
            return
        }

        // Not allowed as a global shortcut: Shift or Option alone (they type
        // characters), and Command alone (⌘C, ⌘V, ⌘Q… would stop working in every app).
        guard !modifiers.isSubset(of: [.shift, .option]),
            modifiers != .command,
            let new = KeyboardShortcuts.Shortcut(event: event)
        else {
            NSSound.beep()
            return
        }
        save(new)
        stopRecording()
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isRecording = false
        KeyboardShortcuts.isEnabled = true
    }
}
