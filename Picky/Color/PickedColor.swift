import AppKit

/// A picked screen pixel: raw values in the color space of the display it came from.
struct PickedColor: Equatable {
    let red: Double
    let green: Double
    let blue: Double
    let colorSpace: CGColorSpace

    var cgColor: CGColor {
        CGColor(colorSpace: colorSpace, components: [red, green, blue, 1])!
    }

    var nsColor: NSColor {
        NSColor(cgColor: cgColor) ?? .gray
    }

    /// RGB components (unclamped) in `target`.
    func components(in target: CGColorSpace) -> (Double, Double, Double) {
        if target == colorSpace { return (red, green, blue) }
        guard let converted = cgColor.converted(to: target, intent: .relativeColorimetric, options: nil),
            let c = converted.components, c.count >= 3
        else { return (red, green, blue) }
        return (Double(c[0]), Double(c[1]), Double(c[2]))
    }
}

extension ColorProfile {
    /// The color space whose numbers the formats show. Display Native is the
    /// source display's own space, i.e. no conversion.
    func colorSpace(native: CGColorSpace) -> CGColorSpace {
        switch self {
        case .displayNative: native
        case .displayP3: CGColorSpace(name: CGColorSpace.displayP3)!
        case .sRGB: CGColorSpace(name: CGColorSpace.sRGB)!
        case .genericRGB: NSColorSpace.genericRGB.cgColorSpace!
        case .adobeRGB: CGColorSpace(name: CGColorSpace.adobeRGB1998)!
        }
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    /// The color space of this display's framebuffer (and of its capture buffers).
    var nativeColorSpace: CGColorSpace {
        colorSpace?.cgColorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
    }
}
