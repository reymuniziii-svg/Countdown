import EventKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var calendarService: CalendarService
    @ObservedObject var audioManager: AudioManager
    @ObservedObject var meetingMonitor: MeetingMonitor

    var body: some View {
        TabView {
            GeneralSettingsView(
                calendarService: calendarService,
                audioManager: audioManager,
                meetingMonitor: meetingMonitor
            )
                .tabItem {
                    Label("General", systemImage: "gear")
                }

            AudioSettingsView(audioManager: audioManager)
                .tabItem {
                    Label("Audio", systemImage: "speaker.wave.2")
                }

            CalendarSettingsView(calendarService: calendarService)
                .tabItem {
                    Label("Calendars", systemImage: "calendar")
                }
        }
        .frame(width: 450, height: 400)
    }
}

// MARK: - General

struct GeneralSettingsView: View {
    @ObservedObject var calendarService: CalendarService
    @ObservedObject var audioManager: AudioManager
    @ObservedObject var meetingMonitor: MeetingMonitor
    @StateObject private var launchAtLoginManager = LaunchAtLoginManager.shared
    @AppStorage(CountdownPreferences.menuBarFlashEnabled) private var menuBarFlashEnabled = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                settingsCard("Behavior") {
                    settingsToggle(
                        title: "Launch at login",
                        detail: "Start Countdown automatically after you sign in to macOS.",
                        isOn: Binding(
                            get: { launchAtLoginManager.isEnabled },
                            set: { launchAtLoginManager.setEnabled($0) }
                        ),
                        isDisabled: !launchAtLoginManager.canManageLaunchAtLogin
                    )

                    settingsToggle(
                        title: "Full-screen countdown",
                        detail: "Show the full-screen dramatic overlay before meetings.",
                        isOn: Binding(
                            get: { meetingMonitor.overlayEnabled },
                            set: { meetingMonitor.overlayEnabled = $0 }
                        )
                    )

                    settingsToggle(
                        title: "Flash red in menu bar",
                        detail: "Make the menu bar countdown flash red during the last 10 seconds.",
                        isOn: $menuBarFlashEnabled
                    )

                    settingsToggle(
                        title: "Sound effect",
                        detail: "Play your selected soundtrack before meetings.",
                        isOn: Binding(
                            get: { audioManager.countdownSoundEnabled },
                            set: { audioManager.countdownSoundEnabled = $0 }
                        )
                    )
                }

                settingsCard("Preview") {
                    Text("Run a sample countdown named All Hands to test the menu bar, overlay, flashing state, and soundtrack.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Button("Run Test Countdown") {
                        meetingMonitor.startTestCountdown(title: "All Hands")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                }

                settingsCard("Diagnostics") {
                    diagnosticsRow("App Bundle", value: bundleStatusLabel)
                    diagnosticsRow(
                        "Calendar Access",
                        value: calendarService.hasCalendarAccess ? "Granted" : "Needs access"
                    )
                    diagnosticsRow(
                        "Launch at Login",
                        value: launchAtLoginManager.statusDescription
                    )
                    diagnosticsRow(
                        "Sound Effect",
                        value: audioManager.countdownSoundEnabled ? "Enabled" : "Muted"
                    )
                    Text(Bundle.main.bundleURL.path)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .padding(.top, 4)
                }

                if let lastError = launchAtLoginManager.lastError {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(lastError)
                            .font(.caption)
                            .foregroundStyle(.red)

                        if launchAtLoginManager.requiresApproval {
                            Button("Open Login Items Settings") {
                                launchAtLoginManager.openSystemSettings()
                            }
                            .controlSize(.small)
                        }
                    }
                    .padding(.horizontal, 2)
                }
            }
            .padding(20)
        }
    }

    @ViewBuilder
    private func settingsCard<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))

            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
    }

    private func settingsToggle(
        title: String,
        detail: String,
        isOn: Binding<Bool>,
        isDisabled: Bool = false
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))

                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 16)

            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(isDisabled)
        }
    }

    private func diagnosticsRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
        }
        .font(.system(size: 13))
    }

    private var bundleStatusLabel: String {
        let bundlePath = Bundle.main.bundleURL.path
        let userApplicationsPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications", isDirectory: true)
            .path + "/"

        if bundlePath.hasPrefix("/Applications/") || bundlePath.hasPrefix(userApplicationsPath) {
            return "Installed"
        }
        if Bundle.main.bundleURL.pathExtension == "app" {
            return "Bundle"
        }
        return "Development"
    }
}

// MARK: - Audio Settings

struct AudioSettingsView: View {
    @ObservedObject var audioManager: AudioManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Manage Soundtracks")
                    .font(.headline)

                Text("Upload up to 3 audio clips. Drag the highlighted window over the waveform to choose which segment plays before meetings (max 30s). Audio fades in smoothly.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ForEach(Array(audioManager.tracks.enumerated()), id: \.element.id) { index, track in
                    AudioTrackCard(
                        track: track,
                        index: index,
                        isSelected: index == audioManager.selectedTrackIndex,
                        isPlaying: audioManager.isPlayingTrack(at: index),
                        onPreview: {
                            if audioManager.isPlayingTrack(at: index) {
                                audioManager.stop()
                            } else {
                                audioManager.previewTrack(at: index)
                            }
                        },
                        onDelete: { audioManager.removeTrack(at: index) },
                        onSegmentChange: { start, end in
                            audioManager.updateSegment(at: index, start: start, end: end)
                        },
                        playbackProgress: audioManager.isPlayingTrack(at: index) ? audioManager.playbackProgress : nil,
                        onSeek: audioManager.isPlayingTrack(at: index) ? { time in audioManager.seek(to: time) } : nil
                    )
                }

                if audioManager.tracks.count < 3 {
                    Button("Add Audio Clip...") {
                        audioManager.importTrack()
                    }
                }

                Spacer()
            }
            .padding()
        }
    }
}

// MARK: - Audio Track Card with Waveform Trim

struct AudioTrackCard: View {
    let track: AudioTrack
    let index: Int
    let isSelected: Bool
    let isPlaying: Bool
    let onPreview: () -> Void
    let onDelete: () -> Void
    let onSegmentChange: (TimeInterval, TimeInterval) -> Void
    var playbackProgress: TimeInterval?
    var onSeek: ((TimeInterval) -> Void)?

    @State private var segStart: Double = 0
    @State private var segEnd: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header row
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.name)
                        .font(.system(size: 13, weight: .medium))

                    HStack(spacing: 8) {
                        Text("Full clip: \(formatTime(track.duration))")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        let selLen = segEnd - segStart
                        let atCap = selLen >= 29.9
                        Text(atCap ? "\(formatTime(selLen)) selected · max" : "\(formatTime(selLen)) selected")
                            .font(.caption)
                            .foregroundColor(atCap ? .orange : .accentColor)
                    }
                }

                Spacer()

                Button(action: onPreview) {
                    Image(systemName: isPlaying ? "stop.circle" : "play.circle")
                }
                .buttonStyle(.borderless)
                .help("Preview selected segment")

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
            }

            WaveformTrimControl(
                samples: track.waveformSamples,
                duration: track.duration,
                segStart: $segStart,
                segEnd: $segEnd,
                playbackProgress: playbackProgress,
                onCommit: { onSegmentChange(segStart, segEnd) },
                onSeek: onSeek
            )
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.accentColor.opacity(0.08) : Color.secondary.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.accentColor.opacity(0.3) : Color.clear, lineWidth: 1)
        )
        .onAppear {
            segStart = track.segmentStart
            segEnd = track.segmentEnd
        }
    }

    func formatTime(_ seconds: TimeInterval) -> String {
        let s = Int(max(0, seconds))
        let min = s / 60
        let sec = s % 60
        if min > 0 {
            return String(format: "%d:%02d", min, sec)
        }
        return "\(sec)s"
    }
}

// MARK: - Waveform Trim Control

struct WaveformTrimControl: View {
    let samples: [Float]?
    let duration: TimeInterval

    @Binding var segStart: TimeInterval
    @Binding var segEnd: TimeInterval

    var playbackProgress: TimeInterval?
    var onCommit: () -> Void
    var onSeek: ((TimeInterval) -> Void)?

    // Drag state for window-move gesture
    @State private var windowDragOriginStart: TimeInterval?
    @State private var windowDragOriginEnd: TimeInterval?

    private let controlHeight: CGFloat = 56
    private let handleWidth: CGFloat = 4
    private let handleGrabZone: CGFloat = 24

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width

            ZStack(alignment: .leading) {
                // Waveform canvas
                WaveformCanvas(
                    samples: samples,
                    duration: duration,
                    segStart: segStart,
                    segEnd: segEnd,
                    width: width,
                    height: controlHeight
                )

                // Dim outside selection
                if duration > 0 {
                    let startX = CGFloat(segStart / duration) * width
                    let endX = CGFloat(segEnd / duration) * width
                    let startOffset = min(max(startX - handleGrabZone / 2, 0), width - handleGrabZone)
                    let endOffset   = min(max(endX   - handleGrabZone / 2, 0), width - handleGrabZone)

                    // Left dim
                    Rectangle()
                        .fill(Color.black.opacity(0.45))
                        .frame(width: max(0, startX), height: controlHeight)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .allowsHitTesting(false)

                    // Right dim
                    Rectangle()
                        .fill(Color.black.opacity(0.45))
                        .frame(width: max(0, width - endX), height: controlHeight)
                        .offset(x: endX)
                        .allowsHitTesting(false)

                    // Selection border
                    Rectangle()
                        .stroke(Color.accentColor, lineWidth: 1.5)
                        .frame(width: max(0, endX - startX), height: controlHeight)
                        .offset(x: startX)
                        .allowsHitTesting(false)

                    // Window drag (interior of selection, between handles)
                    Color.clear
                        .frame(width: max(0, endX - startX - handleGrabZone * 2), height: controlHeight)
                        .offset(x: startX + handleGrabZone)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 2)
                                .onChanged { value in
                                    if windowDragOriginStart == nil {
                                        windowDragOriginStart = segStart
                                        windowDragOriginEnd = segEnd
                                    }
                                    let deltaFrac = Double(value.translation.width / width)
                                    let deltaSec = deltaFrac * duration
                                    let origin = windowDragOriginStart ?? segStart
                                    let originEnd = windowDragOriginEnd ?? segEnd
                                    let (ns, ne) = shiftWindow(start: origin, end: originEnd, by: deltaSec, duration: duration)
                                    segStart = ns
                                    segEnd = ne
                                }
                                .onEnded { _ in
                                    windowDragOriginStart = nil
                                    windowDragOriginEnd = nil
                                    onCommit()
                                }
                        )

                    // Start handle
                    Color.clear
                        .frame(width: handleGrabZone, height: controlHeight)
                        .overlay(
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.accentColor)
                                .frame(width: handleWidth, height: controlHeight)
                        )
                        .contentShape(Rectangle())
                        .offset(x: startOffset)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let frac = Double(min(max(value.location.x + startOffset, 0), width) / width)
                                    let newTime = frac * duration
                                    let (ns, ne) = clampHandles(start: newTime, end: segEnd, duration: duration, minSep: min(1, duration))
                                    segStart = ns
                                    segEnd = ne
                                }
                                .onEnded { _ in onCommit() }
                        )

                    // End handle
                    Color.clear
                        .frame(width: handleGrabZone, height: controlHeight)
                        .overlay(
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.accentColor)
                                .frame(width: handleWidth, height: controlHeight)
                        )
                        .contentShape(Rectangle())
                        .offset(x: endOffset)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let frac = Double(min(max(value.location.x + endOffset, 0), width) / width)
                                    let newTime = frac * duration
                                    let (ns, ne) = clampHandles(start: segStart, end: newTime, duration: duration, minSep: min(1, duration))
                                    segStart = ns
                                    segEnd = ne
                                }
                                .onEnded { _ in onCommit() }
                        )

                    // Seek tap on background (lowest priority)
                    Color.clear
                        .frame(width: width, height: controlHeight)
                        .contentShape(Rectangle())
                        .onTapGesture { location in
                            guard let onSeek else { return }
                            let frac = Double(location.x / width)
                            let target = frac * duration
                            onSeek(clampSeek(target: target, segStart: segStart, segEnd: segEnd))
                        }
                        .allowsHitTesting(onSeek != nil)
                        .zIndex(-1)

                    // Playhead
                    if let progress = playbackProgress {
                        let px = CGFloat(progress / duration) * width
                        Rectangle()
                            .fill(Color.white.opacity(0.9))
                            .frame(width: 1.5, height: controlHeight)
                            .offset(x: px - 0.75)
                            .allowsHitTesting(false)
                    }

                    // "GO ▾" marker at end handle
                    VStack(spacing: 1) {
                        Text("GO ▾")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.accentColor)
                    }
                    .offset(x: endX - 14, y: -14)
                    .allowsHitTesting(false)
                }
            }
            .frame(height: controlHeight)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .frame(height: controlHeight + 4) // small extra for GO marker bleed
    }
}

// MARK: - Waveform Canvas

private struct WaveformCanvas: View {
    let samples: [Float]?
    let duration: TimeInterval
    let segStart: TimeInterval
    let segEnd: TimeInterval
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        if let samples, !samples.isEmpty, duration > 0 {
            Canvas { context, size in
                let count = samples.count
                let barW: CGFloat = max(1, size.width / CGFloat(count))
                let midY = size.height / 2
                let startFrac = segStart / duration
                let endFrac = segEnd / duration

                for i in 0..<count {
                    let frac = Double(i) / Double(count)
                    let amp = CGFloat(samples[i])
                    let barH = max(2, amp * (size.height * 0.9))
                    let x = CGFloat(i) * barW
                    let rect = CGRect(x: x, y: midY - barH / 2, width: max(1, barW - 0.5), height: barH)
                    let path = Path(roundedRect: rect, cornerRadius: barW / 2)

                    let inside = frac >= startFrac && frac < endFrac
                    context.fill(path, with: .color(inside
                        ? Color.accentColor.opacity(0.85)
                        : Color.secondary.opacity(0.35)))
                }
            }
            .frame(width: width, height: height)
            .background(Color.black.opacity(0.3))
        } else {
            ZStack {
                Color.black.opacity(0.3)
                // Flat baseline
                Rectangle()
                    .fill(Color.secondary.opacity(0.25))
                    .frame(height: 2)
                if samples == nil {
                    HStack(spacing: 6) {
                        ProgressView().scaleEffect(0.5)
                        Text("Analyzing…")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: width, height: height)
        }
    }
}

// MARK: - Calendar Settings

struct CalendarSettingsView: View {
    @ObservedObject var calendarService: CalendarService
    @State private var enabledIDs: Set<String> = Set(
        UserDefaults.standard.stringArray(forKey: "enabledCalendarIDs") ?? []
    )

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Select which calendars to monitor")
                .font(.headline)

            Text("Leave all unchecked to monitor all calendars.")
                .font(.caption)
                .foregroundStyle(.secondary)

            if !calendarService.hasCalendarAccess {
                accessRequiredState
            } else if calendarService.availableCalendars.isEmpty {
                emptyCalendarsState
            } else {
                List {
                    ForEach(calendarService.availableCalendars, id: \.calendarIdentifier) { cal in
                        Toggle(isOn: Binding(
                            get: { enabledIDs.contains(cal.calendarIdentifier) },
                            set: { isOn in
                                if isOn {
                                    enabledIDs.insert(cal.calendarIdentifier)
                                } else {
                                    enabledIDs.remove(cal.calendarIdentifier)
                                }
                                UserDefaults.standard.set(Array(enabledIDs), forKey: "enabledCalendarIDs")
                                calendarService.fetchEvents()
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(cal.title)
                                Text(cal.source.title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .padding()
        .onAppear {
            calendarService.refreshState()
        }
    }

    private var accessRequiredState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Calendar access is required", systemImage: "calendar.badge.exclamationmark")
                .font(.headline)

            Text("Allow access and reopen this tab to load your available calendars.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("Request Access") {
                Task {
                    await calendarService.requestAccess()
                    calendarService.refreshState()
                }
            }
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var emptyCalendarsState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("No calendars found yet", systemImage: "tray")
                .font(.headline)

            Text("Countdown only sees calendars that are already available in Apple Calendar on this Mac.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("Refresh Calendars") {
                calendarService.refreshState()
            }
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
