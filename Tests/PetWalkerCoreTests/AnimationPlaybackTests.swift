import PetWalkerCore
import XCTest

final class AnimationPlaybackTests: XCTestCase {
    func testInputQueuesAReactionAndDoesNotResetTheCurrentReaction() {
        var playback = AnimationPlayback()
        playback.request(.mockType, now: 0.1)
        XCTAssertFalse(playback.advance(dt: 0.8, duration: 1, now: 0.8, following: false, roaming: false))
        XCTAssertEqual(playback.clip, .idleStill)
        XCTAssertEqual(playback.elapsed, 0.8, accuracy: 0.001)
        playback.advance(dt: 0.2, duration: 1, now: 1, following: false, roaming: false)
        XCTAssertEqual(playback.clip, .mockType)

        playback.request(.mockType, now: 1.1)
        playback.request(.idleInspect, now: 1.2)
        playback.request(.mockTalk, now: 1.3)
        XCTAssertFalse(playback.advance(dt: 1.4, duration: 2, now: 2.4, following: true, roaming: false))
        XCTAssertEqual(playback.clip, .mockType)
        XCTAssertEqual(playback.elapsed, 1.4, accuracy: 0.001)
        playback.advance(dt: 0.6, duration: 2, now: 3, following: true, roaming: false)
        XCTAssertEqual(playback.clip, .mockTalk)
    }

    func testIdleRotationVisitsAllFiveAndResumesAfterAReaction() {
        var playback = AnimationPlayback()
        var seen = [playback.clip]
        playback.request(.idleInspect, now: 0)
        playback.advance(dt: 1, duration: 1, now: 1, following: false, roaming: false)
        XCTAssertEqual(playback.clip, .idleInspect)
        for time in 2...5 {
            playback.advance(dt: 1, duration: 1, now: Double(time), following: false, roaming: false)
            seen.append(playback.clip)
        }
        XCTAssertEqual(seen, [.idleStill, .idleAdjust, .idleBreath, .idleNod, .idleSpecial])
    }

    func testWalkingPreviewCompletesWithoutAMovementTarget() {
        var playback = AnimationPlayback()
        playback.preview(.walk)
        playback.advance(dt: 1, duration: 1, now: 1, following: false, roaming: false)
        XCTAssertEqual(playback.clip, .walk)
        XCTAssertTrue(playback.isPreviewing)
        XCTAssertFalse(playback.advance(dt: 1, duration: 3, now: 2, following: false, roaming: false))
        playback.advance(dt: 2, duration: 3, now: 4, following: false, roaming: false)
        XCTAssertEqual(playback.clip, .idleAdjust)
        XCTAssertFalse(playback.isPreviewing)
    }

    func testAnIdleWalkTakesPriorityOverAPeek() {
        var playback = AnimationPlayback()
        playback.request(.windowPeek, now: 0)
        playback.advance(dt: 1, duration: 1, now: 1, following: true, roaming: true)
        XCTAssertEqual(playback.clip, .walk)
        XCTAssertFalse(playback.advance(dt: 0.1, duration: 3, now: 1.1, following: false, roaming: false))
        XCTAssertEqual(playback.clip, .walk)
        playback.advance(dt: 0.1, duration: 3, now: 1.2, following: false, roaming: false, arrived: true)
        XCTAssertEqual(playback.clip, .windowPeek)
    }
}
