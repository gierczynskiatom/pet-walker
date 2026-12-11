import XCTest
import PetWalkerCore

final class SpriteSheetTests: XCTestCase {
    func testDocumentedSheetIsSixByFive() {
        let grid = frameGrid(width: 1008, height: 1120)
        XCTAssertEqual(grid?.columns, 6)
        XCTAssertEqual(grid?.rows, 5)
        XCTAssertEqual(grid?.frameWidth, 168)
        XCTAssertEqual(grid?.frameHeight, 224)
        XCTAssertEqual(grid?.frameCount, 30)
    }

    func testHorizontalStripOfThirtyFrames() {
        let grid = frameGrid(width: 5040, height: 224)
        XCTAssertEqual(grid?.columns, 30)
        XCTAssertEqual(grid?.rows, 1)
        XCTAssertEqual(grid?.frameCount, 30)
    }

    func testImageThatDoesNotDivideReturnsNil() {
        XCTAssertNil(frameGrid(width: 1000, height: 1000))
        XCTAssertNil(frameGrid(width: 10, height: 10))
    }
}
