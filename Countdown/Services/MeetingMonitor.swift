import AppKit
import Combine
import Foundation

@MainActor
final class MeetingMonitor: ObservableObject {
    @Published var activeOverlayEvent: MeetingEvent?
    @Published var shouldShowOverlay = false
    @Published var countdownSeconds: Int = 0

    private let calendarService: CalendarService
    private let audioManager: AudioManager
    private var checkTimer: Timer?
    private var countdownTimer: Timer?
    private var autoDismissTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private var shownEventIDs: Set<String> = []
    private var snoozedEvents: [String: Date] = [:]
    private var lastCleanupDate = Date()
    private var activeCountdownIsTest = false

    var isEnabled: Bool {
        get { CountdownPreferences.bool(forKey: CountdownPreferences.countdownEnabled, default: true) }
        set {
            CountdownPreferences.set(newValue, forKey: CountdownPreferences.countdownEnabled)
            if newValue {
                checkUpcomingMeetings()
            } else {
                if let activeOverlayEvent {
                    shownEventIDs.remove(activeOverlayEvent.id)
                }
                dismiss()
            }
            objectWillChange.send()
        }
    }

    var overlayEnabled: Bool {
        get { CountdownPreferences.bool(forKey: CountdownPreferences.overlayEnabled, default: true) }
        set {
            CountdownPreferences.set(newValue, forKey: CountdownPreferences.overlayEnabled)
            shouldShowOverlay = newValue && activeOverlayEvent != nil
            objectWillChange.send()
        }
    }

    /// Trigger lead time = active clip duration (capped at 30s), or 10s if no clip
    var triggerLeadTime: TimeInterval {
        audioManager.activeTrack?.countdownDuration ?? 10
    }

    init(calendarService: CalendarService, audioManager: AudioManager) {
        self.calendarService = calendarService
        self.audioManager = audioManager

        calendarService.$events
            .receive(on: RunLoop.main)
            .sink { [weak self] events in
                self?.handleCalendarEventsUpdated(events)
            }
            .store(in: &cancellables)
    }

    func start() {
        checkTimer?.invalidate()
        // A 1s cadence keeps countdown/audio alignment tight without relying on coarse polling.
        checkTimer = Timer.scheduledOnMainRunLoop(interval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.checkUpcomingMeetings()
            }
        }
        checkUpcomingMeetings()
    }

    func stop() {
        checkTimer?.invalidate()
        checkTimer = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
        autoDismissTimer?.invalidate()
        autoDismissTimer = nil
    }

    func dismiss() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        autoDismissTimer?.invalidate()
        autoDismissTimer = nil
        audioManager.stop()
        shouldShowOverlay = false
        activeOverlayEvent = nil
        countdownSeconds = 0
        activeCountdownIsTest = false
    }

    func snooze(minutes: Int = 1) {
        guard let event = activeOverlayEvent else { return }
        snoozedEvents[event.id] = Date().addingTimeInterval(TimeInterval(minutes * 60))
        shownEventIDs.remove(event.id)
        dismiss()
    }

    func joinMeeting() {
        guard let event = activeOverlayEvent, let url = event.videoLink else { return }
        NSWorkspace.shared.open(url)
        dismiss()
    }

    func startTestCountdown(title: String = "All Hands") {
        dismiss()

        let leadTimeSeconds = max(1, Int(ceil(triggerLeadTime)))
        let now = Date()
        let testEvent = MeetingEvent(
            id: "test_\(UUID().uuidString)",
            title: title,
            startDate: now.addingTimeInterval(TimeInterval(leadTimeSeconds)),
            endDate: now.addingTimeInterval(TimeInterval(leadTimeSeconds + 1800)),
            calendar: "Countdown Preview",
            videoLink: nil,
            isAllDay: false
        )

        triggerCountdown(for: testEvent, secondsRemaining: leadTimeSeconds, isTest: true)
    }

    // MARK: - Meeting Check

    private func handleCalendarEventsUpdated(_ events: [MeetingEvent]) {
        if let activeOverlayEvent,
           !events.contains(where: { $0.id == activeOverlayEvent.id }) {
            dismiss()
        }

        checkUpcomingMeetings()
    }

    private func checkUpcomingMeetings() {
        guard isEnabled else { return }

        let now = Date()

        // Daily cleanup
        if !Calendar.current.isDate(now, inSameDayAs: lastCleanupDate) {
            shownEventIDs.removeAll()
            snoozedEvents.removeAll()
            lastCleanupDate = now
        }

        // Clean expired snoozes
        snoozedEvents = snoozedEvents.filter { $0.value > now }

        let decision = Self.decideTrigger(
            now: now,
            events: calendarService.events,
            leadTime: triggerLeadTime,
            shownEventIDs: shownEventIDs,
            snoozedEvents: snoozedEvents
        )

        if case let .trigger(event, secondsRemaining) = decision {
            triggerCountdown(for: event, secondsRemaining: secondsRemaining, isTest: false)
        }
    }

    // MARK: - Trigger Decision (pure, testable)

    enum TriggerDecision: Equatable {
        case none
        case trigger(event: MeetingEvent, secondsRemaining: Int)
    }

    /// Pure decision over current time and known events: whether to start a
    /// countdown, and with how many seconds remaining. No side effects.
    nonisolated static func decideTrigger(
        now: Date,
        events: [MeetingEvent],
        leadTime: TimeInterval,
        shownEventIDs: Set<String>,
        snoozedEvents: [String: Date]
    ) -> TriggerDecision {
        for event in events {
            let timeUntil = event.startDate.timeIntervalSince(now)

            if shownEventIDs.contains(event.id) { continue }

            if let snoozeUntil = snoozedEvents[event.id], now < snoozeUntil {
                continue
            }

            // Trigger when within lead time window
            if timeUntil > 0 && timeUntil <= leadTime {
                return .trigger(event: event, secondsRemaining: Int(ceil(timeUntil)))
            }
        }

        return .none
    }

    /// Whether the overlay should auto-dismiss once the countdown reaches zero.
    /// Always true — real meetings must clear themselves, not just the test preview.
    nonisolated static func shouldAutoDismissAtGO(isTest: Bool) -> Bool {
        true
    }

    /// How long the "GO" overlay lingers before auto-dismissing. Real meetings
    /// keep it up long enough to click Join; the test preview clears quickly.
    nonisolated static func autoDismissDelay(isTest: Bool) -> TimeInterval {
        isTest ? 2 : 15
    }

    private func triggerCountdown(for event: MeetingEvent, secondsRemaining: Int, isTest: Bool) {
        activeCountdownIsTest = isTest
        shownEventIDs.insert(event.id)
        activeOverlayEvent = event
        countdownSeconds = secondsRemaining

        if audioManager.countdownSoundEnabled, secondsRemaining > 0 {
            audioManager.play(countdownSecondsRemaining: secondsRemaining)
        }

        // Only show overlay if enabled
        shouldShowOverlay = overlayEnabled

        // Start countdown timer
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledOnMainRunLoop(interval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.countdownSeconds > 0 {
                    self.countdownSeconds -= 1
                }
                if self.countdownSeconds <= 0, Self.shouldAutoDismissAtGO(isTest: self.activeCountdownIsTest) {
                    self.scheduleAutoDismissIfNeeded()
                }
            }
        }
    }

    private func scheduleAutoDismissIfNeeded() {
        guard autoDismissTimer == nil else { return }

        let delay = Self.autoDismissDelay(isTest: activeCountdownIsTest)
        autoDismissTimer = Timer.scheduledOnMainRunLoop(interval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.dismiss()
            }
        }
    }
}
