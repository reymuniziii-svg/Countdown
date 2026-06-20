import AppKit
import AVFoundation
import Combine
import DSWaveformImage
import Foundation

@MainActor
final class AudioManager: ObservableObject {
    @Published var tracks: [AudioTrack] = []
    @Published var selectedTrackIndex: Int = 0
    @Published var isPlaying = false
    @Published private(set) var playingTrackID: UUID?
    @Published var playbackProgress: TimeInterval?

    private var player: AVAudioPlayer?
    private var fadeTimer: Timer?
    private var progressTimer: Timer?
    private var fadeStep = 0

    private static let maxTracks = 3
    private static let fadeInDuration: TimeInterval = 3.0
    private static let fadeInSteps = 30

    var countdownSoundEnabled: Bool {
        get { CountdownPreferences.bool(forKey: CountdownPreferences.countdownSoundEnabled, default: true) }
        set {
            CountdownPreferences.set(newValue, forKey: CountdownPreferences.countdownSoundEnabled)
            objectWillChange.send()
        }
    }

    private var audioDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("Countdown/Audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    var activeTrack: AudioTrack? {
        guard !tracks.isEmpty, selectedTrackIndex < tracks.count else { return nil }
        return tracks[selectedTrackIndex]
    }

    init() {
        loadTracks()
        Task { @MainActor in
            await backfillMissingWaveforms()
        }
    }

    // MARK: - Track Management

    func importTrack() {
        guard tracks.count < Self.maxTracks else { return }

        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.mp3, .wav, .aiff, .audio]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Select an audio clip (up to 30s will play before meetings)"

        guard panel.runModal() == .OK, let sourceURL = panel.url else { return }

        Task {
            await importTrackFromURL(sourceURL)
        }
    }

    func importTrackFromURL(_ sourceURL: URL) async {
        guard tracks.count < Self.maxTracks else { return }

        let asset = AVURLAsset(url: sourceURL)
        let duration: TimeInterval
        do {
            let cmDuration = try await asset.load(.duration)
            duration = CMTimeGetSeconds(cmDuration)
        } catch {
            print("Failed to read audio duration: \(error)")
            return
        }

        guard duration > 0 else { return }

        let fileName = "\(UUID().uuidString).\(sourceURL.pathExtension)"
        let destURL = audioDirectory.appendingPathComponent(fileName)

        do {
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
        } catch {
            print("Failed to copy audio file: \(error)")
            return
        }

        let name = sourceURL.deletingPathExtension().lastPathComponent
        var track = AudioTrack(name: name, fileName: fileName, duration: duration)

        track.waveformSamples = try? await WaveformAnalyzer().samples(
            fromAudioAt: destURL,
            count: AudioTrack.waveformBinCount,
            channelSelection: .merged
        )

        tracks.append(track)

        if tracks.count == 1 {
            selectedTrackIndex = 0
        }

        saveTracks()
    }

    func removeTrack(at index: Int) {
        guard index < tracks.count else { return }

        let track = tracks[index]
        let fileURL = audioDirectory.appendingPathComponent(track.fileName)
        try? FileManager.default.removeItem(at: fileURL)

        tracks.remove(at: index)

        if selectedTrackIndex >= tracks.count {
            selectedTrackIndex = max(0, tracks.count - 1)
        }

        saveTracks()
    }

    func selectTrack(at index: Int) {
        guard index < tracks.count else { return }
        selectedTrackIndex = index
        UserDefaults.standard.set(index, forKey: "selectedTrackIndex")
    }

    // MARK: - Segment Editing

    func updateSegment(at index: Int, start: TimeInterval, end: TimeInterval) {
        guard index < tracks.count else { return }
        let clamped = min(end - start, 30)
        let clampedEnd = start + clamped
        tracks[index].segmentStart = start
        tracks[index].segmentEnd = clampedEnd
        saveTracks()
    }

    // MARK: - Playback

    func play(countdownSecondsRemaining: Int? = nil) {
        guard let track = activeTrack else { return }
        playTrack(track, countdownSecondsRemaining: countdownSecondsRemaining)
    }

    func stop() {
        fadeTimer?.invalidate()
        fadeTimer = nil
        stopTimer?.invalidate()
        stopTimer = nil
        progressTimer?.invalidate()
        progressTimer = nil
        player?.stop()
        player = nil
        isPlaying = false
        playingTrackID = nil
        playbackProgress = nil
    }

    func previewTrack(at index: Int) {
        stop()
        guard index < tracks.count else { return }
        playTrack(tracks[index], countdownSecondsRemaining: nil)
    }

    func isPlayingTrack(at index: Int) -> Bool {
        guard index < tracks.count else { return false }
        return isPlaying && playingTrackID == tracks[index].id
    }

    func seek(to time: TimeInterval) {
        guard let player else { return }
        let clamped = min(max(time, 0), player.duration)
        player.currentTime = clamped
        playbackProgress = clamped
    }

    private var stopTimer: Timer?

    private func playTrack(_ track: AudioTrack, countdownSecondsRemaining: Int?) {
        let fileURL = audioDirectory.appendingPathComponent(track.fileName)
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }

        do {
            let segmentDuration = track.segmentDuration
            let remainingDuration = countdownSecondsRemaining.map {
                min(segmentDuration, max(0, TimeInterval($0)))
            } ?? segmentDuration

            guard remainingDuration > 0 else { return }

            let skippedDuration = max(0, segmentDuration - remainingDuration)
            let playbackStart = min(track.playbackStartOffset + skippedDuration, track.playbackEndOffset)

            player = try AVAudioPlayer(contentsOf: fileURL)
            player?.volume = 0
            player?.prepareToPlay()
            player?.currentTime = playbackStart
            player?.play()
            isPlaying = true
            playingTrackID = track.id
            playbackProgress = playbackStart
            startFadeIn()
            startProgressTimer()

            stopTimer?.invalidate()
            stopTimer = Timer.scheduledOnMainRunLoop(interval: remainingDuration, repeats: false) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.stop()
                }
            }
        } catch {
            print("Audio playback error: \(error)")
        }
    }

    // MARK: - Fade In

    private func startFadeIn() {
        fadeTimer?.invalidate()

        let stepInterval = Self.fadeInDuration / Double(Self.fadeInSteps)
        let volumeStep = Float(1.0) / Float(Self.fadeInSteps)
        fadeStep = 0

        fadeTimer = Timer.scheduledOnMainRunLoop(interval: stepInterval, repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                guard let self, let player = self.player else {
                    timer.invalidate()
                    return
                }

                self.fadeStep += 1
                player.volume = min(1.0, volumeStep * Float(self.fadeStep))

                if self.fadeStep >= Self.fadeInSteps {
                    timer.invalidate()
                    self.fadeTimer = nil
                }
            }
        }
    }

    // MARK: - Progress Timer (~20fps)

    private func startProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledOnMainRunLoop(interval: 1.0 / 20.0, repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                guard let self, let player = self.player, player.isPlaying else {
                    timer.invalidate()
                    return
                }
                self.playbackProgress = player.currentTime
            }
        }
    }

    // MARK: - Waveform Backfill

    private func backfillMissingWaveforms() async {
        var didChange = false
        for index in tracks.indices {
            guard index < tracks.count, tracks[index].waveformSamples == nil else { continue }
            let fileURL = audioDirectory.appendingPathComponent(tracks[index].fileName)
            guard FileManager.default.fileExists(atPath: fileURL.path) else { continue }

            let samples = try? await WaveformAnalyzer().samples(
                fromAudioAt: fileURL,
                count: AudioTrack.waveformBinCount,
                channelSelection: .merged
            )

            // Re-check: user may have deleted the track during the await
            guard index < tracks.count, tracks[index].waveformSamples == nil else { continue }
            if let samples {
                tracks[index].waveformSamples = samples
                didChange = true
            }
        }
        if didChange { saveTracks() }
    }

    // MARK: - Persistence

    private func saveTracks() {
        if let data = try? JSONEncoder().encode(tracks) {
            UserDefaults.standard.set(data, forKey: "audioTracks")
        }
        UserDefaults.standard.set(selectedTrackIndex, forKey: "selectedTrackIndex")
    }

    private func loadTracks() {
        if let data = UserDefaults.standard.data(forKey: "audioTracks"),
           let saved = try? JSONDecoder().decode([AudioTrack].self, from: data) {
            tracks = saved
        }
        selectedTrackIndex = UserDefaults.standard.integer(forKey: "selectedTrackIndex")
        if selectedTrackIndex >= tracks.count {
            selectedTrackIndex = 0
        }
    }
}
