// Screen geometry for the pet.
// Points use AppKit screen space: origin at the bottom-left of the primary display, y grows upward.

import Foundation

public struct Point: Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distance(to other: Point) -> Double {
        let dx = x - other.x
        let dy = y - other.y
        return (dx * dx + dy * dy).squareRoot()
    }

    /// Moves toward `target` by at most `maxDistance`. Reaches the target when it is closer than that.
    public func moved(toward target: Point, by maxDistance: Double) -> Point {
        let dx = target.x - x
        let dy = target.y - y
        let distance = (dx * dx + dy * dy).squareRoot()
        if distance <= maxDistance || distance < 0.000_001 {
            return target
        }
        let scale = maxDistance / distance
        return Point(x: x + dx * scale, y: y + dy * scale)
    }
}

public struct ScreenRect: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var minX: Double { x }
    public var minY: Double { y }
    public var maxX: Double { x + width }
    public var maxY: Double { y + height }

    public func contains(_ point: Point) -> Bool {
        point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
    }

    public func closestPoint(to point: Point) -> Point {
        Point(
            x: min(max(point.x, minX), maxX),
            y: min(max(point.y, minY), maxY)
        )
    }
}

public func screenContaining(_ point: Point, in screens: [ScreenRect]) -> ScreenRect? {
    screens.first { $0.contains(point) }
}

public func nearestScreen(to point: Point, in screens: [ScreenRect]) -> ScreenRect? {
    screens.min { lhs, rhs in
        lhs.closestPoint(to: point).distance(to: point) < rhs.closestPoint(to: point).distance(to: point)
    }
}

/// Pulls a point fully onto a display, except along an edge that touches another display.
/// `radius` is how far the pet's body extends past its center.
public func constrain(_ point: Point, screens: [ScreenRect], radius: Double) -> Point {
    guard let screen = screenContaining(point, in: screens) ?? nearestScreen(to: point, in: screens) else {
        return point
    }
    let projected = screen.closestPoint(to: point)
    let padding = max(0, radius)
    var minX = screen.minX
    var maxX = screen.maxX
    var minY = screen.minY
    var maxY = screen.maxY

    if screenContaining(Point(x: screen.minX - 1, y: projected.y), in: screens) == nil {
        minX += padding
    }
    if screenContaining(Point(x: screen.maxX + 1, y: projected.y), in: screens) == nil {
        maxX -= padding
    }
    if screenContaining(Point(x: projected.x, y: screen.minY - 1), in: screens) == nil {
        minY += padding
    }
    if screenContaining(Point(x: projected.x, y: screen.maxY + 1), in: screens) == nil {
        maxY -= padding
    }

    if minX > maxX {
        let mid = (screen.minX + screen.maxX) / 2
        minX = mid
        maxX = mid
    }
    if minY > maxY {
        let mid = (screen.minY + screen.maxY) / 2
        minY = mid
        maxY = mid
    }

    return Point(
        x: min(max(projected.x, minX), maxX),
        y: min(max(projected.y, minY), maxY)
    )
}

/// A point on `screen` at `distance` from the cursor, on the pet's side of the pointer.
/// The result stays on that screen so the pet remains visible and does not cover the cursor.
public func comfortTarget(
    cursor: Point,
    pet: Point,
    distance: Double,
    screen: ScreenRect,
    radius: Double
) -> Point {
    var dx = pet.x - cursor.x
    var dy = pet.y - cursor.y
    var magnitude = (dx * dx + dy * dy).squareRoot()
    if magnitude < 1 {
        // No direction yet: sit below and to the side of the pointer.
        dx = 0.55
        dy = -0.84
        magnitude = (dx * dx + dy * dy).squareRoot()
    }
    let raw = Point(
        x: cursor.x + dx / magnitude * distance,
        y: cursor.y + dy / magnitude * distance
    )
    return constrain(raw, screens: [screen], radius: radius)
}

/// Far corner of the cursor's display, used the first time the pet appears.
public func entrancePoint(near cursor: Point, screens: [ScreenRect], radius: Double) -> Point? {
    guard let screen = screenContaining(cursor, in: screens) ?? nearestScreen(to: cursor, in: screens) else {
        return nil
    }
    let corners = [
        Point(x: screen.minX, y: screen.minY),
        Point(x: screen.maxX, y: screen.minY),
        Point(x: screen.minX, y: screen.maxY),
        Point(x: screen.maxX, y: screen.maxY),
    ].map { constrain($0, screens: [screen], radius: radius) }
    return corners.max(by: { $0.distance(to: cursor) < $1.distance(to: cursor) })
}

/// One movement step toward `target`. Walks through displays that touch. Hops a gap when they do not.
public func planStep(
    from position: Point,
    to target: Point,
    screens: [ScreenRect],
    radius: Double,
    maxDistance: Double
) -> Point {
    guard !screens.isEmpty else { return position }
    let stepLimit = max(0, maxDistance)
    if stepLimit == 0 || position.distance(to: target) < 0.001 {
        return constrain(position, screens: screens, radius: radius)
    }

    let desired = position.moved(toward: target, by: stepLimit)
    if screenContaining(desired, in: screens) != nil {
        return constrain(desired, screens: screens, radius: radius)
    }

    let slides = [
        Point(x: desired.x, y: position.y),
        Point(x: position.x, y: desired.y),
    ]
    var bestSlide: Point?
    var bestDistance = position.distance(to: target)
    for slide in slides {
        guard screenContaining(slide, in: screens) != nil else { continue }
        let candidate = constrain(slide, screens: screens, radius: radius)
        let distance = candidate.distance(to: target)
        if distance + 0.5 < bestDistance {
            bestDistance = distance
            bestSlide = candidate
        }
    }
    if let bestSlide {
        return bestSlide
    }

    let destination = screenContaining(target, in: screens) ?? nearestScreen(to: target, in: screens)
    let current = screenContaining(position, in: screens) ?? nearestScreen(to: position, in: screens)
    if let current, let destination, current != destination {
        let exit = constrain(current.closestPoint(to: target), screens: screens, radius: radius)
        if position.distance(to: exit) <= 1.5 {
            let entry = destination.closestPoint(to: position)
            return constrain(entry, screens: screens, radius: radius)
        }
        let towardExit = position.moved(toward: exit, by: stepLimit)
        return constrain(towardExit, screens: screens, radius: radius)
    }

    if let destination {
        return constrain(destination.closestPoint(to: desired), screens: screens, radius: radius)
    }
    return position
}
