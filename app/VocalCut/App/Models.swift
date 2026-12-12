import Foundation

// MARK: - Enums mirrored by engine/run.py

enum Preset: String, CaseIterable, Identifiable, Codable {
    case fast, standard, high

    var id: String { rawValue }
    var titleKey: String { "preset.\(rawValue)" }
    var shifts: Int {
        switch self {
        case .fast: return 1
        case .standard: return 2
        case .high: return 4
        }
    }
}

enum Stem: String, CaseIterable, Identifiable, Codable {
    case vocals, drums, bass, other, instrumental

    var id: String { rawValue }
    var titleKey: String { "stem.\(rawValue)" }
    var badge: String { rawValue.uppercased() }
    var isSelectable: Bool { self != .instrumental }
}

enum AudioFormat: String, CaseIterable, Identifiable, Codable {
    case wav, flac, alac, aac

    var id: String { rawValue }
    var label: String { rawValue.uppercased() }
    var fileExtension: String {
        switch self {
        case .wav: return "wav"
        case .flac: return "flac"
        case .alac, .aac: return "m4a"
        }
    }
    /// AAC is lossy and always 256 kbps; bit depth only matters for the masters.
    var hasDepth: Bool { self != .aac }
}

enum SampleRate: String, CaseIterable, Identifiable, Codable {
    case source, r44100, r48000, r96000

    var id: String { rawValue }

    var engineValue: String {
        switch self {
        case .source: return "source"
        case .r44100: return "44100"
        case .r48000: return "48000"
        case .r96000: return "96000"
        }
    }

    var hz: Double? {
        switch self {
        case .source: return nil
        case .r44100: return 44100
        case .r48000: return 48000
        case .r96000: return 96000
        }
    }

    var labelKey: String {
        switch self {
        case .source: return "rate.source"
        case .r44100: return "rate.44100"
        case .r48000: return "rate.48000"
        case .r96000: return "rate.96000"
        }
    }
}

// MARK: - Settings

struct AppSettingsData: Codable, Equatable {
    var preset: Preset = .standard
    var stems: Set<Stem> = [.vocals]
    var format: AudioFormat = .wav
    var depth: Int = 16
    var rate: SampleRate = .source
    var normalize: Bool = true
    /// Instrumental output is opt-in. Most runs only need the vocal stem, and
    /// writing both doubles disk use and separation bookkeeping.
    var saveInstrumental: Bool = false
    var outputRoot: String = AppSettingsData.defaultOutputRoot.path
    var language: AppLanguage = .system
    var quitWhenQueueFinishes: Bool = false

    static let defaultOutputRoot = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Music/VocalCut", isDirectory: true)

    static let `default` = AppSettingsData()

    /// Stems actually requested from the engine: at least one 4-stem source.
    var engineStems: [String] {
        var list = Stem.allCases
            .filter { $0.isSelectable && stems.contains($0) }
            .map(\.rawValue)
        if list.isEmpty { list = [Stem.vocals.rawValue] }
        if saveInstrumental { list.append(Stem.instrumental.rawValue) }
        return list
    }

    var resolvedOutputRoot: URL {
        URL(fileURLWithPath: (outputRoot as NSString).expandingTildeInPath, isDirectory: true)
    }
}

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case system, en, ko

    var id: String { rawValue }
    var titleKey: String { "language.\(rawValue)" }

    static var systemCode: String {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.lowercased().hasPrefix("ko") ? "ko" : "en"
    }

    var code: String {
        switch self {
        case .system: return AppLanguage.systemCode
        case .en: return "en"
        case .ko: return "ko"
        }
    }
}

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
    var sizeLabel: String {
        let bytes = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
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
