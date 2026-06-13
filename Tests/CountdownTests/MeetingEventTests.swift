import Foundation
import Testing
@testable import Countdown

/// SPEC: "Menu bar shows a live 'next meeting in Xm' ticker." Covers the
/// time-until formatting and in-progress detection used to render it.
@Suite struct MeetingEventTests {
    private func event(startOffset: TimeInterval, endOffset: TimeInterval = 1800) -> MeetingEvent {
        let now = Date()
        return MeetingEvent(id: "e", title: "T",
                            startDate: now.addingTimeInterval(startOffset),
                            endDate: now.addingTimeInterval(endOffset),
                            calendar: "C")
    }

    @Test func formatsTimeUntil() {
        // Offsets chosen away from minute boundaries so rounding is stable.
        #expect(event(startOffset: -30).formattedTimeUntil == "Now")
        #expect(event(startOffset: 45).formattedTimeUntil == "1 min")
        #expect(event(startOffset: 90).formattedTimeUntil == "2 min")
        #expect(event(startOffset: 3600, endOffset: 7200).formattedTimeUntil == "1h")
        #expect(event(startOffset: 7200, endOffset: 9000).formattedTimeUntil == "2h")
    }

    @Test func detectsInProgress() {
        #expect(event(startOffset: -10).isInProgress)
        #expect(!event(startOffset: 60).isInProgress)
    }

    @Test func equalityIsByID() {
        let now = Date()
        let a = MeetingEvent(id: "x", title: "A", startDate: now, endDate: now, calendar: "C")
        let b = MeetingEvent(id: "x", title: "B (different title)", startDate: now, endDate: now, calendar: "D")
        #expect(a == b)
    }
}
