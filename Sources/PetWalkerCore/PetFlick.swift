import Foundation

/// Estimates launch velocity from the final moving part of a drag.
public struct DragVelocity {
    private struct Sample {
        let point: Point
        let time: Double
    }

    private var samples: [Sample] = []

    public init() {}

    public mutating func record(_ point: Point, at time: Double) {
        if let last = samples.last, time <= last.time || point == last.point { return }
        samples.append(Sample(point: point, time: time))
        // Keep one sample just before the recent window for sparse drag events.
        let cutoff = time - 0.12
        if let firstRecent = samples.firstIndex(where: { $0.time >= cutoff }), firstRecent > 1 {
            samples.removeFirst(firstRecent - 1)
        }
    }

    public func releaseVelocity(at time: Double) -> Point? {
        guard let last = samples.last, time >= last.time, time - last.time <= 0.085 else { return nil }
        let first = samples.first { (0.008...0.10).contains(last.time - $0.time) }
            ?? samples.last { (0.008...0.18).contains(last.time - $0.time) }
        guard let first else { return nil }
        let elapsed = last.time - first.time
        let distance = first.point.distance(to: last.point)
        guard elapsed >= 0.008, distance >= 12 else { return nil }
        let speed = distance / elapsed
        guard speed >= 450 else { return nil }
        let launchedSpeed = min(2_400, max(750, speed * 1.35))
        return Point(x: (last.point.x - first.point.x) * launchedSpeed / distance,
                     y: (last.point.y - first.point.y) * launchedSpeed / distance)
    }
}

/// Drives the pet's window from release to the edge of one display and then down to its floor.
public struct PetFlick {
    public enum Phase {
        case flight
        case fall
        case recovery
    }

    public private(set) var phase: Phase = .flight
    public private(set) var elapsed: Double = 0
    public private(set) var position: Point
    public let screen: ScreenRect
    public let fallDuration: Double

    private let bounds: ScreenRect
    private let start: Point
    private let velocity: Point
    private let impact: Point
    private let flightDuration: Double
    private let bounce: Double
    private static let gravity = 2_400.0

    public init?(from position: Point, velocity: Point, screen: ScreenRect, halfWidth: Double, halfHeight: Double) {
        guard velocity.x.isFinite, velocity.y.isFinite, hypot(velocity.x, velocity.y) > 0 else { return nil }
        self.screen = screen
        let paddingX = min(screen.width / 2, halfWidth)
        let paddingY = min(screen.height / 2, halfHeight)
        bounds = ScreenRect(x: screen.minX + paddingX, y: screen.minY + paddingY,
                            width: screen.width - 2 * paddingX, height: screen.height - 2 * paddingY)
        start = bounds.closestPoint(to: position)
        self.position = start
        self.velocity = velocity

        let wallX = velocity.x > 0 ? bounds.maxX : bounds.minX
        let wallY = velocity.y > 0 ? bounds.maxY : bounds.minY
        let timeX = velocity.x == 0 ? .infinity : (wallX - start.x) / velocity.x
        let timeY = velocity.y == 0 ? .infinity : (wallY - start.y) / velocity.y
        flightDuration = min(timeX, timeY)
        impact = bounds.closestPoint(to: Point(x: start.x + velocity.x * flightDuration,
                                               y: start.y + velocity.y * flightDuration))
        let height = impact.y - bounds.minY
        bounce = height < 36 ? 320 : 0
        fallDuration = (bounce + sqrt(bounce * bounce + 2 * Self.gravity * height)) / Self.gravity
    }

    public mutating func advance(by dt: Double) {
        elapsed += max(0, dt)
        if phase == .flight {
            if elapsed < flightDuration {
                position = Point(x: start.x + velocity.x * elapsed, y: start.y + velocity.y * elapsed)
                return
            }
            elapsed -= flightDuration
            phase = .fall
        }
        if phase == .fall {
            if elapsed < fallDuration {
                let y = impact.y + bounce * elapsed - Self.gravity * elapsed * elapsed / 2
                position = bounds.closestPoint(to: Point(x: impact.x, y: y))
                return
            }
            elapsed -= fallDuration
            phase = .recovery
            position = Point(x: impact.x, y: bounds.minY)
        }
    }
}
