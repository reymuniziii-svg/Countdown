import Foundation

struct AudioTrack: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let fileName: String
    let duration: TimeInterval

    /// User-chosen segment start (seconds into the clip)
    var segmentStart: TimeInterval

    /// User-chosen segment end (seconds into the clip)
    var segmentEnd: TimeInterval

    /// Downsampled amplitude bins for waveform rendering; nil until analyzed
    var waveformSamples: [Float]?

    static let waveformBinCount = 400

    /// The playable segment length (capped at 30s)
    var segmentDuration: TimeInterval {
        min(segmentEnd - segmentStart, 30)
    }

    /// Effective countdown duration = segment length
    var countdownDuration: TimeInterval {
        segmentDuration
    }

    /// Playback starts at segmentStart
    var playbackStartOffset: TimeInterval {
        segmentStart
    }

    /// Playback ends at segmentEnd (for stopping)
    var playbackEndOffset: TimeInterval {
        segmentEnd
    }

    init(id: UUID = UUID(), name: String, fileName: String, duration: TimeInterval,
         segmentStart: TimeInterval? = nil, segmentEnd: TimeInterval? = nil,
         waveformSamples: [Float]? = nil) {
        self.id = id
        self.name = name
        self.fileName = fileName
        self.duration = duration
        // Default: last 30s of clip (or full clip if ≤30s)
        self.segmentStart = segmentStart ?? max(0, duration - 30)
        self.segmentEnd = segmentEnd ?? duration
        self.waveformSamples = waveformSamples
    }

    func time(atFraction f: Double) -> TimeInterval {
        duration * min(max(f, 0), 1)
    }

    func fraction(atTime t: TimeInterval) -> Double {
        duration > 0 ? min(max(t / duration, 0), 1) : 0
    }
}

// MARK: - Waveform Trim Geometry Helpers (testable, no view imports)

/// Clamps a seek target to within the selected segment.
func clampSeek(target: TimeInterval, segStart: TimeInterval, segEnd: TimeInterval) -> TimeInterval {
    min(max(target, segStart), segEnd)
}

/// Clamps handle positions with a minimum separation and a 30s cap.
/// Returns adjusted (start, end).
func clampHandles(
    start: TimeInterval, end: TimeInterval,
    duration: TimeInterval,
    minSep: TimeInterval = 1,
    maxSeg: TimeInterval = 30
) -> (TimeInterval, TimeInterval) {
    let s = min(max(start, 0), duration)
    var e = min(max(end, 0), duration)
    let effectiveMin = min(minSep, duration)
    if e - s < effectiveMin { e = min(s + effectiveMin, duration) }
    if e - s > maxSeg { e = s + maxSeg }
    return (s, e)
}

/// Shifts a window by delta while preserving its length, clamped to [0, duration].
func shiftWindow(
    start: TimeInterval, end: TimeInterval,
    by delta: TimeInterval,
    duration: TimeInterval
) -> (TimeInterval, TimeInterval) {
    let len = end - start
    var newStart = start + delta
    var newEnd = end + delta
    if newStart < 0 { newStart = 0; newEnd = len }
    if newEnd > duration { newEnd = duration; newStart = max(0, duration - len) }
    return (newStart, newEnd)
}
