import CoreGraphics
import XCTest
@testable import PipGoCore

/// The complication sprites are vector data (images drew as a grey square or not at all on the owner's watch face).
final class ComplicationSpriteTests: XCTestCase {
    func testEverySpriteDecodesToRectanglesOnTheGrid() {
        XCTAssertEqual(ComplicationSprite.allCases.map(\.rawValue), ["terminal", "stat", "inv", "data", "map", "radio"])
        let grid = CGFloat(ComplicationSprite.grid)
        for sprite in ComplicationSprite.allCases {
            let cells = sprite.cells
            XCTAssertGreaterThan(cells.count, 100, "\(sprite) has its line art")
            for cell in cells {
                XCTAssertTrue(cell.width >= 1 && cell.height >= 1, "\(sprite): \(cell)")
                XCTAssertTrue(cell.minX >= 0 && cell.minY >= 0 && cell.maxX <= grid && cell.maxY <= grid, "\(sprite): \(cell)")
            }
            let area = cells.reduce(CGFloat(0)) { $0 + $1.width * $1.height }
            XCTAssertGreaterThan(area, grid * grid * 0.15, "\(sprite) is drawn, not a few stray cells")
            XCTAssertLessThan(area, grid * grid * 0.6, "\(sprite) is line art, not a filled square")
            let bounds = cells.dropFirst().reduce(cells[0]) { $0.union($1) }
            XCTAssertGreaterThan(max(bounds.width, bounds.height), grid * 0.8, "\(sprite) fills its square")
            XCTAssertGreaterThanOrEqual(min(bounds.minX, bounds.minY), grid * 0.02, "\(sprite) keeps a margin")
        }
    }

    func testRectsScaleIntoTheLargestCentredSquare() {
        let slot = CGRect(x: 10, y: 20, width: 100, height: 60)        // a wide slot: the square is 60 x 60, centred
        let square = CGRect(x: 30, y: 20, width: 60, height: 60)
        for sprite in ComplicationSprite.allCases {
            let rects = sprite.rects(in: slot)
            XCTAssertEqual(rects.count, sprite.cells.count)
            for r in rects { XCTAssertTrue(square.insetBy(dx: -0.001, dy: -0.001).contains(r), "\(sprite): \(r)") }
        }
    }
}
