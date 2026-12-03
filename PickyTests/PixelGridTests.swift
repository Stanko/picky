import CoreGraphics
import XCTest
@testable import Picky

final class PixelGridTests: XCTestCase {
    private let grids = [
        PixelGrid(frame: CGRect(x: 0, y: 0, width: 1512, height: 982), scale: 2),
        PixelGrid(frame: CGRect(x: -1920, y: 300, width: 1920, height: 1080), scale: 1),
        PixelGrid(frame: CGRect(x: 1512, y: -1440, width: 2560, height: 1440), scale: 2),
    ]

    func testEachStepMovesExactlyOnePixel() {
        for grid in grids {
            var point = CGPoint(x: grid.frame.midX + 0.37, y: grid.frame.midY - 0.81)
            for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1), (10, 0), (0, -10)] {
                for _ in 0..<25 {
                    let before = grid.pixel(at: point)
                    point = grid.nudged(point, dx: dx, dy: dy)
                    let after = grid.pixel(at: point)
                    XCTAssertEqual(after.x - before.x, dx, "\(grid.frame) dx \(dx)")
                    // Pixel rows count down from the top, so up (+dy) is a smaller row.
                    XCTAssertEqual(before.y - after.y, dy, "\(grid.frame) dy \(dy)")
                }
            }
        }
    }

    func testFirstStepFromAPixelBoundary() {
        let grid = grids[0]
        // Exactly on a boundary between pixels, both horizontally and vertically.
        let point = CGPoint(x: 100.5, y: 200.5)
        let start = grid.pixel(at: point)
        XCTAssertEqual(grid.pixel(at: grid.nudged(point, dx: 1, dy: 0)).y, start.y)
        XCTAssertEqual(grid.pixel(at: grid.nudged(point, dx: 0, dy: 1)).y, start.y - 1)
        XCTAssertEqual(grid.pixel(at: grid.nudged(point, dx: 0, dy: 1)).x, start.x)
    }

    func testStaysOnScreen() {
        let grid = grids[1]
        let corner = grid.center(x: 0, y: 0)
        XCTAssertEqual(grid.pixel(at: grid.nudged(corner, dx: -10, dy: 10)).x, 0)
        XCTAssertEqual(grid.pixel(at: grid.nudged(corner, dx: -10, dy: 10)).y, 0)
        let last = grid.center(x: grid.columns - 1, y: grid.rows - 1)
        XCTAssertEqual(grid.pixel(at: grid.nudged(last, dx: 10, dy: -10)).x, grid.columns - 1)
        XCTAssertEqual(grid.pixel(at: grid.nudged(last, dx: 10, dy: -10)).y, grid.rows - 1)
    }

    func testCenterRoundTrips() {
        for grid in grids {
            for (x, y) in [(0, 0), (7, 3), (grid.columns - 1, grid.rows - 1)] {
                let pixel = grid.pixel(at: grid.center(x: x, y: y))
                XCTAssertEqual(pixel.x, x)
                XCTAssertEqual(pixel.y, y)
            }
        }
    }
}
