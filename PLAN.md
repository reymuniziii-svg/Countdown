# Close-the-Gap Plan — Countdown

Scope is [SPEC.md](SPEC.md). Goal: make the failing must-work tests pass without straying from the spec or re-bloating the app.

## Phase 1 result — the gap (encoded as tests)

Test harness: **swift-testing**, run with `./scripts/test.sh` (handles the Command Line Tools framework path automatically). **19 tests: 17 pass, 2 fail.** The 2 failures *are* the gap:

| Failing test | SPEC item | Bug |
|---|---|---|
| `AutoDismissTests.realMeetingAutoDismisses` | #3 (headline) | Real meetings never auto-dismiss at GO — overlay stays stuck on every display. |
| `TriggerDecisionTests.inProgressMeetingOnLaunchDoesNotTrigger` | #7 | Launching mid-meeting pops a silent, stuck overlay. |

Already green (confirmed working, no action): audio "smart timing" segment math, video-link detection (all 5 providers + trailing-punctuation + non-matches), ticker time formatting, and trigger window / once-per-event dedup / snooze / earliest-event selection.

## Fixes (ordered by importance)

### A1 — Real meetings auto-dismiss at GO  *(SPEC #3, headline)* · file: `Countdown/Services/MeetingMonitor.swift`
- `shouldAutoDismissAtGO(isTest:)` → return `true` for all events (remove the test-only gate).
- Add `autoDismissDelay(isTest:) -> TimeInterval` (test preview stays quick ~2s; real meetings get a ~15s grace so the user can still click **Join**); rename `scheduleTestAutoDismissIfNeeded` → `scheduleAutoDismissIfNeeded` and use the delay.
- **Done =** `realMeetingAutoDismisses` passes + a new delay test (real ≥ 10s, test == 2s) passes.

### A2 — No silent stuck overlay on launch mid-meeting  *(SPEC #7)* · file: `Countdown/Services/MeetingMonitor.swift`
- **Delete** the catch-up branch in `decideTrigger` (the `timeUntil <= 0 && timeUntil > -60` block). For a continuously-running app the lead window is always sampled every 1s, so this branch only ever produces the buggy launch-mid-meeting pop.
- **Done =** `inProgressMeetingOnLaunchDoesNotTrigger` passes; all other `TriggerDecision` tests stay green.

*(A1 + A2 share `MeetingMonitor.swift` → one workstream, done serially.)*

### B — Delete dead code  *(simplifier findings; serves "polished enough to post")*
Pure removals, verified for zero references first. Each in a disjoint file:
- **B1** `Countdown/Models/MeetingEvent.swift` — remove `calendarColor` (always `""`, unused) and drop it from both initializers; remove unused `secondsUntilStart` and `isHappeningSoon`.
- **B2** `Countdown/App/StatusItemController.swift` — remove unused `showPopover()` / `openSettingsWindow()` (zero callers).
- **B3** `exports/` — delete the stray ~4 MB icon-export directory; add it to `.gitignore`.
- **Done =** `swift build` green and all tests stay green (no behavior change).

## Parallel-safe partition
- **A** = `MeetingMonitor.swift` (A1+A2, serial within A) · **B1** = `MeetingEvent.swift` · **B2** = `StatusItemController.swift` · **B3** = `exports/` + `.gitignore`.
- A / B1 / B2 / B3 touch disjoint files → parallel-safe. But the total work is small, so it runs **serially in this one session** — per the playbook, coordination would cost more than the work. **No agent teams, worktrees, or workflows.**

## Explicitly out of scope
- **Downloadable signed/notarized `.app` (SPEC #12)** — needs an Apple Developer ID certificate not available in this environment; can't be produced here. Stays open, tracked separately.
- **Overlay-on-all-monitors (#1), calendar permission → events (#5), launch-at-login (#11)** — not unit-testable without GUI / system / credentials; verified by build + manual run. The review found them sound — no change.
- **View-layer duplication collapse** (simplifier #7/#8: bundle-status & diagnostics duplicated across `MenuBarView`/`SettingsView`) — **OPTIONAL**; it touches UI and changes the dropdown UX. Excluded unless you ask for it.
- No new features. Nothing beyond SPEC.

## Verification (Phase 4)
- `./scripts/test.sh` → all green.
- `swift build -c release` → app builds.
- Re-run `/repo-review` for a fresh-context check that the gap closed and nothing regressed; final adversarial diff review against SPEC.
