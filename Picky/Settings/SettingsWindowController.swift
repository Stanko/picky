import AppKit
import SwiftUI

/// Creates the settings window on demand and releases it (with its SwiftUI
/// views, preview bitmap and layers) when it closes.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    /// Shows the window, on `tab` if given, else on the last selected tab.
    func show(tab: SettingsTab? = nil) {
        if let tab {
            // The open view follows this through @AppStorage.
            UserDefaults.standard.set(tab.rawValue, forKey: SettingsTab.storageKey)
        }
        if window == nil {
            let hosting = NSHostingController(rootView: SettingsRootView())
            hosting.sizingOptions = .preferredContentSize

            let window = NSWindow(contentViewController: hosting)
            window.styleMask = [.titled, .closable]
            window.titlebarAppearsTransparent = true
            window.titlebarSeparatorStyle = .none
            // Title bar and tab bar share this lighter color; tab content
            // sits on the regular window background.
            window.backgroundColor = .settingsTabBar
            window.isReleasedWhenClosed = false
            window.title = "Picky"
            window.delegate = self
            window.center()
            self.window = window
        }
        guard let window else { return }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // macOS may refuse to activate us (e.g. at launch or login, when
        // another app has focus) and leave the window behind. Lift it above
        // other apps' windows for a moment, so it ends up on top.
        window.level = .floating
        window.orderFrontRegardless()
        DispatchQueue.main.async { window.level = .normal }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window else { return }
        window.delegate = nil
        self.window = nil
        // Let AppKit finish closing the window before detaching its SwiftUI content.
        DispatchQueue.main.async {
            window.contentViewController = nil
        }
        MemoryRelief.soon()
    }
}

enum SettingsTab: Int, CaseIterable, Identifiable {
    case general, picker, about

    static let storageKey = "settingsTab"

    var id: Self { self }

    var title: String {
        switch self {
        case .general: "General"
        case .picker: "Picker"
        case .about: "About"
        }
    }

    var icon: String {
        switch self {
        case .general: "lucide-settings"
        case .picker: "lucide-pipette"
        case .about: "lucide-info"
        }
    }
}

/// Tab bar, separator, then the selected tab. Reopens on the last tab.
struct SettingsRootView: View {
    static let width: CGFloat = 400

    @AppStorage(SettingsTab.storageKey) private var tab: SettingsTab = .general

    var body: some View {
        // Each part gets a whole-point height, so the tab bar never lands on a
        // half point (a visible 1px jump) when the content or window re-lays out.
        WholePointHeight {
            VStack(spacing: 0) {
                WholePointHeight {
                    HStack(spacing: 4) {
                        ForEach(SettingsTab.allCases) { item in
                            TabButton(tab: item, isSelected: item == tab) { tab = item }
                        }
                    }
                    .padding(.bottom, 8)
                    .frame(maxWidth: .infinity)
                }

                Divider()

                WholePointHeight {
                    Group {
                        switch tab {
                        case .general: GeneralSettingsView()
                        case .picker: PickerSettingsView()
                        case .about: AboutView()
                        }
                    }
                    .background(Color(nsColor: .windowBackgroundColor))
                }
            }
            .frame(width: Self.width)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// Rounds its content's height up to a whole point and pins it to the top.
private struct WholePointHeight: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let size = subviews.first?.sizeThatFits(proposal) else { return .zero }
        return CGSize(width: size.width, height: size.height.rounded(.up))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY.rounded(.down)),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: nil)
        )
    }
}

private struct TabButton: View {
    let tab: SettingsTab
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(tab.icon)
                    .resizable()
                    .frame(width: 20, height: 20)
                Text(tab.title)
                    .font(.system(size: 12))
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .foregroundStyle(isSelected ? .primary : .secondary)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.primary.opacity(isSelected ? 0.08 : isHovered ? 0.04 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

extension NSColor {
    /// A bit lighter than the window background, in light and dark mode.
    fileprivate static let settingsTabBar = NSColor(name: nil) { appearance in
        let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        var color = NSColor.windowBackgroundColor
        appearance.performAsCurrentDrawingAppearance {
            color = NSColor.windowBackgroundColor.usingColorSpace(.sRGB) ?? color
        }
        return color.blended(withFraction: isDark ? 0.06 : 0.5, of: .white) ?? color
    }
}
