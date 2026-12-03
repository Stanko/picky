import CoreGraphics
import XCTest

@testable import Picky

@MainActor
final class ColorHistoryTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "PickyTests.history"

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    private func color(_ v: Double, _ space: CFString = CGColorSpace.sRGB) -> PickedColor {
        PickedColor(red: v, green: v / 2, blue: 0, colorSpace: CGColorSpace(name: space)!)
    }

    func testNewestFirstAndLimit() {
        let history = ColorHistory(defaults: defaults)
        for i in 0..<25 { history.add(color(Double(i) / 25)) }
        XCTAssertEqual(history.colors.count, ColorHistory.limit)
        XCTAssertEqual(history.colors.first, color(24 / 25))
    }

    func testDuplicateMovesToFront() {
        let history = ColorHistory(defaults: defaults)
        history.add(color(0.1))
        history.add(color(0.2))
        history.add(color(0.1))
        XCTAssertEqual(history.colors, [color(0.1), color(0.2)])
    }

    func testPersistsColorAndColorSpace() {
        let history = ColorHistory(defaults: defaults)
        history.add(color(0.3, CGColorSpace.displayP3))
        history.add(color(0.4))

        let reloaded = ColorHistory(defaults: defaults)
        XCTAssertEqual(reloaded.colors.count, 2)
        XCTAssertEqual(reloaded.colors[0].red, 0.4)
        XCTAssertEqual(
            ColorFormatter.string(for: reloaded.colors[1], format: .hex, profile: .sRGB),
            ColorFormatter.string(for: color(0.3, CGColorSpace.displayP3), format: .hex, profile: .sRGB)
        )
    }
}
