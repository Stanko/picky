import AppKit

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

/// Color spaces used for conversion and formatting, created once.
enum ColorSpaces {
    static let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
    static let displayP3 = CGColorSpace(name: CGColorSpace.displayP3)!
    static let extendedLinearSRGB = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!
    static let adobeRGB = CGColorSpace(name: CGColorSpace.adobeRGB1998)!
    static let genericRGB = NSColorSpace.genericRGB.cgColorSpace!
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    /// The color space of this display's framebuffer (and of its capture buffers).
    var nativeColorSpace: CGColorSpace {
        colorSpace?.cgColorSpace ?? ColorSpaces.sRGB
    }
}

extension NSPasteboard {
    func copy(_ string: String) {
        clearContents()
        setString(string, forType: .string)
    }
}
