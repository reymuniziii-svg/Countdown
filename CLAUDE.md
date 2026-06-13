# Review notes for this repository

## About this repo (filled in during Orient)

- **What it does (one paragraph):** Countdown is a macOS menu-bar app that plays a dramatic soundtrack with a full-screen countdown overlay in the final seconds before a calendar meeting starts. It sits in the menu bar showing a live "next meeting in Xm" ticker, reads events from all calendars via EventKit (Apple/Google/Outlook accounts added in System Settings), auto-detects video-call links (Zoom, Meet, Teams, Webex, Slack Huddle), and at T-minus-[clip length] shows a pulsing full-screen countdown on every monitor with audio fading in from silence. The user can Join, Snooze (1 min), or dismiss, and can toggle the countdown and overlay independently, manage up to 3 audio clips, choose which calendars are watched, and launch at login.
- **Stack / language(s):** Swift 5.9, SwiftUI + AppKit, EventKit, AVFoundation. SwiftPM executable target. macOS 13+ (Ventura). No third-party dependencies.
- **Install command:** `git clone … && cd Countdown` (no package manager; toolchain is Xcode 15+ / Swift 5.9)
- **Build command:** `./scripts/build-app.sh` (produces `dist/Countdown.app`); or `swift build` for the raw executable.
- **Test command:** _None — there is no test target in `Package.swift` and no test files._
- **Run command:** `./scripts/install-app.sh` then launch `Countdown.app`; or open `Package.swift` in Xcode and run. Requires Calendar (EventKit) permission at first launch.
- **Riskiest / most complex area:** The meeting-trigger + countdown timing path — `Services/MeetingMonitor.swift`, `App/CommonModeTimer.swift`, and `Services/CalendarService.swift` — where date/time math, EventKit authorization states, the "next meeting" selection, timer threading, and the overlay/audio lifecycle all intersect.
- **Known quirks or gotchas:** GUI menu-bar app, so "runs" means "launches without crashing and shows the status item"; full behavior needs Calendar permission and real upcoming events. README's "Project Structure" section is stale (omits `CommonModeTimer.swift`, `CountdownPreferences.swift`, `SettingsWindowController.swift`, `StatusItemController.swift`).

## Standing review rules (do not edit)

- **Verify by running, not by reading.** "Looks done" is not a signal. Build it, test it, run it, and show the actual output.
- **Evidence over assertion.** Every claim about whether something works must be backed by the command you ran and what it returned. No "this should work."
- **Be deletion-biased on cleanup.** When suggesting improvements, prefer removing code, dependencies, and abstractions over adding them. Do not recommend new layers, patterns, or "best-practice" rewrites unless they delete more than they add.
- **Only flag findings that affect correctness or stated behavior.** Skip style preferences and theoretical edge cases that cannot occur in this code. A finding should be something you'd confidently raise to the author, not noise.
- **Report confidence.** Mark each finding high / medium / low confidence. When in doubt, lower it.
- **Stay in scope.** Review the code that exists. Do not redesign the project.
