import Foundation

/// A performance Kurogane can play. The raw value is the file name to import.
public enum AnimationClip: String, CaseIterable, Sendable {
    case idleStill = "idle-still"
    case idleInspect = "idle-inspect"
    case idleNod = "idle-nod"
    case idleAdjust = "idle-adjust"
    case idleBreath = "idle-breath"
    case idleSpecial = "idle-special"
    case walk
    case mockType = "mock-type"
    case mockTalk = "mock-talk"
    case windowPeek = "window-peek"
    case pickup
    case thrown = "throw"
    case fall
    case recover

    public static let idles: [AnimationClip] = [
        .idleStill, .idleAdjust, .idleBreath, .idleNod, .idleSpecial,
    ]

    public var title: String {
        switch self {
        case .idleStill: "The Long Blink"
        case .idleInspect: "Beneath Notice"
        case .idleNod: "Almost Impressed"
        case .idleAdjust: "The Pauldron"
        case .idleBreath: "The Patient Exhale"
        case .idleSpecial: "A Duller Blade Would Do"
        case .walk: "No Reason to Hurry"
        case .mockType: "As You Wish"
        case .mockTalk: "Bla Bla Bla"
        case .windowPeek: "What Are You Doing?"
        case .pickup, .thrown, .fall, .recover: slotName
        }
    }

    public var slotName: String {
        switch self {
        case .idleStill: "Idle 1"
        case .idleAdjust: "Idle 2"
        case .idleBreath: "Idle 3"
        case .idleNod: "Idle 4 / Click"
        case .idleSpecial: "Idle 5"
        case .idleInspect: "Hover"
        case .walk: "Walk"
        case .mockType: "Typing Reaction"
        case .mockTalk: "Microphone Reaction"
        case .windowPeek: "Window Peek"
        case .pickup: "Picked Up"
        case .thrown: "Thrown"
        case .fall: "Fall"
        case .recover: "Get Up"
        }
    }

    /// Playback rate for a 30-frame loop. Walk is slower on purpose.
    public var framesPerSecond: Double {
        switch self {
        case .walk: 10
        case .mockType, .thrown, .fall: 14
        case .idleSpecial: 8
        case .mockTalk, .idleStill, .idleInspect, .idleNod, .idleAdjust, .idleBreath, .windowPeek, .pickup, .recover: 12
        }
    }

    /// Matches `idle-still.png`, `idle_still.png`, or a name that ends with the id.
    public static func match(filename: String) -> AnimationClip? {
        let stem = (filename as NSString).deletingPathExtension
            .lowercased()
            .replacingOccurrences(of: "_", with: "-")
            .replacingOccurrences(of: " ", with: "-")
        return allCases.first { stem == $0.rawValue || stem.hasSuffix("-\($0.rawValue)") || stem.hasSuffix($0.rawValue) }
    }
}
