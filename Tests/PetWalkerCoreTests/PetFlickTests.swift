import PetWalkerCore
import XCTest

final class PetFlickTests: XCTestCase {
    func testFastReleaseThrowsButHoldingStillDoesNot() throws {
        var drag = DragVelocity()
        drag.record(Point(x: 0, y: 0), at: 1)
        drag.record(Point(x: 30, y: 10), at: 1.03)
        drag.record(Point(x: 90, y: 30), at: 1.08)
        let velocity = try XCTUnwrap(drag.releaseVelocity(at: 1.09))
        XCTAssertEqual(velocity.y / velocity.x, 1.0 / 3, accuracy: 0.001)
        drag.record(Point(x: 90, y: 30), at: 1.17)
        XCTAssertNil(drag.releaseVelocity(at: 1.18))
    }

    func testSlowReleaseLeavesThePetWhereItWasDropped() {
        var drag = DragVelocity()
        drag.record(Point(x: 0, y: 0), at: 1)
        drag.record(Point(x: 10, y: 3), at: 1.075)
        drag.record(Point(x: 19, y: 6), at: 1.15)
        XCTAssertNil(drag.releaseVelocity(at: 1.155))
    }

    func testFlickHitsTheWallThenFallsAtTheSameX() throws {
        // A secondary display above and to the left of the primary display.
        let screen = ScreenRect(x: -1_000, y: 800, width: 1_000, height: 900)
        var flick = try XCTUnwrap(PetFlick(from: Point(x: -700, y: 1_350), velocity: Point(x: 1_200, y: 0),
                                         screen: screen, halfWidth: 42, halfHeight: 56))
        flick.advance(by: 0.25)
        XCTAssertEqual(flick.phase, .flight)
        XCTAssertEqual(flick.position, Point(x: -400, y: 1_350))
        flick.advance(by: 0.4)
        XCTAssertEqual(flick.phase, .fall)
        XCTAssertEqual(flick.position.x, -42, accuracy: 0.001)
        XCTAssertLessThan(flick.position.y, 1_350)
        flick.advance(by: 1)
        XCTAssertEqual(flick.phase, .recovery)
        XCTAssertEqual(flick.position, Point(x: -42, y: 856))
    }

    func testDownwardFlickBouncesFromTheFloorAndLands() throws {
        let screen = ScreenRect(x: 0, y: 0, width: 1_000, height: 800)
        var flick = try XCTUnwrap(PetFlick(from: Point(x: 400, y: 150), velocity: Point(x: 0, y: -1_000),
                                         screen: screen, halfWidth: 42, halfHeight: 56))
        flick.advance(by: 0.15)
        XCTAssertEqual(flick.phase, .fall)
        XCTAssertGreaterThan(flick.position.y, 56)
        flick.advance(by: flick.fallDuration)
        XCTAssertEqual(flick.phase, .recovery)
        XCTAssertEqual(flick.position, Point(x: 400, y: 56))
    }
}
