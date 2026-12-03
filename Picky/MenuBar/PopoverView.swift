import AppKit
import SwiftUI

struct PopoverView: View {
    @ObservedObject var history: ColorHistory
    @AppStorage(Prefs.Key.colorFormat) private var format: ColorFormat = .hex
    @AppStorage(Prefs.Key.colorProfile) private var profile: ColorProfile = .displayNative

    /// A history swatch was clicked; its text is already on the clipboard.
    let onSelect: (PickedColor) -> Void
    let openSettings: () -> Void
    let quit: () -> Void

    private static let swatchSize: CGFloat = 32
    private static let gap: CGFloat = 6
    private static let columns = 5
    private let gridItems = Array(repeating: GridItem(.fixed(swatchSize), spacing: gap), count: columns)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Color format")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Picker("Color format", selection: $format) {
                    ForEach(ColorFormat.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
                .focusEffectDisabled()
            }

            LazyVGrid(columns: gridItems, spacing: Self.gap) {
                ForEach(0..<ColorHistory.limit, id: \.self) { index in
                    if index < history.colors.count {
                        swatch(history.colors[index])
                    } else {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(.quaternary, lineWidth: 1)
                            .frame(width: Self.swatchSize, height: Self.swatchSize)
                    }
                }
            }

            Divider()

            VStack(spacing: 0) {
                MenuRow(title: "Preferences…", shortcut: "⌘,", action: openSettings)
                    .keyboardShortcut(",", modifiers: .command)
                MenuRow(title: "Quit Picky", shortcut: "⌘Q", action: quit)
                    .keyboardShortcut("q", modifiers: .command)
            }
            .padding(.horizontal, -6)
        }
        .padding(12)
        .fixedSize()
    }

    private func swatch(_ color: PickedColor) -> some View {
        let text = ColorFormatter.string(for: color, format: format, profile: profile)
        return Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            onSelect(color)
        } label: {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(cgColor: color.cgColor))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.separator, lineWidth: 1))
                .frame(width: Self.swatchSize, height: Self.swatchSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(text)
    }
}

/// A row that looks and highlights like a native menu item.
private struct MenuRow: View {
    let title: String
    let shortcut: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                Text(shortcut)
                    .foregroundStyle(isHovered ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(.secondary))
            }
            .foregroundStyle(isHovered ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isHovered ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
