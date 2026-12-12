import Foundation

// MARK: - Probe

struct AudioProbe: Equatable {
    var duration: Double
    var sampleRate: Double
    var channels: Int

    var durationLabel: String { Format.duration(duration) }

    var channelLabelKey: String {
        switch channels {
        case 1: return "audio.mono"
        case 2: return "audio.stereo"
        default: return "audio.channels"
        }
    }

    var rateLabel: String { Format.rate(sampleRate) }
}

// MARK: - Job

enum JobState: Equatable {
    case waiting
    case running(pct: Double, stage: String, eta: Int?)
    case cancelling
    case done
    case failed(String)
    case cancelled

    var isTerminal: Bool {
        switch self {
        case .done, .failed, .cancelled: return true
        default: return false
        }
    }

    var isRunning: Bool {
        if case .running = self { return true }
        if case .cancelling = self { return true }
        return false
    }
}

struct JobResult: Equatable {
    var stems: [Stem: URL]
    var elapsed: Double
    var preset: Preset
    var format: AudioFormat
    var depth: Int

    var primaryFile: URL? { stems[.vocals] ?? stems[Stem.allCases.first { stems[$0] != nil } ?? .vocals] }
    var outputFolder: URL? { primaryFile?.deletingLastPathComponent() }
}

/// A half-open slice of the source track: `start..<end`, in seconds.
struct TrimRange: Equatable {
    var start: Double
    var end: Double

    var length: Double { max(0, end - start) }
    var startLabel: String { Format.position(start) }
    var endLabel: String { Format.position(end) }
    var label: String { "\(startLabel) – \(endLabel)" }
}

struct Job: Identifiable, Equatable {
    let id = UUID()
    var url: URL
    var probe: AudioProbe?
    var state: JobState = .waiting
    var result: JobResult?
    var trimRange: TrimRange?
    var addedAt = Date()

    var fileName: String { url.lastPathComponent }
    var displayName: String { url.deletingPathExtension().lastPathComponent }
    var fileExtension: String { url.pathExtension.uppercased() }
    var sizeLabel: String { Format.fileSize(of: url) }
}

// MARK: - Formatting

enum Format {
    static func duration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "–" }
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func elapsed(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "–" }
        if seconds < 60 { return String(format: "%.1fs", seconds) }
        let total = Int(seconds.rounded())
        if total < 3600 {
            return String(format: "%dm %02ds", total / 60, total % 60)
        }
        return String(format: "%dh %02dm", total / 3600, (total % 3600) / 60)
    }

    static func rate(_ hz: Double) -> String {
        let khz = hz / 1000.0
        if abs(khz.rounded() - khz) < 0.05 {
            return String(format: "%.0f kHz", khz)
        }
        return String(format: "%.1f kHz", khz)
    }

    static func clock(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Timeline position with tenths: `1:23.4`. Used by the trim sheet.
    static func position(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00.0" }
        let tenths = Int((seconds * 10).rounded())
        return String(format: "%d:%04.1f", tenths / 600, Double(tenths % 600) / 10)
    }

    /// Single place for on-disk sizes; missing files read as zero bytes.
    static func fileSize(of url: URL) -> String {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        return bytes(Int64(values?.fileSize ?? 0))
    }

    static func bytes(_ count: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: count, countStyle: .file)
    }
}

// MARK: - Audio file types

enum AudioTypes {
    static let extensions: Set<String> = [
        "mp3", "wav", "wave", "m4a", "aac", "flac", "aiff", "aif", "aifc", "mp4", "caf", "ogg", "opus", "wma"
    ]

    static func isAudio(_ url: URL) -> Bool {
        extensions.contains(url.pathExtension.lowercased())
    }
}
