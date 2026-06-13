# Countdown — Intent Spec

_Captured 2026-06-13 with the author. This is the source of truth for what Countdown is **meant** to be. Where the built code disagrees with this, the code is what to fix — see [SCORECARD.md](SCORECARD.md) for the current gap._

Countdown is a macOS menu-bar app that turns the last seconds before a meeting into a moment: a full-screen pulsing countdown across all monitors with a dramatic soundtrack fading in, climaxing right as the meeting starts.

## Purpose

**Theater first.** The spectacle is the point — the dramatic countdown and soundtrack are the reason it exists. It's a fun product, not a buttoned-up utility. The productivity payoff (you don't join flustered or late) is a welcome side effect, not the mission.

## Who it serves

A **real public release** for macOS users at large — not just a personal tool. A stranger who finds the repo should be able to get it running and have it work for their real meetings. The end state is a downloadable, signed/notarized `.app` a non-developer can run, not only a build-from-source repo.

## Definition of good

All of the following, together:
- **The moment lands** — the countdown + soundtrack hit at exactly the right time and feel dramatic and satisfying.
- **Strangers succeed** — someone follows the instructions, grants calendar access, and it reliably fires for their real meetings without trapping their screen or needing fiddling.
- **Polished enough to post** — clean and reliable enough that sharing it publicly is something to be proud of, not embarrassed by.
- **Downloadable** — ultimately a signed/notarized `.app`, not a build-from-source-only project.

## Must-work behaviors

All four are non-negotiable for v1.

**The moment + clean exit**
- When a meeting is within the lead time (= the active clip's length, capped at 30s), a full-screen pulsing countdown appears on every monitor and the chosen soundtrack fades in from silence, timed so the audio climaxes at the meeting's start.
- After the countdown reaches zero ("GO"), the overlay **always exits cleanly** — on its own and/or by user action. It must **never** get stuck on screen.

**Calendar truth**
- After the user grants calendar permission, it reads events from any macOS calendar account via EventKit (Apple, Google, Outlook, etc.).
- It fires for the right events at the right time — no missed, duplicate, or ghost triggers.

**Join flow**
- It auto-detects the video link (Zoom / Google Meet / Microsoft Teams / Webex / Slack Huddle) from the event.
- **Join** opens the call, **Snooze** delays ~1 minute, **dismiss** closes the overlay.

**The trimmings**
- The menu bar shows a live "next meeting in Xm" ticker.
- The overlay appears on all connected monitors.
- The user can add up to 3 custom audio clips and choose which one plays.
- Launch-at-login can be enabled and actually starts the app at login.

## Out of scope (guardrails against over-building)

- **No other platforms** — macOS-native menu-bar app only. No Windows / Linux / iOS / web.
- **No meeting management** — no RSVPs, rescheduling, note-taking, agendas, or general reminders/notifications. It counts down to meetings; it doesn't manage them.
- **No settings / customization sprawl** — no themes, custom fonts, per-meeting config, or scripting. Keep settings to the existing audio / calendars / launch-at-login tabs.

## Open questions (left undecided — do not guess)

- **Generic / manual countdowns** — deliberately *not* ruled out of scope. Whether Countdown should ever count down to non-meeting events (a manual timer, an arbitrary time) is open. For now it remains meeting-only, and the test "All Hands" preview is just a demo, not a feature.
- **Unlocked constraints** — these are *not* fixed and a rebuild may revisit them, though no change is committed: using third-party dependencies (currently zero), pulling calendar data from sources other than EventKit (e.g. direct Google/Outlook/Slack APIs), and the menu-bar-only form factor (could gain a Dock icon / main window).

## Constraints

- **Hard:** macOS 13 (Ventura) or later is the minimum supported OS. (Enables modern APIs like `SMAppService` for launch-at-login.)
- **Currently true, but explicitly negotiable** (see Open questions): pure Swift + SwiftUI/AppKit/EventKit/AVFoundation with no third-party packages; calendar via EventKit only; background `LSUIElement` menu-bar app with no Dock icon or main window.

## Test checklist

Each item is a plain-English pass/fail check the rebuild should make pass. Items marked **(failing)** are known gaps from the 2026-06-13 review.

- ☐ When a meeting is within the lead time, a full-screen countdown appears on **every** connected monitor.
- ☐ The chosen soundtrack fades in from silence and its climax lands at the meeting's start time.
- ☑ **(fixed)** After hitting zero ("GO"), the overlay goes away without the user having to act, and never stays stuck on screen — for **real** meetings, not just the test preview. _(MeetingMonitor auto-dismiss; guarded by `AutoDismissTests`.)_
- ☐ Join opens the detected call, Snooze delays ~1 minute, and dismiss closes the overlay.
- ☐ After granting calendar permission, real meetings from any macOS calendar account appear.
- ☑ **(test-guarded)** The countdown fires once for the right meeting at the right time — no missed, duplicate, or ghost triggers. _(`TriggerDecisionTests`.)_
- ☑ **(fixed)** Launching the app while a meeting is already in progress does **not** pop a silent, stuck overlay. _(Catch-up branch removed; guarded by `TriggerDecisionTests`.)_
- ☐ For a meeting with a Zoom/Meet/Teams/Webex/Slack link, the link is detected and Join opens it.
- ☐ The menu bar shows a live "next meeting in Xm" ticker that updates over time.
- ☐ Up to 3 custom audio clips can be added and the selected one is the one that plays.
- ☐ Launch-at-login can be enabled and the app actually starts at login.
- ☐ **(open — needs Apple Developer ID cert)** A non-developer can obtain a running app from the published instructions — ideally a downloadable, signed/notarized `.app` rather than build-from-source.
