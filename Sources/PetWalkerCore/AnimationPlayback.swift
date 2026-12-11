/// Performs complete clips. Requests can select what plays next without touching the current frame.
public struct AnimationPlayback {
    public private(set) var clip: AnimationClip = .idleStill
    public private(set) var elapsed: Double = 0
    public private(set) var isPreviewing = false
    private var nextIdle = 1
    private var requests: [AnimationClip: Double] = [:]
    private var queuedPreview: AnimationClip?

    public init(startingWith clip: AnimationClip = .idleStill) {
        self.clip = clip
    }

    public mutating func request(_ clip: AnimationClip, now: Double) {
        guard clip != self.clip else { return }
        requests[clip] = now
    }

    public mutating func preview(_ clip: AnimationClip) {
        queuedPreview = clip
    }

    @discardableResult
    public mutating func advance(
        dt: Double, duration: Double, now: Double, following: Bool, roaming: Bool, arrived: Bool = false
    ) -> Bool {
        elapsed += dt
        let travelEnded = clip == .walk && !isPreviewing && arrived && !following && !roaming
        guard elapsed >= duration - 0.000_001 || travelEnded else { return false }

        requests = requests.filter { now - $0.value < 8 }
        elapsed = 0
        isPreviewing = queuedPreview != nil
        if let preview = queuedPreview {
            clip = preview
            queuedPreview = nil
        } else if let reaction = AnimationClip.reactions.first(where: { requests[$0] != nil }) {
            clip = reaction
            requests.removeValue(forKey: reaction)
        } else if following {
            clip = .walk
        } else if requests.removeValue(forKey: .windowPeek) != nil {
            clip = .windowPeek
        } else if roaming {
            clip = .walk
        } else {
            clip = AnimationClip.idles[nextIdle]
            nextIdle = (nextIdle + 1) % AnimationClip.idles.count
        }
        return true
    }
}

private extension AnimationClip {
    static let reactions: [Self] = [.mockTalk, .mockType, .idleNod, .idleInspect]
}
