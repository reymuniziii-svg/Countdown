import Foundation
import Testing
@testable import Countdown

/// SPEC: "Smart timing — countdown duration matches your clip length (up to 30s).
/// Clips longer than 30s play just the last 30 seconds."
@Suite struct AudioTrackTests {
    @Test func clipUnder30PlaysFullClip() {
        let track = AudioTrack(name: "short", fileName: "short.mp3", duration: 20)
        #expect(track.segmentStart == 0)
        #expect(track.segmentEnd == 20)
        #expect(track.segmentDuration == 20)
        #expect(track.countdownDuration == 20)
        #expect(track.playbackStartOffset == 0)
    }

    @Test func clipOver30DefaultsToLast30Seconds() {
        let track = AudioTrack(name: "long", fileName: "long.mp3", duration: 100)
        #expect(track.segmentStart == 70)   // last 30s
        #expect(track.segmentEnd == 100)
        #expect(track.segmentDuration == 30)
        #expect(track.countdownDuration == 30)
        #expect(track.playbackStartOffset == 70)
    }

    @Test func segmentDurationNeverExceeds30() {
        // A manually-set 45s window is still capped to 30s of playback.
        let track = AudioTrack(name: "wide", fileName: "wide.mp3", duration: 200,
                               segmentStart: 10, segmentEnd: 55)
        #expect(track.segmentDuration == 30)
        #expect(track.countdownDuration == 30)
    }
}
