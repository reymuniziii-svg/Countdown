import Foundation
import Testing
@testable import Countdown

/// Pure-logic tests for waveform trim geometry helpers.
/// Canvas rendering, gestures, AVAudioPlayer, and the progress ticker
/// are not unit-testable here (Command Line Tools only, no XCUITest) — verify manually.
@Suite struct WaveformTrimTests {

    // MARK: - AudioTrack coordinate primitives

    @Test func fractionAtTimeRoundTrip() {
        let track = AudioTrack(name: "t", fileName: "t.mp3", duration: 120)
        for t in [0.0, 30.0, 60.0, 120.0] {
            let frac = track.fraction(atTime: t)
            let back = track.time(atFraction: frac)
            #expect(abs(back - t) < 0.001)
        }
    }

    @Test func fractionAtTimeMidpoint() {
        let track = AudioTrack(name: "t", fileName: "t.mp3", duration: 100)
        #expect(abs(track.fraction(atTime: 50) - 0.5) < 0.001)
    }

    @Test func fractionAtTimeZeroDuration() {
        let track = AudioTrack(name: "t", fileName: "t.mp3", duration: 0)
        #expect(track.fraction(atTime: 0) == 0)
        #expect(track.fraction(atTime: 5) == 0)
    }

    @Test func timeAtFractionClampsBelowZero() {
        let track = AudioTrack(name: "t", fileName: "t.mp3", duration: 60)
        #expect(track.time(atFraction: -0.5) == 0)
    }

    @Test func timeAtFractionClampsAboveOne() {
        let track = AudioTrack(name: "t", fileName: "t.mp3", duration: 60)
        #expect(track.time(atFraction: 1.5) == 60)
    }

    // MARK: - clampSeek

    @Test func clampSeekInside() {
        #expect(clampSeek(target: 10, segStart: 5, segEnd: 20) == 10)
    }

    @Test func clampSeekBelowStart() {
        #expect(clampSeek(target: 2, segStart: 5, segEnd: 20) == 5)
    }

    @Test func clampSeekAboveEnd() {
        #expect(clampSeek(target: 25, segStart: 5, segEnd: 20) == 20)
    }

    // MARK: - clampHandles

    @Test func clampHandlesNormal() {
        let (s, e) = clampHandles(start: 10, end: 30, duration: 100)
        #expect(s == 10)
        #expect(e == 30)
    }

    @Test func clampHandlesEnforces30sCap() {
        let (s, e) = clampHandles(start: 0, end: 50, duration: 100)
        #expect(s == 0)
        #expect(e == 30)
    }

    @Test func clampHandlesEnforcesMinSep() {
        let (s, e) = clampHandles(start: 10, end: 10, duration: 100)
        #expect(e - s == 1)
    }

    @Test func clampHandlesSubOneDurationMinSep() {
        let (s, e) = clampHandles(start: 0, end: 0.3, duration: 0.5, minSep: min(1, 0.5))
        #expect(e - s <= 0.5)
    }

    @Test func clampHandlesClampsToZero() {
        let (s, _) = clampHandles(start: -5, end: 10, duration: 100)
        #expect(s == 0)
    }

    @Test func clampHandlesClampsToDuration() {
        let (_, e) = clampHandles(start: 70, end: 110, duration: 100)
        #expect(e == 100)
    }

    // MARK: - shiftWindow

    @Test func shiftWindowBasic() {
        let (s, e) = shiftWindow(start: 10, end: 40, by: 5, duration: 100)
        #expect(s == 15)
        #expect(e == 45)
    }

    @Test func shiftWindowClampsLeft() {
        let (s, e) = shiftWindow(start: 5, end: 35, by: -10, duration: 100)
        #expect(s == 0)
        #expect(e == 30) // length preserved
    }

    @Test func shiftWindowClampsRight() {
        let (s, e) = shiftWindow(start: 70, end: 100, by: 10, duration: 100)
        #expect(e == 100)
        #expect(e - s == 30) // length preserved
    }

    @Test func shiftWindowPreservesLength() {
        let len: TimeInterval = 25.0
        let (s, e) = shiftWindow(start: 10, end: 10 + len, by: 7, duration: 100)
        #expect(abs((e - s) - len) < 0.001)
    }
}
