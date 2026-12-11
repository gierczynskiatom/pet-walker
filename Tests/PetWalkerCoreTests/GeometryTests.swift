import XCTest
import PetWalkerCore

final class GeometryTests: XCTestCase {
    private let desk = ScreenRect(x: 0, y: 0, width: 2000, height: 1200)

    func testComfortPointStaysOnThePetsSideOfTheCursor() {
        let cursor = Point(x: 1000, y: 600)
        let pet = Point(x: 200, y: 600)
        let target = comfortTarget(cursor: cursor, pet: pet, distance: 180, screen: desk, radius: 58)

        XCTAssertEqual(target.distance(to: cursor), 180, accuracy: 0.01)
        XCTAssertLessThan(target.x, cursor.x)
        XCTAssertTrue(desk.contains(target))
    }

    func testComfortPointBacksOffWhenThePetIsOnTheCursor() {
        let cursor = Point(x: 800, y: 500)
        let target = comfortTarget(
            cursor: cursor,
            pet: cursor,
            distance: 180,
            screen: desk,
            radius: 40
        )

        XCTAssertEqual(target.distance(to: cursor), 180, accuracy: 0.01)
        XCTAssertGreaterThan(target.distance(to: cursor), 40)
    }

    func testComfortPointStaysVisibleWhenTheCursorIsAtTheEdge() {
        let cursor = Point(x: 20, y: 300)
        let pet = Point(x: -400, y: 300)
        let target = comfortTarget(cursor: cursor, pet: pet, distance: 180, screen: desk, radius: 50)

        XCTAssertGreaterThanOrEqual(target.x, 50)
        XCTAssertTrue(desk.contains(target))
    }

    func testAdjacentScreensAreWalked() {
        let screens = [
            ScreenRect(x: 0, y: 0, width: 800, height: 600),
            ScreenRect(x: 800, y: 0, width: 800, height: 600),
        ]
        var position = Point(x: 700, y: 300)
        let target = Point(x: 1100, y: 320)
        var largestJump = 0.0

        for _ in 0..<40 {
            let next = planStep(from: position, to: target, screens: screens, radius: 40, maxDistance: 25)
            largestJump = max(largestJump, position.distance(to: next))
            position = next
        }

        XCTAssertLessThan(largestJump, 26)
        XCTAssertEqual(position.distance(to: target), 0, accuracy: 1)
        XCTAssertEqual(screenContaining(position, in: screens)?.x, 800)
    }

    func testAGapBetweenScreensIsHopped() {
        let screens = [
            ScreenRect(x: 0, y: 0, width: 400, height: 300),
            ScreenRect(x: 700, y: 50, width: 400, height: 300),
        ]
        var position = Point(x: 200, y: 150)
        let target = Point(x: 860, y: 180)
        var sawHop = false

        for _ in 0..<40 {
            let next = planStep(from: position, to: target, screens: screens, radius: 30, maxDistance: 40)
            if position.distance(to: next) > 41 {
                sawHop = true
            }
            position = next
        }

        XCTAssertTrue(sawHop)
        XCTAssertEqual(position.distance(to: target), 0, accuracy: 1)
        XCTAssertEqual(screenContaining(position, in: screens)?.x, 700)
    }

    func testVerticalScreensAreCrossed() {
        let screens = [
            ScreenRect(x: 0, y: 0, width: 1000, height: 700),
            ScreenRect(x: 0, y: 700, width: 1000, height: 700),
        ]
        var position = Point(x: 400, y: 100)
        let target = Point(x: 420, y: 1100)

        for _ in 0..<80 {
            position = planStep(from: position, to: target, screens: screens, radius: 36, maxDistance: 30)
        }

        XCTAssertEqual(position.distance(to: target), 0, accuracy: 1)
        XCTAssertEqual(screenContaining(position, in: screens)?.y, 700)
    }

    func testOuterEdgeKeepsTheBodyOnScreen() {
        let screen = ScreenRect(x: 0, y: 0, width: 1000, height: 800)
        let parked = constrain(Point(x: -20, y: 40), screens: [screen], radius: 50)
        XCTAssertEqual(parked.x, 50, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(parked.y, 50)
    }
}
