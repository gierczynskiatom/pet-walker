import AppKit
import Darwin
import PetWalkerCore

/// Shows Kurogane. He walks toward the cursor after the user has been idle, and a click opens Codex.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let defaultPetName = "Kurogane"
    private static let petNameKey = "kurogane.name"
    private static let spriteScaleKey = "kurogane.spriteScale"
    private static let spriteScaleRange = 0.5...2.0

    private let preview: Bool
    private let defaults = UserDefaults.standard
    private var petName: String {
        defaults.string(forKey: Self.petNameKey) ?? Self.defaultPetName
    }
    private lazy var spriteScale: Double = {
        let saved = defaults.double(forKey: Self.spriteScaleKey)
        return Self.spriteScaleRange.contains(saved) ? saved : 1
    }()
    private var figureSize: NSSize {
        NSSize(width: KuroganeView.baseSize.width * spriteScale,
               height: KuroganeView.baseSize.height * spriteScale)
    }
    private var config: WalkerConfig {
        var config = WalkerConfig.standard
        config.petRadius *= spriteScale
        return config
    }

    private var state = PetState.initial
    private var panel: KuroganePanel?
    private var figure: KuroganeView?
    private var timer: Timer?
    private var lastReportedMode: PetMode?
    private var lastSaved = Point(x: .nan, y: .nan)
    private var terminationSource: DispatchSourceSignal?
    private let library = AnimationLibrary()
    private var pickedUpAt: Double?
    private var flick: PetFlick?
    private lazy var playback = AnimationPlayback(startingWith: preview ? .walk : .idleStill)
    private var lastTickTime: Double?
    private var followCursor: Point?
    private var followedThisIdle = false
    private var arrived = false
    private var roamTarget: Point?
    private var roamPauseUntil = 0.0
    private var lastTyping = -Double.infinity
    private var wasHovering = false
    private var nextPeekCheck = 0.0
    private var peekWindow: ScreenRect?
    private var micRunningSince: Double?
    private var micQuietSince: Double?
    private var reportedCapture = false
    private var nextMicPoll = 0.0
    private let mockTypingDistance = 260.0
    private let roamSpeed = 70.0

    override init() {
        preview = CommandLine.arguments.contains("--preview")
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        installTerminationHandler()
        installStatusItem()
        library.reload()
        restorePosition()
        installPanel()
        roamPauseUntil = ProcessInfo.processInfo.systemUptime + Double.random(in: 55...85)
        tick()
    }

    func applicationWillTerminate(_ notification: Notification) {
        savePosition(force: true)
        timer?.invalidate()
    }

    private func installTerminationHandler() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler {
            NSApp.terminate(nil)
        }
        source.resume()
        terminationSource = source
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let image = NSImage(systemSymbolName: "shield.fill", accessibilityDescription: nil) {
            image.isTemplate = true
            item.button?.image = image
        }

        let menu = NSMenu()
        let title = NSMenuItem(title: petName, action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        nameMenuItem = title

        let status = NSMenuItem(title: "Staying put", action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        statusMenuItem = status

        menu.addItem(.separator())
        let rename = NSMenuItem(title: "Rename Pet…", action: #selector(renamePet), keyEquivalent: "")
        rename.target = self
        menu.addItem(rename)
        let resize = NSMenuItem(title: "Sprite Size…", action: #selector(showSpriteSize), keyEquivalent: "")
        resize.target = self
        menu.addItem(resize)
        let importClip = NSMenuItem(title: "Import Animation Folder…", action: #selector(importAnimations), keyEquivalent: "")
        importClip.target = self
        menu.addItem(importClip)
        let previews = NSMenu(title: "Preview Animation")
        let slots = AnimationClip.idles + AnimationClip.allCases.filter { !AnimationClip.idles.contains($0) }
        for clip in slots {
            let entry = NSMenuItem(title: clip.slotName, action: #selector(previewAnimation(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = clip.rawValue
            previews.addItem(entry)
        }
        let previewItem = NSMenuItem(title: "Preview Animation", action: nil, keyEquivalent: "")
        previewItem.submenu = previews
        menu.addItem(previewItem)
        let open = NSMenuItem(title: "Open Codex", action: #selector(openCodex), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        let quit = NSMenuItem(title: "Quit \(petName)", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        quitMenuItem = quit

        menu.delegate = self
        item.menu = menu
        statusItem = item
        updatePetName()
    }

    private var statusItem: NSStatusItem?
    private var statusMenuItem: NSMenuItem?
    private var nameMenuItem: NSMenuItem?
    private var quitMenuItem: NSMenuItem?
    private lazy var sizeReadout = NSTextField(labelWithString: "")

    private func updatePetName() {
        let name = petName
        nameMenuItem?.title = name
        quitMenuItem?.title = "Quit \(name)"
        if let button = statusItem?.button {
            button.toolTip = name
            button.setAccessibilityLabel(name)
            if button.image == nil {
                button.title = String(name.prefix(1))
            }
        }
        figure?.setAccessibilityLabel(name)
    }

    @objc private func renamePet() {
        let alert = NSAlert()
        alert.messageText = "Rename Pet"
        alert.informativeText = "Leave the name blank to restore \(Self.defaultPetName)."
        let nameField = NSTextField(string: petName)
        nameField.frame = NSRect(x: 0, y: 0, width: 240, height: 24)
        nameField.setAccessibilityLabel("Pet name")
        alert.accessoryView = nameField
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = nameField
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let name = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            defaults.removeObject(forKey: Self.petNameKey)
        } else {
            defaults.set(name, forKey: Self.petNameKey)
        }
        updatePetName()
    }

    @objc private func showSpriteSize() {
        let alert = NSAlert()
        alert.messageText = "Sprite Size"
        alert.addButton(withTitle: "Done")

        let percent = (spriteScale * 100).rounded()
        let slider = NSSlider(
            value: percent,
            minValue: Self.spriteScaleRange.lowerBound * 100,
            maxValue: Self.spriteScaleRange.upperBound * 100,
            target: self,
            action: #selector(changeSpriteSize(_:))
        )
        slider.frame = NSRect(x: 0, y: 1, width: 194, height: 24)
        slider.isContinuous = true
        slider.setAccessibilityLabel("Sprite size in percent")
        sizeReadout.frame = NSRect(x: 202, y: 3, width: 46, height: 20)
        sizeReadout.alignment = .right
        sizeReadout.stringValue = "\(Int(percent))%"

        let controls = NSView(frame: NSRect(x: 0, y: 0, width: 248, height: 26))
        controls.addSubview(slider)
        controls.addSubview(sizeReadout)
        alert.accessoryView = controls
        alert.window.initialFirstResponder = slider
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func changeSpriteSize(_ slider: NSSlider) {
        let percent = slider.doubleValue.rounded()
        let scale = percent / 100
        guard Self.spriteScaleRange.contains(scale), scale != spriteScale else { return }
        spriteScale = scale
        defaults.set(scale, forKey: Self.spriteScaleKey)
        sizeReadout.stringValue = "\(Int(percent))%"
        roamTarget = nil
        flick = nil

        if let panel {
            let screens = screenRects()
            state.position = state.position.map { constrain($0, screens: screens, radius: config.petRadius) }
            let center = state.position ?? Point(x: panel.frame.midX, y: panel.frame.midY)
            panel.setFrame(panelFrame(at: center), display: true)
        }
    }

    private func installPanel() {
        let initialFrame = NSRect(origin: .zero, size: figureSize)
        let panel = KuroganePanel(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.ignoresMouseEvents = false

        let figure = KuroganeView(frame: initialFrame)
        figure.onClick = { [weak self] in self?.openCodex() }
        figure.onPickup = { [weak self] in self?.pickUp() }
        figure.onMove = { [weak self] center in
            self?.state.position = Point(x: center.x, y: center.y)
        }
        figure.onDrop = { [weak self] velocity in self?.drop(velocity: velocity) }
        panel.contentView = figure
        self.panel = panel
        self.figure = figure
        figure.setAccessibilityLabel(petName)
    }

    private func pickUp() {
        pickedUpAt = ProcessInfo.processInfo.systemUptime
        flick = nil
        followCursor = nil
        roamTarget = nil
        arrived = false
        state.mode = .resting
    }

    private func drop(velocity: Point?) {
        pickedUpAt = nil
        roamPauseUntil = ProcessInfo.processInfo.systemUptime + Double.random(in: 60...100)
        if let position = state.position, let velocity {
            let screens = screenRects()
            let display = screenContaining(position, in: screens) ?? nearestScreen(to: position, in: screens)
            if let display, let screen = NSScreen.screens.first(where: { screenRect($0.frame) == display }) {
                flick = PetFlick(from: position, velocity: velocity, screen: screenRect(screen.visibleFrame),
                                 halfWidth: figureSize.width / 2, halfHeight: figureSize.height / 2)
                if flick != nil {
                    if velocity.x != 0 { state.facingRight = velocity.x > 0 }
                    return
                }
            }
        }
        savePosition(force: true)
    }

    private func panelFrame(at position: Point) -> NSRect {
        let size = figureSize
        return NSRect(x: position.x - size.width / 2, y: position.y - size.height / 2,
                      width: size.width, height: size.height)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    @objc private func openCodex() {
        playback.request(.idleNod, now: ProcessInfo.processInfo.systemUptime)
        if library.frames(for: .idleNod).isEmpty { figure?.playNod() }
        ChatGPTWatch.openCodex()
    }

    @objc private func previewAnimation(_ item: NSMenuItem) {
        guard let id = item.representedObject as? String, let clip = AnimationClip(rawValue: id) else { return }
        playback.preview(clip)
    }

    @objc private func importAnimations() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Choose the folder containing your pet's animation sheets."
        panel.prompt = "Import Folder"
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let count = try library.importFolder(at: url)
            let alert = NSAlert()
            alert.messageText = count == 1 ? "Imported 1 animation" : "Imported \(count) animations"
            alert.runModal()
        } catch {
            let alert = NSAlert(error: error)
            alert.runModal()
        }
    }

    private func tick() {
        scheduleTimerIfNeeded()
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(now - (lastTickTime ?? now), 0.1)
        lastTickTime = now
        let config = self.config
        let idle = preview ? config.idleThreshold : systemIdleSeconds()
        let cursor = cursorPoint()
        let screens = screenRects()
        guard !screens.isEmpty, let figure else {
            panel?.orderOut(nil)
            return
        }
        if presentDragPerformance(now: now, dt: dt, pressed: figure.isDragging) { return }

        let dragging = figure.isDragging
        updateReactions(now: now, idle: idle, cursor: cursor, hovering: figure.isHovering && !dragging)
        planTravel(now: now, idle: idle, cursor: cursor, screens: screens, dragging: dragging)

        // Establish a position even while an animation is holding the figure in place.
        let standing = WorldSnapshot(chatGPTRunning: true, idleSeconds: 0, cursor: cursor, screens: screens)
        state = stepPet(state: state, world: standing, config: config, dt: 0)
        var followed = state
        if let target = followCursor, !dragging {
            let world = WorldSnapshot(chatGPTRunning: true, idleSeconds: config.idleThreshold,
                                      cursor: target, screens: screens)
            followed = stepPet(state: state, world: world, config: config, dt: dt)
            if followed.mode == .settled && followed.position == state.position {
                followCursor = nil
                arrived = true
            }
        }

        let following = followCursor != nil && !dragging
        let roaming = roamTarget != nil && !dragging
        let beganClip = playback.advance(dt: dt, duration: duration(of: playback.clip), now: now,
                                          following: following, roaming: roaming, arrived: arrived)
        arrived = false
        let clip = playback.clip

        let canTravel = clip == .walk && !playback.isPreviewing
        if canTravel && following {
            state = followed
            if state.mode == .settled {
                followCursor = nil
                arrived = true
            }
        } else if canTravel && roaming {
            advanceRoam(now: now, dt: dt, screens: screens)
        }

        guard let position = state.position else { return }
        if beganClip && clip == .windowPeek, let window = peekWindow {
            state.facingRight = position.x < window.minX + window.width / 2
        }
        present(clip, elapsed: playback.elapsed, dt: dt, title: canTravel && roaming ? "Roaming" : clip.title)
        savePosition(force: false)
        reportMode()
    }

    private func duration(of clip: AnimationClip) -> Double {
        let count = library.frames(for: clip).count
        return Double(count > 0 ? count : 30) / clip.framesPerSecond
    }

    private func presentDragPerformance(now: Double, dt: Double, pressed: Bool) -> Bool {
        if let pickedUpAt {
            let elapsed = (now - pickedUpAt).truncatingRemainder(dividingBy: duration(of: .pickup))
            present(.pickup, elapsed: elapsed, dt: dt)
            return true
        }
        guard var motion = flick else { return false }
        guard NSScreen.screens.contains(where: { screenRect($0.visibleFrame) == motion.screen }) else {
            flick = nil
            return false
        }
        if !pressed { motion.advance(by: dt) }
        flick = motion
        state.position = motion.position
        switch motion.phase {
        case .flight:
            present(.thrown, elapsed: motion.elapsed.truncatingRemainder(dividingBy: duration(of: .thrown)), dt: dt)
        case .fall:
            present(.fall, elapsed: motion.elapsed / motion.fallDuration * duration(of: .fall), dt: dt)
        case .recovery:
            let recoveryDuration = duration(of: .recover)
            if motion.elapsed >= recoveryDuration {
                flick = nil
                savePosition(force: true)
                return false
            }
            present(.recover, elapsed: motion.elapsed, dt: dt)
        }
        return true
    }

    private func present(_ clip: AnimationClip, elapsed: Double, dt: Double, title: String? = nil) {
        guard let position = state.position, let panel, let figure else { return }
        if !figure.isDragging {
            panel.setFrameOrigin(panelFrame(at: position).origin)
        }
        figure.present(
            clip: clip,
            frames: library.frames(for: clip),
            facingRight: state.facingRight,
            traveling: clip == .walk,
            mode: state.mode,
            walkPhase: state.walkPhase,
            elapsed: elapsed,
            dt: dt
        )
        panel.orderFrontRegardless()
        let title = title ?? clip.title
        if statusMenuItem?.title != title { statusMenuItem?.title = title }
    }

    private func planTravel(now: Double, idle: Double, cursor: Point, screens: [ScreenRect], dragging: Bool) {
        let threshold = config.idleThreshold
        if idle < threshold { followedThisIdle = false }
        guard !dragging else { return }
        if !followedThisIdle && idle >= threshold && followCursor == nil {
            followedThisIdle = true
            followCursor = cursor
            if roamTarget != nil {
                roamTarget = nil
                roamPauseUntil = now + Double.random(in: 65...105)
            }
        }
        if !preview && followCursor == nil && roamTarget == nil && idle < threshold && now >= roamPauseUntil,
           let position = state.position {
            roamTarget = roamDestination(from: position, screens: screens)
            roamPauseUntil = now + Double.random(in: 65...105)
        }
    }

    private func advanceRoam(now: Double, dt: Double, screens: [ScreenRect]) {
        guard let position = state.position, let target = roamTarget else { return }
        let next = planStep(
            from: position, to: target, screens: screens, radius: config.petRadius, maxDistance: roamSpeed * dt
        )
        if next.x > position.x + 0.4 {
            state.facingRight = true
        } else if next.x < position.x - 0.4 {
            state.facingRight = false
        }
        let distance = position.distance(to: next)
        state.walkPhase += distance / 8
        state.position = next
        if next.distance(to: target) < 8 || (dt > 0 && distance < 0.001) {
            roamTarget = nil
            roamPauseUntil = now + Double.random(in: 65...105)
            arrived = true
        }
    }

    private func roamDestination(from position: Point, screens: [ScreenRect]) -> Point? {
        guard let screen = screenContaining(position, in: screens) else { return nil }
        for _ in 0..<8 {
            let angle = Double.random(in: 0...(2 * .pi))
            let distance = Double.random(in: 160...420)
            let raw = Point(x: position.x + cos(angle) * distance, y: position.y + sin(angle) * distance)
            let placed = constrain(raw, screens: [screen], radius: config.petRadius)
            if placed.distance(to: position) > 80 { return placed }
        }
        return nil
    }

    private func updateReactions(now: Double, idle: Double, cursor: Point, hovering: Bool) {
        if hovering && !wasHovering {
            playback.request(.idleInspect, now: now)
        }
        wasHovering = hovering

        if let position = state.position, position.distance(to: cursor) < mockTypingDistance,
           keyboardIdleSeconds() < 0.45 {
            if now - lastTyping >= 1.6 { playback.request(.mockType, now: now) }
            lastTyping = now
        }

        updateMicrophone(now: now)
        guard !preview, !hovering, idle >= 0.6, idle < 8, now >= nextPeekCheck,
              let position = state.position else { return }
        nextPeekCheck = now + 1
        guard let window = FrontWindow.bounds() else { return }
        let distance: Double
        if window.contains(position) {
            distance = min(position.x - window.minX, window.maxX - position.x,
                           position.y - window.minY, window.maxY - position.y)
        } else {
            distance = position.distance(to: window.closestPoint(to: position))
        }
        guard distance < 144 else { return }
        peekWindow = window
        nextPeekCheck = now + Double.random(in: 18...28)
        playback.request(.windowPeek, now: now)
    }

    private func updateMicrophone(now: Double) {
        guard now >= nextMicPoll else { return }
        nextMicPoll = now + 0.35
        if MicMonitor.inputIsRunning() {
            micQuietSince = nil
            if micRunningSince == nil { micRunningSince = now }
            if !reportedCapture, let since = micRunningSince, now - since >= 1 {
                playback.request(.mockTalk, now: now)
                reportedCapture = true
            }
        } else {
            micRunningSince = nil
            if micQuietSince == nil { micQuietSince = now }
            if let since = micQuietSince, now - since >= 1 {
                reportedCapture = false
            }
        }
    }

    private func restorePosition() {
        guard defaults.object(forKey: "kurogane.x") != nil else { return }
        state.position = Point(
            x: defaults.double(forKey: "kurogane.x"),
            y: defaults.double(forKey: "kurogane.y")
        )
        state.mode = .resting
        lastSaved = state.position ?? lastSaved
    }

    private func savePosition(force: Bool) {
        guard let position = state.position else { return }
        if !force && position.distance(to: lastSaved) < 6 { return }
        defaults.set(position.x, forKey: "kurogane.x")
        defaults.set(position.y, forKey: "kurogane.y")
        lastSaved = position
    }

    private func reportMode() {
        guard state.mode != lastReportedMode else { return }
        lastReportedMode = state.mode
        if let position = state.position {
            let coordinates = String(format: "%.0f, %.0f", position.x, position.y)
            note("\(petName) \(state.mode.rawValue): \(coordinates)")
        }
    }

    private func scheduleTimerIfNeeded() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        RunLoop.main.add(timer, forMode: .eventTracking)
        self.timer = timer
    }

    private func screenRects() -> [ScreenRect] {
        NSScreen.screens.map { screenRect($0.frame) }
    }

    private func screenRect(_ rect: NSRect) -> ScreenRect {
        ScreenRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height)
    }

    private func cursorPoint() -> Point {
        let location = NSEvent.mouseLocation
        return Point(x: location.x, y: location.y)
    }

    private func keyboardIdleSeconds() -> Double {
        min(CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown),
            CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown))
    }

    private func systemIdleSeconds() -> Double {
        // kCGAnyInputEventType is a C macro that Swift does not import.
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: UInt32.max)!)
    }
}

extension AppDelegate: NSMenuDelegate {}

private func note(_ message: String) {
    var line = message
    line.append("\n")
    try? FileHandle.standardOutput.write(contentsOf: Data(line.utf8))
}
