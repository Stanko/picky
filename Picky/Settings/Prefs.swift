import AppKit
import KeyboardShortcuts

enum ColorProfile: String, CaseIterable, Identifiable {
    case displayNative, displayP3, sRGB, genericRGB, adobeRGB

    var id: Self { self }

    var title: String {
        switch self {
        case .displayNative: "Display Native"
        case .displayP3: "Display P3"
        case .sRGB: "sRGB IEC61966-2.1"
        case .genericRGB: "Generic RGB"
        case .adobeRGB: "Adobe RGB (1998)"
        }
    }
}

enum ColorFormat: String, CaseIterable, Identifiable {
    case hex, rgb, oklch, displayP3, plainRGB

    var id: Self { self }

    var title: String {
        switch self {
        case .hex: "CSS HEX"
        case .rgb: "CSS RGB"
        case .oklch: "CSS OKLCH"
        case .displayP3: "CSS Display P3"
        case .plainRGB: "Plain RGB"
        }
    }
}

extension KeyboardShortcuts.Name {
    static let openPicker = Self("openPicker", default: .init(.p, modifiers: [.control, .option, .command]))
}

/// UserDefaults keys, ranges and typed accessors. SwiftUI views bind to the
/// same keys with `@AppStorage`.
enum Prefs {
    enum Key {
        static let showSettingsAtStart = "showSettingsAtStart"
        static let pickerSize = "pickerSize"
        static let zoom = "zoom"
        static let colorProfile = "colorProfile"
        static let colorFormat = "colorFormat"
    }

    static let pickerSizeRange: ClosedRange<Double> = 100...300
    static let zoomRange: ClosedRange<Double> = 4...20
    static let defaultPickerSize = 200.0
    static let defaultZoom = 8.0

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            Key.showSettingsAtStart: true,
            Key.pickerSize: defaultPickerSize,
            Key.zoom: defaultZoom,
            Key.colorProfile: ColorProfile.displayNative.rawValue,
            Key.colorFormat: ColorFormat.hex.rawValue,
        ])
    }

    private static var defaults: UserDefaults { .standard }

    static var showSettingsAtStart: Bool { defaults.bool(forKey: Key.showSettingsAtStart) }

    static var pickerSize: Double {
        get { validPickerSize(defaults.double(forKey: Key.pickerSize)) }
        set { defaults.set(validPickerSize(newValue), forKey: Key.pickerSize) }
    }

    static var zoom: Double {
        get { validZoom(defaults.double(forKey: Key.zoom)) }
        set { defaults.set(validZoom(newValue), forKey: Key.zoom) }
    }

    /// In range, and the default for anything unusable (NaN, infinity),
    /// so a corrupt or hand-edited preference can't break drawing.
    static func validPickerSize(_ value: Double) -> Double {
        value.isFinite ? value.clamped(to: pickerSizeRange) : defaultPickerSize
    }

    static func validZoom(_ value: Double) -> Double {
        value.isFinite ? value.clamped(to: zoomRange) : defaultZoom
    }

    static var colorProfile: ColorProfile {
        ColorProfile(rawValue: defaults.string(forKey: Key.colorProfile) ?? "") ?? .displayNative
    }

    static var colorFormat: ColorFormat {
        get { ColorFormat(rawValue: defaults.string(forKey: Key.colorFormat) ?? "") ?? .hex }
        set { defaults.set(newValue.rawValue, forKey: Key.colorFormat) }
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
