import Foundation
import Testing
@testable import Countdown

/// SPEC must-work: "Calendar truth — fires for the right events at the right
/// time (no missed/duplicate/ghost triggers)" and "Launching the app while a
/// meeting is already in progress does NOT pop a silent, stuck overlay."
@Suite struct TriggerDecisionTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func event(_ id: String, startOffset: TimeInterval) -> MeetingEvent {
        MeetingEvent(id: id, title: id,
                     startDate: now.addingTimeInterval(startOffset),
                     endDate: now.addingTimeInterval(startOffset + 1800),
                     calendar: "C")
    }

    @Test func triggersWithinLeadWindow() {
        let decision = MeetingMonitor.decideTrigger(
            now: now, events: [event("a", startOffset: 5)],
            leadTime: 10, shownEventIDs: [], snoozedEvents: [:])
        #expect(decision == .trigger(event: event("a", startOffset: 5), secondsRemaining: 5))
    }

    @Test func doesNotTriggerBeforeLeadWindow() {
        let decision = MeetingMonitor.decideTrigger(
            now: now, events: [event("a", startOffset: 600)],
            leadTime: 10, shownEventIDs: [], snoozedEvents: [:])
        #expect(decision == .none)
    }

    @Test func firesOnlyOncePerEvent() {
        // Already-shown event must not re-trigger (no duplicate overlays).
        let decision = MeetingMonitor.decideTrigger(
            now: now, events: [event("a", startOffset: 5)],
            leadTime: 10, shownEventIDs: ["a"], snoozedEvents: [:])
        #expect(decision == .none)
    }

    @Test func snoozedEventIsSuppressed() {
        let decision = MeetingMonitor.decideTrigger(
            now: now, events: [event("a", startOffset: 5)],
            leadTime: 10, shownEventIDs: [],
            snoozedEvents: ["a": now.addingTimeInterval(120)])
        #expect(decision == .none)
    }

    @Test func picksEarliestEligibleEvent() {
        let decision = MeetingMonitor.decideTrigger(
            now: now,
            events: [event("a", startOffset: 5), event("b", startOffset: 8)],
            leadTime: 10, shownEventIDs: [], snoozedEvents: [:])
        #expect(decision == .trigger(event: event("a", startOffset: 5), secondsRemaining: 5))
    }

    /// GAP (SPEC item 7): launching during a meeting that's already underway and
    /// was never tracked must NOT pop a fresh overlay. Today the catch-up branch
    /// fires `.trigger(secondsRemaining: 0)` here — a silent, stuck overlay.
    @Test func inProgressMeetingOnLaunchDoesNotTrigger() {
        let decision = MeetingMonitor.decideTrigger(
            now: now, events: [event("a", startOffset: -30)],
            leadTime: 10, shownEventIDs: [], snoozedEvents: [:])
        #expect(decision == .none,
                "An in-progress meeting we never tracked must not pop an overlay on launch (SPEC item 7)")
    }
}
