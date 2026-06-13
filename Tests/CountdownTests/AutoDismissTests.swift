import Foundation
import Testing
@testable import Countdown

/// SPEC must-work: "After the countdown reaches zero ('GO'), the overlay ALWAYS
/// exits cleanly. It must never get stuck on screen." — for real meetings, not
/// just the test preview.
@Suite struct AutoDismissTests {
    @Test func testPreviewAutoDismisses() {
        #expect(MeetingMonitor.shouldAutoDismissAtGO(isTest: true))
    }

    /// SPEC item 3 (headline): real calendar meetings must auto-dismiss at GO
    /// too — not just the test preview — so the overlay never stays stuck.
    @Test func realMeetingAutoDismisses() {
        #expect(MeetingMonitor.shouldAutoDismissAtGO(isTest: false),
                "Real meetings must auto-dismiss at GO, not just the test preview (SPEC item 3)")
    }

    /// The auto-dismiss must be finite (not stuck) and leave enough time to
    /// click Join for a real meeting; the test preview clears quickly.
    @Test func autoDismissDelaysAreSane() {
        #expect(MeetingMonitor.autoDismissDelay(isTest: false) >= 10)
        #expect(MeetingMonitor.autoDismissDelay(isTest: true) == 2)
    }
}
