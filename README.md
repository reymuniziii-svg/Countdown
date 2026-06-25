# Countdown

A macOS menu bar app that fires a full-screen countdown and your own soundtrack in the final seconds before a meeting starts, so you actually show up on time.

**[Download the latest DMG](https://github.com/reymuniziii-svg/Countdown/releases/latest)** (Apple Silicon, macOS 13+). No web demo: it is a native menu bar app, so the DMG is the demo.

Inspired by [@rtwlz](https://x.com/rtwlz) and the BBC News theme energy.

## What it does

Countdown sits in your menu bar and ticks down to your next meeting ("Team Sync in 23m"). At T-minus your clip length, a full-screen overlay takes over every display: a large pulsing countdown number, the meeting title and time, and a Join button. Your chosen audio fades in from silence over 3 seconds. Hit Join to open the call, Snooze for a minute, or Escape to dismiss.

## Features

- Live menu bar countdown to your next meeting.
- Up to 3 audio clips (MP3, WAV, M4A, AIFF); pick which one plays.
- Countdown length matches your clip, up to 30 seconds. Clips longer than 30s play their final 30 seconds.
- Audio fades in from silence over the first 3 seconds.
- Full-screen overlay on every connected display, with a Join button wired to the detected video link.
- Reads every calendar via EventKit: iCloud, Google, Outlook, Exchange, any account in System Settings.
- Detects Zoom, Google Meet, Microsoft Teams, Webex, and Slack Huddle links.
- Independent on/off toggles for the app and for the overlay (audio can still play with the overlay off).
- Optional launch at login.

## Stack

- Swift 5.9, Swift Package Manager (executable target, no Xcode project file).
- AppKit and SwiftUI for the menu bar, settings, and overlay windows.
- EventKit for calendars, AVFoundation for audio playback and fade.
- One dependency: [DSWaveformImage](https://github.com/dmrschmidt/DSWaveformImage) 14.5+, for the audio waveform in settings.
- Targets macOS 13 Ventura and later, Apple Silicon (arm64).

## Install

### Download (recommended)

1. Grab the latest `Countdown-x.y.dmg` from the [Releases page](https://github.com/reymuniziii-svg/Countdown/releases/latest).
2. Open the DMG and drag Countdown onto Applications.
3. First launch: the app is not notarized, so macOS blocks it once.
   - Double-click Countdown, see the security warning, click Done.
   - Open System Settings, Privacy & Security, scroll down, click Open Anyway next to the Countdown message, then confirm.
   - It launches into the menu bar and opens normally every time after that.

Apple Silicon only. Requires macOS 13 Ventura or later.

### Build from source

You need the Swift 5.9 toolchain (Xcode 15+ or the matching Command Line Tools; `swift build` is all that runs).

```bash
git clone https://github.com/reymuniziii-svg/Countdown.git
cd Countdown
./scripts/build-app.sh
```

The bundle lands at `dist/Countdown.app`. The script runs `swift build -c release`, generates the icon, and assembles the `.app`.

Install it into Applications:

```bash
./scripts/install-app.sh
```

The installer prefers `/Applications` when writable and otherwise falls back to `~/Applications`. Add `--alias` to drop a Desktop alias.

Run the tests with `./scripts/test.sh` (swift-testing; the script points at the toolchain framework so it works with full Xcode or Command Line Tools alone).

### Open in Xcode

```bash
git clone https://github.com/reymuniziii-svg/Countdown.git
cd Countdown
open Package.swift
```

Xcode opens the Swift package directly. For a reusable bundle, run `./scripts/build-app.sh` afterward.

### Cut a release (maintainer)

Pushing a version tag builds the DMG and publishes a GitHub Release automatically (see `.github/workflows/release.yml`):

```bash
git tag v1.1
git push origin v1.1
```

Build a DMG locally without releasing: `./scripts/make-dmg.sh 1.1` writes `dist/Countdown-1.1.dmg`.

## Quick start

1. Launch Countdown.app; a live countdown appears in the menu bar.
2. Click the menu bar icon and approve the calendar permission prompt.
3. Click the icon, then Add soundtrack, and pick an audio file.
4. The overlay triggers automatically at T-minus your clip length before any meeting that has a video link.

## How it works

```
Menu Bar: "Team Sync in 23m"  <- ticking live
                  |
                  v  (at T-minus clip length)
+-----------------------------------------+
|                                         |
|                 18                      |  <- pulsing countdown
|                                         |
|              Team Sync                  |
|               12:00 PM                  |
|                                         |
|     [ Join Zoom ]  [ Snooze ]  [ x ]    |
+-----------------------------------------+
         + audio fading in from silence
```

## Menu bar dropdown

```
+-----------------------------+
| COUNTDOWN           [ON/OFF]|
| Full-screen overlay [ON/OFF]|
+-----------------------------+
| Next: Team Sync      in 23m |
| 1:1 with Alex          2:00p|
+-----------------------------+
| Soundtrack                  |
|  * BBC News Theme    [20s]  |
|  o Epic Horns        [15s]  |
|  + Add another              |
+-----------------------------+
| Preferences...              |
| Quit Countdown              |
+-----------------------------+
```

## Settings

Open Preferences from the dropdown.

| Tab | What |
|-----|------|
| General | Launch at login |
| Audio | Manage 3 audio slots: preview, delete, replace |
| Calendars | Enable or disable specific calendars |

## Audio behavior

| Clip length | What happens |
|-------------|--------------|
| 30 seconds or less | Plays the full clip. Countdown equals clip length. |
| Over 30 seconds | Seeks to the last 30 seconds. Countdown is 30s. |

Audio always fades in from silence over the first 3 seconds.

## Calendar integration

Countdown uses EventKit, Apple's native calendar framework. It reads events from any account added in System Settings, Internet Accounts: iCloud, Google, Microsoft Outlook and Exchange, Yahoo, any CalDAV provider. No OAuth setup: if it shows up in Apple Calendar, Countdown can see it.

## Project structure

```
Countdown/
  App/
    AppController.swift          Launch-time wiring for services
    AppDelegate.swift            Starts monitoring at launch
    LaunchAtLoginManager.swift   LaunchAgent-based login item
    StatusItemController.swift   Menu bar status item
    SettingsWindowController.swift
    CommonModeTimer.swift        Run-loop-safe countdown ticking
    CountdownPreferences.swift   Persisted settings
  CountdownApp.swift             App entry and menu bar scene
  Models/
    MeetingEvent.swift           EKEvent wrapper
    AudioTrack.swift             Audio clip model
  Services/
    CalendarService.swift        EventKit integration
    MeetingMonitor.swift         Meeting trigger logic
    AudioManager.swift           AVAudioPlayer, fade-in, clip storage
    VideoLinkDetector.swift      Meeting link detection
  Views/
    MenuBarView.swift            Dropdown UI
    OverlayWindow.swift          Multi-monitor NSPanel
    OverlayView.swift            Full-screen countdown
    SettingsView.swift           Preferences window
scripts/
  build-app.sh                   Builds Countdown.app into dist/
  install-app.sh                 Installs the bundle into Applications
  make-dmg.sh                    Packages a DMG
  test.sh                        Runs the swift-testing suite
```

## Credits

- Inspired by [@rtwlz](https://x.com/rtwlz) and the BBC News theme energy.
- Calendar and overlay patterns adapted from [nilBora/meeting-reminder](https://github.com/nilBora/meeting-reminder) (MIT).

## License

MIT. See [LICENSE](LICENSE).
