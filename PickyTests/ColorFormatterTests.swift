import CoreGraphics
import XCTest

@testable import Picky

final class ColorFormatterTests: XCTestCase {
    private let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
    private let p3 = CGColorSpace(name: CGColorSpace.displayP3)!

    private func color(_ r: Double, _ g: Double, _ b: Double, _ space: CGColorSpace? = nil) -> PickedColor {
        PickedColor(red: r, green: g, blue: b, colorSpace: space ?? srgb)
    }

    private func format(_ c: PickedColor, _ f: ColorFormat, _ p: ColorProfile = .displayNative) -> String {
        ColorFormatter.string(for: c, format: f, profile: p)
    }

    func testHexRgbPlainInNativeSpace() {
        let c = color(58 / 255, 123 / 255, 213 / 255)
        XCTAssertEqual(format(c, .hex), "#3a7bd5")
        XCTAssertEqual(format(c, .rgb), "rgb(58 123 213)")
        XCTAssertEqual(format(c, .plainRGB), "58, 123, 213")
    }

    func testDisplayNativeDoesNotConvert() {
        let c = color(1, 0, 0, p3)
        XCTAssertEqual(format(c, .hex, .displayNative), "#ff0000")
    }

    func testProfileConversionClampsOutOfGamut() {
        // P3 red is outside sRGB: clamps to full red with no green/blue.
        let c = color(1, 0, 0, p3)
        XCTAssertEqual(format(c, .hex, .sRGB), "#ff0000")
        // sRGB red inside P3 is less saturated.
        let s = color(1, 0, 0)
        XCTAssertEqual(format(s, .hex, .displayP3), "#ea3323")
    }

    func testOklchKnownValues() {
        XCTAssertEqual(format(color(1, 1, 1), .oklch), "oklch(100.0% 0.000 0.0)")
        XCTAssertEqual(format(color(0, 0, 0), .oklch), "oklch(0.0% 0.000 0.0)")
        XCTAssertEqual(format(color(1, 0, 0), .oklch), "oklch(62.8% 0.258 29.2)")
        // Absolute: same color in another profile gives the same OKLCH.
        XCTAssertEqual(format(color(1, 0, 0), .oklch, .adobeRGB), "oklch(62.8% 0.258 29.2)")
    }

    func testDisplayP3Format() {
        XCTAssertEqual(format(color(1, 1, 1), .displayP3), "color(display-p3 1 1 1)")
        XCTAssertEqual(format(color(1, 0, 0, p3), .displayP3), "color(display-p3 1 0 0)")
        XCTAssertEqual(format(color(1, 0, 0), .displayP3), "color(display-p3 0.917 0.2 0.139)")
    }
}
