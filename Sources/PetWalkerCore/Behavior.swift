// Decides when the pet rests, and when it walks toward the cursor after the user has been idle.
// It stops at a comfort distance so it stays in view without covering the pointer.

import Foundation

public enum PetMode: String, Equatable, Sendable {
    case hidden
    case resting
    case approaching
    case settled
}

public struct WalkerConfig: Equatable, Sendable {
    public var idleThreshold: Double
    public var comfortDistance: Double
    public var speed: Double
    public var arriveDistance: Double
    public var petRadius: Double

    public init(
        idleThreshold: Double = 10,
        comfortDistance: Double = 180,
        speed: Double = 120,
        arriveDistance: Double = 8,
        petRadius: Double = 58
    ) {
        self.idleThreshold = idleThreshold
        self.comfortDistance = comfortDistance
        self.speed = speed
        self.arriveDistance = arriveDistance
        self.petRadius = petRadius
    }

    public static let standard = WalkerConfig()
}

public struct PetState: Equatable, Sendable {
    public var mode: PetMode
    public var position: Point?
    public var facingRight: Bool
    public var walkPhase: Double

    public init(mode: PetMode, position: Point?, facingRight: Bool, walkPhase: Double) {
        self.mode = mode
        self.position = position
        self.facingRight = facingRight
        self.walkPhase = walkPhase
    }

    public static let initial = PetState(mode: .hidden, position: nil, facingRight: true, walkPhase: 0)
}

public struct WorldSnapshot: Equatable, Sendable {
    public var chatGPTRunning: Bool
    public var idleSeconds: Double
    public var cursor: Point
    public var screens: [ScreenRect]

    public init(chatGPTRunning: Bool, idleSeconds: Double, cursor: Point, screens: [ScreenRect]) {
        self.chatGPTRunning = chatGPTRunning
        self.idleSeconds = idleSeconds
        self.cursor = cursor
        self.screens = screens
    }
}

public func stepPet(
    state: PetState,
    world: WorldSnapshot,
    config: WalkerConfig = .standard,
    dt: Double
) -> PetState {
    var state = state

    guard world.chatGPTRunning else {
        state.mode = .hidden
        return state
    }
    guard !world.screens.isEmpty else {
        return state
    }

    let positioned = state.position.map { screenContaining($0, in: world.screens) != nil } ?? false
    if !positioned {
        state.position = entrancePoint(near: world.cursor, screens: world.screens, radius: config.petRadius)
        state.mode = .resting
    }
    guard let position = state.position else {
        state.mode = .hidden
        return state
    }

    if world.idleSeconds < config.idleThreshold {
        state.mode = .resting
        return state
    }

    guard let cursorScreen = screenContaining(world.cursor, in: world.screens)
            ?? nearestScreen(to: world.cursor, in: world.screens) else {
        state.mode = .resting
        return state
    }

    let target = comfortTarget(
        cursor: world.cursor,
        pet: position,
        distance: config.comfortDistance,
        screen: cursorScreen,
        radius: config.petRadius
    )
    if position.distance(to: target) <= config.arriveDistance {
        state.position = target
        state.mode = .settled
        return state
    }

    let next = planStep(
        from: position,
        to: target,
        screens: world.screens,
        radius: config.petRadius,
        maxDistance: config.speed * max(0, dt)
    )
    if next.x > position.x + 0.5 {
        state.facingRight = true
    } else if next.x < position.x - 0.5 {
        state.facingRight = false
    }
    state.walkPhase += position.distance(to: next) / 8
    state.position = next
    if next.distance(to: target) <= config.arriveDistance {
        state.position = target
        state.mode = .settled
    } else {
        state.mode = .approaching
    }
    return state
}
