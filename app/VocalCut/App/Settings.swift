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
