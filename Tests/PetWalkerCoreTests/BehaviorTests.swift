import XCTest
import PetWalkerCore

final class BehaviorTests: XCTestCase {
    private let desk = ScreenRect(x: 0, y: 0, width: 2400, height: 1400)
    private let config = WalkerConfig(
        idleThreshold: 10,
        comfortDistance: 180,
        speed: 500,
        arriveDistance: 8,
        petRadius: 40
    )

    func testHiddenWhileChatGPTIsClosedAndTheSpotIsKept() {
        let start = PetState(mode: .approaching, position: Point(x: 80, y: 90), facingRight: true, walkPhase: 2)
        let world = WorldSnapshot(
            chatGPTRunning: false,
            idleSeconds: 100,
            cursor: Point(x: 900, y: 400),
            screens: [desk]
        )

        let next = stepPet(state: start, world: world, config: config, dt: 0.2)

        XCTAssertEqual(next.mode, .hidden)
        XCTAssertEqual(next.position, start.position)
    }

    func testActivityKeepsThePetStill() {
        let start = PetState(mode: .settled, position: Point(x: 120, y: 140), facingRight: false, walkPhase: 0)
        let world = WorldSnapshot(
            chatGPTRunning: true,
            idleSeconds: 9.9,
            cursor: Point(x: 1600, y: 900),
            screens: [desk]
        )

        let next = stepPet(state: start, world: world, config: config, dt: 0.5)

        XCTAssertEqual(next.mode, .resting)
        XCTAssertEqual(next.position, start.position)
        XCTAssertEqual(next.facingRight, false)
    }

    func testIdleWalkStopsShortOfTheCursor() throws {
        let start = PetState(mode: .resting, position: Point(x: 100, y: 500), facingRight: true, walkPhase: 0)
        let cursor = Point(x: 1400, y: 520)
        let world = WorldSnapshot(chatGPTRunning: true, idleSeconds: 10, cursor: cursor, screens: [desk])

        let end = simulate(from: start, world: world, steps: 80, dt: 0.2)

        let settled = try XCTUnwrap(end.position)
        XCTAssertEqual(end.mode, .settled)
        XCTAssertEqual(settled.distance(to: cursor), config.comfortDistance, accuracy: 1)
        XCTAssertLessThan(settled.x, cursor.x)
        XCTAssertTrue(end.facingRight)
    }

    func testPetTooCloseBacksAway() throws {
        let cursor = Point(x: 800, y: 600)
        let start = PetState(mode: .resting, position: Point(x: 830, y: 600), facingRight: true, walkPhase: 0)
        let world = WorldSnapshot(chatGPTRunning: true, idleSeconds: 30, cursor: cursor, screens: [desk])

        let end = simulate(from: start, world: world, steps: 40, dt: 0.2)

        let settled = try XCTUnwrap(end.position)
        XCTAssertEqual(end.mode, .settled)
        XCTAssertEqual(settled.distance(to: cursor), config.comfortDistance, accuracy: 1)
    }

    func testIdleWalkCrossesToTheCursorScreen() throws {
        let screens = [
            ScreenRect(x: 0, y: 0, width: 1200, height: 800),
            ScreenRect(x: 1200, y: 0, width: 1200, height: 800),
        ]
        let cursor = Point(x: 1900, y: 400)
        let start = PetState(mode: .resting, position: Point(x: 200, y: 400), facingRight: true, walkPhase: 0)
        let world = WorldSnapshot(chatGPTRunning: true, idleSeconds: 40, cursor: cursor, screens: screens)

        let end = simulate(from: start, world: world, steps: 80, dt: 0.2)

        let settled = try XCTUnwrap(end.position)
        XCTAssertEqual(end.mode, .settled)
        XCTAssertEqual(screenContaining(settled, in: screens)?.x, 1200)
        XCTAssertEqual(settled.distance(to: cursor), config.comfortDistance, accuracy: 1)
    }

    func testFirstAppearanceUsesTheCursorScreen() throws {
        let screens = [
            ScreenRect(x: 0, y: 0, width: 1000, height: 800),
            ScreenRect(x: 1000, y: 0, width: 1000, height: 800),
        ]
        let world = WorldSnapshot(
            chatGPTRunning: true,
            idleSeconds: 0,
            cursor: Point(x: 1500, y: 400),
            screens: screens
        )

        let next = stepPet(state: .initial, world: world, config: config, dt: 0.1)
        let position = try XCTUnwrap(next.position)

        XCTAssertEqual(next.mode, .resting)
        XCTAssertEqual(screenContaining(position, in: screens)?.x, 1000)
    }

    func testLostScreenRespawnsOnARemainingDisplay() throws {
        let start = PetState(mode: .settled, position: Point(x: 2500, y: 200), facingRight: true, walkPhase: 0)
        let world = WorldSnapshot(
            chatGPTRunning: true,
            idleSeconds: 0,
            cursor: Point(x: 400, y: 300),
            screens: [desk]
        )

        let next = stepPet(state: start, world: world, config: config, dt: 0.1)
        let position = try XCTUnwrap(next.position)

        XCTAssertTrue(desk.contains(position))
        XCTAssertEqual(next.mode, .resting)
    }

    private func simulate(from start: PetState, world: WorldSnapshot, steps: Int, dt: Double) -> PetState {
        var state = start
        for _ in 0..<steps {
            state = stepPet(state: state, world: world, config: config, dt: dt)
        }
        return state
    }
}
