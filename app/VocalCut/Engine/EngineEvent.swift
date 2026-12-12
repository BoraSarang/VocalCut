import Foundation

// MARK: - NDJSON events emitted by engine/run.py

struct RawEngineEvent: Decodable {
    var type: String
    var file: String?
    var index: Int?
    var total: Int?
    var stage: String?
    var pct: Double?
    var eta: Int?
    var message: String?
    var cancelled: Bool?
    var out: String?
    var stems: [String: String]?
    var elapsed: Double?
    var ok: Int?
    var failed: Int?
}

enum EngineEvent: Equatable {
    case start(file: String, index: Int, total: Int)
    case progress(file: String, stage: String, pct: Double, eta: Int?)
    case done(file: String, out: String?, stems: [String: String], elapsed: Double)
    case error(file: String, message: String, cancelled: Bool)
    case finished(ok: Int, failed: Int, elapsed: Double)
    case plan(file: String, index: Int, total: Int, stems: [String: String])

    static func decode(line: String) -> EngineEvent? {
        guard let data = line.data(using: .utf8),
              let raw = try? JSONDecoder().decode(RawEngineEvent.self, from: data) else {
            return nil
        }
        switch raw.type {
        case "start":
            return .start(file: raw.file ?? "", index: raw.index ?? 1, total: raw.total ?? 1)
        case "progress":
            return .progress(
                file: raw.file ?? "",
                stage: raw.stage ?? "separating",
                pct: raw.pct ?? 0,
                eta: raw.eta
            )
        case "done":
            return .done(
                file: raw.file ?? "",
                out: raw.out,
                stems: raw.stems ?? [:],
                elapsed: raw.elapsed ?? 0
            )
        case "error":
            return .error(
                file: raw.file ?? "",
                message: raw.message ?? L("error.generic"),
                cancelled: raw.cancelled ?? false
            )
        case "finished":
            return .finished(ok: raw.ok ?? 0, failed: raw.failed ?? 0, elapsed: raw.elapsed ?? 0)
        case "plan":
            return .plan(
                file: raw.file ?? "",
                index: raw.index ?? 1,
                total: raw.total ?? 1,
                stems: raw.stems ?? [:]
            )
        default:
            return nil
        }
    }
}
