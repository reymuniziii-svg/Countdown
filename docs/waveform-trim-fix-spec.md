# Spec: Fix the stuck waveform trim handles

**Status:** Proposed
**Area:** `Countdown/Views/SettingsView.swift` — `WaveformTrimControl`
**Severity:** High — the feature is unusable for the common case (clips longer than ~30s)
**Date:** 2026-06-14

---

## Symptom

In Settings → Audio, the waveform trim window cannot be moved with the mouse. The
dimmed selection box and accent border are visible, but the drag handles appear
missing and nothing responds to dragging. Reported as "just stuck."

## Root cause (high confidence)

The start and end handles in `WaveformTrimControl` apply their horizontal position
**twice**. `.offset` is a cumulative render/hit transform, so the two offsets in each
handle's modifier chain compound:

```swift
// Countdown/Views/SettingsView.swift  (start handle, ~line 437)
RoundedRectangle(cornerRadius: 2)
    .fill(Color.accentColor)
    .frame(width: handleWidth, height: controlHeight)
    .offset(x: startX - handleWidth / 2)      // offset #1 — positions the bar
    .frame(width: handleGrabZone, height: controlHeight)
    .offset(x: startX - handleGrabZone / 2)   // offset #2 — positions the grab frame
    .contentShape(Rectangle())
    .gesture(...)
```

The visible accent bar ends up at roughly `2·startX` instead of `startX`. The end
handle has the same defect with `endX`.

Because the default segment is the **last 30s** of the clip
(`AudioTrack.init`: `segmentStart = max(0, duration - 30)`, `segmentEnd = duration`),
for any clip longer than ~30s `startX` is far right and `endX == width`. Doubling
those values pushes **both handle bars off the right edge**, where the control's
`.clipShape(RoundedRectangle(cornerRadius: 6))` clips them away. The user sees the
selection box (rendered with a single, correct offset) but no handles, and no
obvious drag target — hence "stuck."

The gesture hit zones are positioned by offset #2 only, so they sit at roughly the
correct `startX`/`endX` and the onChanged math is already written for a single
offset. The bug is purely the extra `.frame` + `.offset` pair on each handle.

## Verification of cause

- `swift build` succeeds; `./scripts/build-app.sh` produces `dist/Countdown.app`.
- Pure-logic helpers (`clampHandles`, `shiftWindow`, `clampSeek`) are correct and
  covered by `Tests/CountdownTests/WaveformTrimTests.swift`. The defect is entirely
  in view-layer offset composition, not in the geometry helpers.
- Static trace: bar center ≈ `(startX − 12) + (12 + startX − 2) = 2·startX − 2`.
  For a 5-min clip on a ~400pt control, `startX ≈ 0.9·width` → bar at ≈ `1.8·width`
  (off-screen); `endX = width` → end bar at ≈ `2·width` (off-screen).

## Fix

### 1. Single offset per handle (the actual bug)

Compose each handle as a grab frame with the visible bar centered **inside** it via
overlay, and offset the whole thing exactly once. Replace both handle blocks:

```swift
// Start handle
Color.clear
    .frame(width: handleGrabZone, height: controlHeight)
    .overlay(
        RoundedRectangle(cornerRadius: 2)
            .fill(Color.accentColor)
            .frame(width: handleWidth, height: controlHeight)
    )
    .contentShape(Rectangle())
    .offset(x: startX - handleGrabZone / 2)
    .gesture(
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let frac = Double(min(max(value.location.x + startX - handleGrabZone / 2, 0), width) / width)
                let newTime = frac * duration
                let (ns, ne) = clampHandles(start: newTime, end: segEnd, duration: duration, minSep: min(1, duration))
                segStart = ns
                segEnd = ne
            }
            .onEnded { _ in onCommit() }
    )
```

End handle: identical pattern, using `endX` and the end-handle onChanged math.

Because the bar is now centered in the grab frame and the frame is offset once, the
visible bar lands exactly at `startX`/`endX`. The existing onChanged math is
unchanged (it already assumes a single offset), so no gesture-logic changes needed.

### 2. Keep the end handle reachable at the right edge

With the fix, when `endX == width` the grab frame spans `[width − 12, width + 12]`,
so half the grab zone is still past the clip edge. Clamp the handle offsets so the
grab zone stays fully inside `[0, width]`:

```swift
let startOffset = min(max(startX - handleGrabZone / 2, 0), width - handleGrabZone)
let endOffset   = min(max(endX   - handleGrabZone / 2, 0), width - handleGrabZone)
```

Use `startOffset`/`endOffset` for the `.offset` on each handle. Adjust the onChanged
`frac` accordingly (replace the `startX - handleGrabZone/2` term with the clamped
`startOffset`, and likewise for end) so the hit math matches the rendered position.

### 3. Drag affordance (small UX, optional but recommended)

- Add `.onHover` → `NSCursor.resizeLeftRight.push()/pop()` on both handles and the
  interior window-drag zone so it's discoverable that they're draggable.
- Optionally render a faint grab pill (two short vertical lines) centered on each
  handle bar so a handle is visible even when the selection is at the clip edge.

## Out of scope (note, do not fix here)

- `swift test` cannot run under the command-line Swift toolchain: every test file
  fails with `no such module 'Testing'`. The new `WaveformTrimTests` therefore never
  execute outside Xcode. Track separately — either run tests via `xcodebuild test`
  in a scheme, or gate the suite on the Testing module's availability. This does not
  affect the runtime bug above.

## Acceptance criteria

1. Open Settings → Audio with a clip longer than 30s. Both trim handles are visible
   at the left and right edges of the highlighted selection.
2. Dragging the left handle moves `segStart`; dragging the right handle moves
   `segEnd`; the selected-duration label updates live and respects the 1s min / 30s
   max from `clampHandles`.
3. Dragging the interior moves the whole window, preserving length, clamped to
   `[0, duration]` (matches `shiftWindow`).
4. The end handle is grabbable even when the selection ends at the clip's end
   (`endX == width`).
5. On release, the segment persists (`onCommit` → `audioManager.updateSegment`) and
   survives reopening Settings.
6. Verify by running `dist/Countdown.app` and dragging with the mouse — not by
   reading the code (per repo review rules).
