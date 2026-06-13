# Review Scorecard — `Countdown`

**Reviewed:** `2026-06-13` (re-scored after `/goal close-the-gap`)  ·  **Reviewer:** Claude Code (Opus 4.8)

> **Verdict:** _A small, clean, well-organized macOS menu-bar meeting-countdown app. The headline defect — a real meeting's full-screen overlay getting stuck on every monitor — is fixed and now guarded by tests; what remains is minor cleanup and the (cert-gated) signed-app distribution._
>
> **Health: 4/5**  ·  **Action: `quick cleanup`**

---

## Does it work? (evidence, not assertions)

| Check | Result | Evidence |
|---|---|---|
| Builds | ✅ | `swift build -c release` → `Build complete!`; `./scripts/build-app.sh` produces signed `dist/Countdown.app` (arm64) |
| Tests present | yes | **20 tests** (swift-testing) under `Tests/CountdownTests/`, added this session — were **zero** before |
| Tests pass | ✅ | `./scripts/test.sh` → "Test run with 20 tests in 5 suites passed". Covers trigger/auto-dismiss logic, audio "smart timing" math, video-link detection, ticker formatting |
| Runs | ✅ | `open -a Countdown.app` launches into the menu bar (`LSUIElement`); confirmed in the original review |
| Blockers | None blocking. No Xcode in this env → XCTest absent, so the suite uses **swift-testing**; `./scripts/test.sh` wires the framework path automatically (works with Xcode or Command Line Tools). | |

## Top correctness issues (max 3)

1. ✅ **FIXED** *(was high)* `MeetingMonitor.swift` — real meetings' "GO" overlay now auto-dismisses (15s grace so Join still works; test preview stays 2s). Was: stuck on every display forever. Guarded by `AutoDismissTests`.
2. ✅ **FIXED** *(was medium)* `MeetingMonitor.swift` — launching mid-meeting no longer pops a silent, stuck overlay; the catch-up branch (its only effect was this bug) was removed. Guarded by `TriggerDecisionTests.inProgressMeetingOnLaunchDoesNotTrigger`.
3. **[low — open]** `AudioManager.swift:98` — `removeTrack(at:)` doesn't stop a track that's currently previewing; it keeps playing up to ~30s with no UI control (self-heals when its stop timer fires). Out of this pass's scope; small fix is to call `stop()` when removing the playing track.

_Both headline bugs verified fixed by an independent fresh-context bug-hunter: build clean, 20/20 green, timer-race and trigger-window simulations show no regression._

## Overbuilt? (deletions only)

**Verdict:** Right-sized (was *mildly over-engineered*). Dead code removed this session; structure is now proportional to the feature set.

Removed this session:
1. `MeetingEvent.calendarColor` (always `""`, unused) + unused `secondsUntilStart` / `isHappeningSoon`.
2. `StatusItemController.showPopover()` / `openSettingsWindow()` (zero callers).
3. The stray `exports/` directory (~4 MB of icon exports) + added to `.gitignore`.

Remaining (deferred by choice): the bundle-status/diagnostics duplication across `MenuBarView` & `SettingsView` (simplifier #7/#8) — optional, touches UI, excluded from this pass.

## Security flags (if applicable)

- No high/medium findings. Local-only app: no network, secrets, or auth. The only external action is `NSWorkspace.shared.open(url)` on a meeting link, gated to `https://` URLs matching specific video-domain regexes (linear patterns → no ReDoS).

## One-paragraph take

The serious problem is gone. Before this pass, a real meeting hitting zero left a full-screen overlay frozen across every monitor until you clicked it — the app's main feature actively trapping your screen. That now auto-dismisses (with a 15-second window to hit Join), and the "launch while a meeting's already running" variant that used to pop a silent, stuck overlay is gone too. Both are locked in by a brand-new 20-test swift-testing suite (the repo had no tests at all before), and an independent reviewer confirmed the fixes are correct with no regressions. A round of dead code came out, leaving the codebase right-sized. What's left is genuinely minor: a low-severity audio glitch when you delete a clip mid-preview, an optional view-layer de-duplication, and the one piece this environment can't finish — a signed/notarized downloadable `.app`, which needs an Apple Developer ID certificate. As a codebase, it's now in good shape to use and to post.
