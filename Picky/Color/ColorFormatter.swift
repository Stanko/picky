import CoreGraphics
import Foundation

enum ColorFormatter {
    /// In the format and profile chosen in settings: what gets copied.
    static func string(for color: PickedColor) -> String {
        string(for: color, format: Prefs.colorFormat, profile: Prefs.colorProfile)
    }

    static func string(for color: PickedColor, format: ColorFormat, profile: ColorProfile) -> String {
        switch format {
        case .hex:
            let (r, g, b) = bytes(color, profile)
            return String(format: "#%02x%02x%02x", r, g, b)
        case .rgb:
            let (r, g, b) = bytes(color, profile)
            return "rgb(\(r) \(g) \(b))"
        case .plainRGB:
            let (r, g, b) = bytes(color, profile)
            return "\(r), \(g), \(b)"
        case .displayP3:
            // Absolute: always real Display P3 values, whatever the profile.
            let (r, g, b) = color.components(in: ColorSpaces.displayP3)
            return "color(display-p3 \(decimal(r)) \(decimal(g)) \(decimal(b)))"
        case .oklch:
            // Absolute: computed from the real color, whatever the profile.
            let (l, c, h) = oklch(color)
            return String(format: "oklch(%.1f%% %.3f %.1f)", l * 100, c, h)
        }
    }

    private static func bytes(_ color: PickedColor, _ profile: ColorProfile) -> (Int, Int, Int) {
        let (r, g, b) = color.components(in: profile.colorSpace(native: color.colorSpace))
        return (byte(r), byte(g), byte(b))
    }

    private static func byte(_ value: Double) -> Int {
        Int((value.clamped(to: 0...1) * 255).rounded())
    }

    /// Up to 3 decimals, trailing zeros trimmed.
    private static func decimal(_ value: Double) -> String {
        var s = String(format: "%.3f", value.clamped(to: 0...1))
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }

    /// OKLCH from linear sRGB (extended, so wide-gamut colors are not clipped).
    private static func oklch(_ color: PickedColor) -> (l: Double, c: Double, h: Double) {
        let (r, g, b) = color.components(in: ColorSpaces.extendedLinearSRGB)

        let l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
        let m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
        let s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b

        let l_ = cbrt(l)
        let m_ = cbrt(m)
        let s_ = cbrt(s)

        let L = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_
        let A = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_
        let B = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_

        let chroma = (A * A + B * B).squareRoot()
        var hue = atan2(B, A) * 180 / .pi
        if hue < 0 { hue += 360 }
        if chroma < 0.0002 { hue = 0 }
        return (L.clamped(to: 0...1), chroma, hue)
    }
}
