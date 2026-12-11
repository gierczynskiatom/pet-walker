import AppKit
import PetWalkerCore

/// Kurogane, drawn by this app. A click opens Codex. Dragging him does not move the pointer.
final class KuroganeView: NSView {
    static let baseSize = NSSize(width: 84, height: 112)

    var onClick: (() -> Void)?
    var onPickup: (() -> Void)?
    var onMove: ((CGPoint) -> Void)?
    var onDrop: ((Point?) -> Void)?

    private(set) var isDragging = false
    private(set) var isHovering = false
    private var facingRight = true
    private var walking = false
    private var walkPhase = 0.0
    private var clipFrames: [CGImage] = []
    private var clipTime = 0.0
    private var clipFPS = 12.0
    private var hovering = false
    private var disdain = 0.0
    private var nod = 0.0
    private var blink = 0.0
    private var blinkWait = 0.0
    private var idleTime = 0.0
    private var previousMode: PetMode?
    private var dragAnchor: CGPoint?
    private var windowAnchor: CGPoint?
    private var dragged = false
    private var dragVelocity = DragVelocity()

    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func present(
        clip: AnimationClip,
        frames: [CGImage],
        facingRight: Bool,
        traveling: Bool,
        mode: PetMode,
        walkPhase: Double,
        elapsed: Double,
        dt: Double
    ) {
        let step = min(max(dt, 0), 0.1)
        clipFrames = frames
        clipFPS = clip.framesPerSecond
        clipTime = elapsed
        syncMotion(
            facingRight: facingRight,
            traveling: traveling && frames.isEmpty,
            mode: mode,
            walkPhase: walkPhase,
            dt: step
        )
    }

    private func syncMotion(facingRight: Bool, traveling: Bool, mode: PetMode, walkPhase: Double, dt: Double) {
        if let previousMode {
            if previousMode == .approaching && mode == .resting {
                disdain = 1
                triggerBlink()
            } else if previousMode == .approaching && mode == .settled {
                nod = 1
            }
        }
        previousMode = mode
        self.facingRight = facingRight
        self.walkPhase = walkPhase
        walking = traveling
        let step = dt
        disdain = max(0, disdain - step / 1.35)
        nod = max(0, nod - step / 0.7)
        idleTime += step
        if blink > 0 {
            blink += step
            if blink > 0.62 { blink = 0 }
        } else {
            blinkWait += step
            if blinkWait > 6.4 {
                blinkWait = 0
                triggerBlink()
            }
        }
        needsDisplay = true
    }

    func playNod() {
        nod = 1
        needsDisplay = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        isHovering = true
        disdain = max(disdain, 1)
        triggerBlink()
        NSCursor.pointingHand.set()
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        isHovering = false
        NSCursor.arrow.set()
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let mouse = screenLocation(of: event)
        dragAnchor = mouse
        windowAnchor = window?.frame.origin
        dragged = false
        isDragging = true
        dragVelocity = DragVelocity()
        dragVelocity.record(Point(x: mouse.x, y: mouse.y), at: event.timestamp)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let dragAnchor else { return }
        let mouse = screenLocation(of: event)
        if !dragged {
            guard hypot(mouse.x - dragAnchor.x, mouse.y - dragAnchor.y) > 3 else { return }
            dragged = true
            onPickup?()
        }
        dragVelocity.record(Point(x: mouse.x, y: mouse.y), at: event.timestamp)
        moveDraggedWindow(to: mouse)
    }

    override func mouseUp(with event: NSEvent) {
        guard isDragging else { return }
        if dragged {
            let mouse = screenLocation(of: event)
            moveDraggedWindow(to: mouse)
            isDragging = false
            onDrop?(dragVelocity.releaseVelocity(at: event.timestamp))
        } else {
            isDragging = false
            onClick?()
        }
        dragAnchor = nil
        windowAnchor = nil
        dragged = false
    }

    private func moveDraggedWindow(to mouse: CGPoint) {
        guard let dragAnchor, let windowAnchor, let window else { return }
        window.setFrameOrigin(CGPoint(
            x: windowAnchor.x + mouse.x - dragAnchor.x,
            y: windowAnchor.y + mouse.y - dragAnchor.y
        ))
        let frame = window.frame
        onMove?(CGPoint(x: frame.midX, y: frame.midY))
    }

    private func screenLocation(of event: NSEvent) -> CGPoint {
        guard let location = event.cgEvent?.location else { return NSEvent.mouseLocation }
        return CGPoint(x: location.x, y: CGDisplayBounds(CGMainDisplayID()).height - location.y)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let frame = spriteFrame()
        context.saveGState()
        let artwork = NSRect(origin: .zero, size: Self.baseSize)
        context.translateBy(x: bounds.minX, y: bounds.minY)
        context.scaleBy(x: bounds.width / artwork.width, y: bounds.height / artwork.height)
        if frame == nil { drawShadow() }
        if !facingRight {
            context.translateBy(x: artwork.width, y: 0)
            context.scaleBy(x: -1, y: 1)
        }
        if let frame {
            let image = NSImage(cgImage: frame, size: NSSize(width: frame.width, height: frame.height))
            image.draw(in: artwork, from: .zero, operation: .sourceOver, fraction: 1)
        } else {
            let stride = walking ? walkPhase * 0.55 : 0
            let bob = walking ? abs(sin(stride)) * 1.6 : sin(idleTime * 1.1) * 0.45
            context.translateBy(x: 0, y: bob)
            drawBody(stride: stride)
            drawHead()
        }
        context.restoreGState()
    }

    private func spriteFrame() -> CGImage? {
        guard !clipFrames.isEmpty else { return nil }
        let index = min(clipFrames.count - 1, Int(clipTime * clipFPS))
        return clipFrames[index]
    }

    private func triggerBlink() {
        if blink <= 0 { blink = 0.01 }
    }

    private func drawShadow() {
        Ink.shadow.setFill()
        NSBezierPath(ovalIn: CGRect(x: 24, y: 3, width: 36, height: 7)).fill()
    }

    private func drawBody(stride: Double) {
        let step = CGFloat(sin(stride) * 3.2)
        boot(x: 26, shift: step)
        boot(x: 44, shift: -step)
        greave(x: 30, shift: step)
        greave(x: 46, shift: -step)

        lamellar(y: 36, topInset: 3, height: 8)
        lamellar(y: 42, topInset: 2, height: 8)
        lamellar(y: 48, topInset: 1, height: 9)

        lamellar(y: 56, topInset: 0, height: 8)
        lamellar(y: 62, topInset: 0, height: 8)
        plate(CGRect(x: 27, y: 68, width: 30, height: 12), radius: 3)
        rivet(CGPoint(x: 33, y: 74))
        rivet(CGPoint(x: 51, y: 74))
        rivet(CGPoint(x: 33, y: 60))
        rivet(CGPoint(x: 51, y: 60))

        let lace = NSBezierPath()
        lace.move(to: CGPoint(x: 34, y: 58))
        lace.curve(to: CGPoint(x: 50, y: 66), controlPoint1: CGPoint(x: 38, y: 70), controlPoint2: CGPoint(x: 46, y: 54))
        lace.move(to: CGPoint(x: 50, y: 58))
        lace.curve(to: CGPoint(x: 34, y: 66), controlPoint1: CGPoint(x: 46, y: 70), controlPoint2: CGPoint(x: 38, y: 54))
        Ink.burgundy.setStroke()
        lace.lineWidth = 1.6
        lace.lineCapStyle = .round
        lace.stroke()
        Ink.burgundy.setFill()
        NSBezierPath(ovalIn: CGRect(x: 39.5, y: 60.5, width: 5, height: 5)).fill()

        pauldron(CGRect(x: 6, y: 64, width: 26, height: 18))
        pauldron(CGRect(x: 52, y: 64, width: 26, height: 18))
    }

    private func drawHead() {
        let chin = CGFloat(max(disdain, hovering ? 0.85 : 0))
        let nodAngle = CGFloat(sin(nod * .pi) * 0.07)
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        let pivot = CGPoint(x: 42, y: 80)
        context.translateBy(x: pivot.x, y: pivot.y)
        context.rotate(by: nodAngle - chin * 0.11)
        context.translateBy(x: -pivot.x, y: -pivot.y + chin * 1.8)

        let helm = NSBezierPath()
        helm.move(to: CGPoint(x: 24, y: 92))
        helm.curve(to: CGPoint(x: 60, y: 92), controlPoint1: CGPoint(x: 22, y: 108), controlPoint2: CGPoint(x: 62, y: 108))
        helm.close()
        Ink.steel.setFill()
        helm.fill()
        Ink.brass.setStroke()
        helm.lineWidth = 1.3
        helm.stroke()

        let mask = NSBezierPath()
        mask.move(to: CGPoint(x: 30, y: 93))
        mask.line(to: CGPoint(x: 54, y: 93))
        mask.curve(to: CGPoint(x: 42, y: 78), controlPoint1: CGPoint(x: 56, y: 84), controlPoint2: CGPoint(x: 50, y: 78))
        mask.curve(to: CGPoint(x: 30, y: 93), controlPoint1: CGPoint(x: 34, y: 78), controlPoint2: CGPoint(x: 28, y: 84))
        Ink.mask.setFill()
        mask.fill()
        Ink.brassDark.setStroke()
        mask.lineWidth = 1
        mask.stroke()

        let open = eyeOpen(chin: chin)
        almondEye(at: CGPoint(x: 36, y: 92), open: open)
        almondEye(at: CGPoint(x: 48, y: 92), open: open)

        let crescent = NSBezierPath()
        crescent.move(to: CGPoint(x: 32, y: 106))
        crescent.curve(to: CGPoint(x: 52, y: 106), controlPoint1: CGPoint(x: 33, y: 94), controlPoint2: CGPoint(x: 51, y: 94))
        crescent.curve(to: CGPoint(x: 32, y: 106), controlPoint1: CGPoint(x: 48, y: 100), controlPoint2: CGPoint(x: 36, y: 100))
        crescent.close()
        Ink.brass.setFill()
        crescent.fill()
        Ink.brassDark.setStroke()
        crescent.lineWidth = 0.6
        crescent.stroke()

        let medallion = NSBezierPath(ovalIn: CGRect(x: 38, y: 95, width: 8, height: 8))
        Ink.brass.setFill()
        medallion.fill()
        Ink.brassDark.setStroke()
        medallion.lineWidth = 0.8
        medallion.stroke()
        Ink.burgundy.setFill()
        NSBezierPath(ovalIn: CGRect(x: 40.2, y: 97.2, width: 3.6, height: 3.6)).fill()

        context.restoreGState()
    }

    private func lamellar(y: CGFloat, topInset: CGFloat, height: CGFloat) {
        let path = NSBezierPath()
        path.move(to: CGPoint(x: 24 + topInset, y: y + height))
        path.line(to: CGPoint(x: 60 - topInset, y: y + height))
        path.line(to: CGPoint(x: 62, y: y))
        path.line(to: CGPoint(x: 22, y: y))
        path.close()
        Ink.steel.setFill()
        path.fill()
        Ink.brassDark.setStroke()
        path.lineWidth = 0.9
        path.stroke()
        let edge = NSBezierPath()
        edge.move(to: CGPoint(x: 26 + topInset, y: y + height - 1.1))
        edge.line(to: CGPoint(x: 58 - topInset, y: y + height - 1.1))
        Ink.brass.setStroke()
        edge.lineWidth = 1
        edge.stroke()
    }

    private func eyeOpen(chin: CGFloat) -> CGFloat {
        let close: CGFloat
        if blink <= 0 {
            close = 0
        } else if blink < 0.2 {
            close = CGFloat(blink / 0.2)
        } else if blink < 0.34 {
            close = 1
        } else if blink < 0.62 {
            close = CGFloat(1 - (blink - 0.34) / 0.28)
        } else {
            close = 0
        }
        let lid = 0.22 + chin * 0.34
        return max(0.12, (1 - lid) * (1 - close))
    }

    private func almondEye(at center: CGPoint, open: CGFloat) {
        let height = 1.15 + 3.4 * open
        let path = NSBezierPath()
        path.move(to: CGPoint(x: center.x - 4.4, y: center.y))
        path.curve(
            to: CGPoint(x: center.x + 4.4, y: center.y),
            controlPoint1: CGPoint(x: center.x - 2.2, y: center.y + height),
            controlPoint2: CGPoint(x: center.x + 2.2, y: center.y + height)
        )
        path.curve(
            to: CGPoint(x: center.x - 4.4, y: center.y),
            controlPoint1: CGPoint(x: center.x + 2.4, y: center.y - height * 0.35),
            controlPoint2: CGPoint(x: center.x - 2.4, y: center.y - height * 0.35)
        )
        Ink.amberDeep.setFill()
        path.fill()
        let glint = NSBezierPath()
        glint.move(to: CGPoint(x: center.x - 2.2, y: center.y))
        glint.curve(
            to: CGPoint(x: center.x + 2.2, y: center.y),
            controlPoint1: CGPoint(x: center.x - 1, y: center.y + height * 0.45),
            controlPoint2: CGPoint(x: center.x + 1, y: center.y + height * 0.45)
        )
        glint.line(to: CGPoint(x: center.x - 2.2, y: center.y))
        Ink.amber.setFill()
        glint.fill()
    }

    private func boot(x: CGFloat, shift: CGFloat) {
        let path = NSBezierPath()
        path.move(to: CGPoint(x: x + shift, y: 16))
        path.line(to: CGPoint(x: x + 14 + shift, y: 16))
        path.line(to: CGPoint(x: x + 16 + shift, y: 8))
        path.line(to: CGPoint(x: x + 15 + shift, y: 5))
        path.line(to: CGPoint(x: x - 1 + shift, y: 5))
        path.close()
        Ink.steel.setFill()
        path.fill()
        Ink.brassDark.setFill()
        NSBezierPath(rect: CGRect(x: x - 1 + shift, y: 5, width: 16, height: 2.6)).fill()
    }

    private func greave(x: CGFloat, shift: CGFloat) {
        let path = NSBezierPath()
        path.move(to: CGPoint(x: x + 1 + shift, y: 38))
        path.line(to: CGPoint(x: x + 11 + shift, y: 38))
        path.line(to: CGPoint(x: x + 10 + shift, y: 16))
        path.line(to: CGPoint(x: x + 2 + shift, y: 16))
        path.close()
        Ink.steel.setFill()
        path.fill()
        Ink.brassDark.setStroke()
        path.lineWidth = 0.8
        path.stroke()
        binding(CGRect(x: x + 2 + shift, y: 26, width: 8, height: 2.4))
    }

    private func plate(_ rect: CGRect, radius: CGFloat) {
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        Ink.steel.setFill()
        path.fill()
        Ink.steelLite.setStroke()
        path.lineWidth = 1
        path.stroke()
        Ink.brassDark.setStroke()
        let edge = NSBezierPath()
        edge.move(to: CGPoint(x: rect.minX + 1.5, y: rect.maxY - 1.2))
        edge.line(to: CGPoint(x: rect.maxX - 1.5, y: rect.maxY - 1.2))
        edge.lineWidth = 1.1
        edge.stroke()
    }

    private func pauldron(_ rect: CGRect) {
        let path = NSBezierPath(ovalIn: rect)
        Ink.steel.setFill()
        path.fill()
        Ink.brass.setStroke()
        path.lineWidth = 1.5
        path.stroke()
        rivet(CGPoint(x: rect.midX, y: rect.midY + 1))
    }

    private func binding(_ rect: CGRect) {
        Ink.burgundy.setFill()
        NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1).fill()
    }

    private func rivet(_ center: CGPoint) {
        let dot = CGRect(x: center.x - 1.3, y: center.y - 1.3, width: 2.6, height: 2.6)
        Ink.brass.setFill()
        NSBezierPath(ovalIn: dot).fill()
    }
}

private enum Ink {
    static let steel = NSColor(srgbRed: 0.13, green: 0.14, blue: 0.15, alpha: 1)
    static let steelLite = NSColor(srgbRed: 0.32, green: 0.33, blue: 0.35, alpha: 1)
    static let brass = NSColor(srgbRed: 0.79, green: 0.62, blue: 0.30, alpha: 1)
    static let brassDark = NSColor(srgbRed: 0.46, green: 0.34, blue: 0.14, alpha: 1)
    static let burgundy = NSColor(srgbRed: 0.48, green: 0.08, blue: 0.13, alpha: 1)
    static let mask = NSColor(srgbRed: 0.18, green: 0.17, blue: 0.16, alpha: 1)
    static let amber = NSColor(srgbRed: 0.96, green: 0.62, blue: 0.16, alpha: 1)
    static let amberDeep = NSColor(srgbRed: 0.42, green: 0.20, blue: 0.04, alpha: 1)
    static let shadow = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.28)
}

final class KuroganePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
