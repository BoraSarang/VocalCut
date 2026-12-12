import AppKit
import AVFoundation
import Foundation
import Observation
import UniformTypeIdentifiers

// MARK: - Screens

enum AppScreen: Equatable {
    case queue
    case done
    case preview(UUID)
}

enum EngineStatus {
    case locating
    case ready(EngineLocation)
    case failed(String)

    var location: EngineLocation? {
        if case .ready(let location) = self { return location }
        return nil
    }

    var failureMessage: String? {
        if case .failed(let message) = self { return message }
        return nil
    }
}

struct AlertPayload: Identifiable {
    let id = UUID()
    var title: String
    var message: String
}

// MARK: - App model

@MainActor
@Observable
final class AppModel {
    // Persisted preferences
    var settings: AppSettingsData {
        didSet {
            guard settings != oldValue else { return }
            persist()
            if settings.language != oldValue.language {
                L10n.shared.language = settings.language
            }
        }
    }

    // Session
    var jobs: [Job] = []
    var screen: AppScreen = .queue
    var showSettings = false
    var alert: AlertPayload?
    var status: EngineStatus = .locating
    var isDropTargeted = false
    var sessionStartedAt: Date?
    var sessionEndedAt: Date?
    /// The first drop waits here so the user can set a trim range before the
    /// queue starts. Once started, later drops join the running queue.
    private(set) var queueStarted = false
    /// The job whose trim sheet is open. The queue must not start it until the sheet closes.
    private(set) var trimmingJobID: UUID?

    var canStartQueue: Bool {
        !queueStarted && jobs.contains { $0.state == .waiting }
    }

    private var process: EngineProcess?
    private var activeJobID: UUID?
    private var activeConfig: (preset: Preset, format: AudioFormat, depth: Int)?
    private var pendingResult: JobResult?
    private var pendingError: String?
    private var pendingCancelled = false

    private let defaultsKey = "vocalcut.settings.v2"
    private let legacyDefaultsKey = "vocalcut.settings.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode(AppSettingsData.self, from: data) {
            settings = decoded
        } else if let data = UserDefaults.standard.data(forKey: legacyDefaultsKey),
                  var migrated = try? JSONDecoder().decode(AppSettingsData.self, from: data) {
            // v0.2.0 makes instrumental output opt-in. Keep the user's other
            // choices but apply the new default once during migration.
            migrated.saveInstrumental = false
            settings = migrated
            persist()
        } else {
            settings = .default
        }
        L10n.shared.language = settings.language
        locateEngine()
    }

    // MARK: Engine

    func locateEngine() {
        status = .locating
        switch EngineLocation.locate() {
        case .success(let location):
            status = .ready(location)
        case .failure(let error):
            status = .failed(error.message)
        }
    }

    var engineReady: Bool { status.location != nil }
    var engineVersion: String { "htdemucs 4.1.0" }

    // MARK: Adding files

    func addFiles(_ urls: [URL]) {
        var incoming: [URL] = []
        for url in urls {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { continue }
            if isDirectory.boolValue {
                let enumerator = FileManager.default.enumerator(
                    at: url,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles, .skipsPackageDescendants]
                )
                while let file = enumerator?.nextObject() as? URL {
                    if AudioTypes.isAudio(file) { incoming.append(file) }
                    if incoming.count >= 200 { break }
                }
            } else if AudioTypes.isAudio(url) {
                incoming.append(url)
            }
        }

        guard !incoming.isEmpty else {
            alert = AlertPayload(title: L("error.noFiles.title"), message: L("error.noFiles.body"))
            return
        }

        var duplicates: [String] = []
        var added = 0
        for url in incoming {
            let canonical = url.standardizedFileURL
            if jobs.contains(where: { $0.url.standardizedFileURL == canonical }) {
                duplicates.append(canonical.lastPathComponent)
                continue
            }
            var job = Job(url: canonical)
            job.probe = probe(canonical)
            jobs.append(job)
            added += 1
        }

        if added > 0 {
            screen = .queue
            if sessionStartedAt == nil { sessionStartedAt = Date() }
            sessionEndedAt = nil
            // The first batch waits for `startQueue()`; once the queue has
            // started, newly dropped files join it right away.
            if queueStarted || process != nil {
                pump()
            }
        } else if let first = duplicates.first {
            alert = AlertPayload(
                title: L("error.duplicate.title"),
                message: L("error.duplicate", first)
            )
        }
    }

    func chooseFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.audio, .folder]
        panel.prompt = L("drop.choose")
        panel.message = L("error.noFiles.body")
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            addFiles(panel.urls)
        }
    }

    func probe(_ url: URL) -> AudioProbe? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let format = file.processingFormat
        guard format.sampleRate > 0, format.channelCount > 0 else { return nil }
        let duration = Double(file.length) / format.sampleRate
        return AudioProbe(duration: duration, sampleRate: format.sampleRate, channels: Int(format.channelCount))
    }

    // MARK: Trim

    /// Stores the chosen slice on a waiting job. `nil` means the whole file.
    func setTrim(_ id: UUID, range: TrimRange?) {
        guard let index = jobs.firstIndex(where: { $0.id == id }),
              jobs[index].state == .waiting else { return }
        jobs[index].trimRange = range
    }

    /// Holds a job back while its trim sheet is open.
    func beginTrim(_ id: UUID) {
        trimmingJobID = id
    }

    func endTrim(_ id: UUID) {
        guard trimmingJobID == id else { return }
        trimmingJobID = nil
        if queueStarted { pump() }
    }

    // MARK: Queue control

    func startQueue() {
        guard process == nil else { return }
        queueStarted = true
        pump()
    }

    private func pump() {
        guard queueStarted else {
            finishSessionIfNeeded()
            return
        }
        guard process == nil else { return }
        guard let location = status.location else {
            if jobs.contains(where: { $0.state == .waiting }) {
                alert = AlertPayload(
                    title: L("error.engineMissing.title"),
                    message: status.failureMessage ?? L("error.engineMissing.body")
                )
            }
            finishSessionIfNeeded()
            return
        }
        guard let index = jobs.firstIndex(where: {
            $0.state == .waiting && $0.id != trimmingJobID
        }) else {
            finishSessionIfNeeded()
            return
        }

        let job = jobs[index]
        let config = (preset: settings.preset, format: settings.format, depth: settings.depth)
        let stemLabels = Dictionary(
            uniqueKeysWithValues: settings.engineStems.map { ($0, L("stem.\($0)")) }
        )
        let request = EngineRequest(
            input: job.url,
            outputRoot: settings.resolvedOutputRoot,
            preset: config.preset,
            stems: settings.engineStems,
            format: config.format,
            depth: config.format.hasDepth ? config.depth : 16,
            rate: settings.rate,
            normalize: settings.normalize,
            modelDir: location.modelDir,
            trimStart: job.trimRange?.start,
            trimEnd: job.trimRange?.end,
            stemLabels: stemLabels
        )

        pendingResult = nil
        pendingError = nil
        pendingCancelled = false
        activeConfig = config
        activeJobID = job.id
        jobs[index].state = .running(pct: 0, stage: "starting", eta: nil)

        let engine = EngineProcess(request: request, location: location)
        process = engine
        engine.run(
            onEvent: { [weak self] event in self?.handle(event, for: job.id) },
            onExit: { [weak self] code in self?.handleExit(code, for: job.id) }
        )
    }

    private func handle(_ event: EngineEvent, for jobID: UUID) {
        guard activeJobID == jobID,
              let index = jobs.firstIndex(where: { $0.id == jobID }) else { return }

        switch event {
        case .start:
            jobs[index].state = .running(pct: 0, stage: "starting", eta: nil)

        case let .progress(_, stage, pct, eta):
            let fraction = min(max(pct / 100.0, 0), 1)
            jobs[index].state = .running(pct: fraction, stage: stage, eta: eta)

        case let .done(_, _, stems, elapsed):
            let result = JobResult(
                stems: Self.mapStems(stems),
                elapsed: elapsed,
                preset: activeConfig?.preset ?? settings.preset,
                format: activeConfig?.format ?? settings.format,
                depth: activeConfig?.depth ?? settings.depth
            )
            jobs[index].result = result
            pendingResult = result
            jobs[index].state = .running(pct: 1, stage: "finalizing", eta: 0)

        case let .error(_, message, cancelled):
            pendingError = message
            pendingCancelled = cancelled
            if cancelled { jobs[index].state = .cancelling }

        case let .finished(_, failed, _):
            if failed > 0, pendingError == nil { pendingError = L("error.generic") }

        case .plan:
            break
        }
    }

    private func handleExit(_ code: Int32, for jobID: UUID) {
        guard activeJobID == jobID else { return }
        process = nil
        activeJobID = nil

        let result = pendingResult
        let error = pendingError
        let wasCancelled = pendingCancelled
        pendingResult = nil
        pendingError = nil
        pendingCancelled = false
        activeConfig = nil

        if let index = jobs.firstIndex(where: { $0.id == jobID }) {
            if wasCancelled || code == 130 {
                jobs[index].state = .cancelled
                jobs[index].result = nil
            } else if code == 0, let result {
                jobs[index].state = .done
                jobs[index].result = result
            } else {
                let message = error
                    ?? (code == 0 ? L("error.generic") : L("error.engineExited", Int(code)))
                jobs[index].state = .failed(message)
            }
        }

        pump()
    }

    private func finishSessionIfNeeded() {
        guard process == nil else { return }
        guard !jobs.contains(where: { $0.state == .waiting || $0.state.isRunning }) else { return }
        // Even when every job failed or was cancelled, end the session: DoneView
        // reports `done.none` and keeps the failed rows visible. Otherwise the
        // queue screen would be stuck with no Start button.
        sessionEndedAt = Date()
        queueStarted = false
        screen = .done
        if settings.quitWhenQueueFinishes {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                NSApp.terminate(nil)
            }
        }
    }

    func cancel(_ job: Job) {
        guard let index = jobs.firstIndex(where: { $0.id == job.id }) else { return }
        switch jobs[index].state {
        case .waiting:
            jobs[index].state = .cancelled
        case .running:
            jobs[index].state = .cancelling
            if activeJobID == job.id { process?.cancel() }
        default:
            break
        }
    }

    func remove(_ job: Job) {
        guard let index = jobs.firstIndex(where: { $0.id == job.id }) else { return }
        guard !jobs[index].state.isRunning else { return }
        jobs.remove(at: index)
        if case .preview(let id) = screen, id == job.id { screen = .done }
        if jobs.isEmpty {
            screen = .queue
            sessionStartedAt = nil
            sessionEndedAt = nil
            queueStarted = false
        }
    }

    func clearCompleted() {
        jobs.removeAll { $0.state == .done || $0.state == .cancelled }
        if jobs.isEmpty {
            screen = .queue
            sessionStartedAt = nil
            sessionEndedAt = nil
            queueStarted = false
        }
    }

    func startOver() {
        guard process == nil else { return }
        jobs.removeAll()
        sessionStartedAt = nil
        sessionEndedAt = nil
        queueStarted = false
        screen = .queue
    }

    // MARK: Results & preview

    func job(withID id: UUID) -> Job? {
        jobs.first(where: { $0.id == id })
    }

    func preview(_ job: Job) {
        screen = .preview(job.id)
    }

    func backToResults() {
        screen = .done
    }

    func reveal(_ job: Job) {
        let files = job.result?.stems.values.sorted { $0.path < $1.path } ?? []
        if files.isEmpty {
            if let folder = job.result?.outputFolder {
                NSWorkspace.shared.activateFileViewerSelecting([folder])
            }
        } else {
            NSWorkspace.shared.activateFileViewerSelecting(files)
        }
    }

    func openOutputFolder() {
        let target = lastOutputFolder ?? settings.resolvedOutputRoot
        try? FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        NSWorkspace.shared.open(target)
    }

    func chooseOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = L("settings.choose")
        panel.directoryURL = settings.resolvedOutputRoot
        if panel.runModal() == .OK, let url = panel.url {
            settings.outputRoot = url.path
        }
    }

    // MARK: Derived session info

    var doneJobs: [Job] { jobs.filter { $0.state == .done } }

    var filesWritten: Int {
        doneJobs.reduce(0) { $0 + ($1.result?.stems.count ?? 0) }
    }

    var sessionElapsed: Double {
        doneJobs.reduce(0) { $0 + ($1.result?.elapsed ?? 0) }
    }

    var lastPreset: Preset { doneJobs.last?.result?.preset ?? settings.preset }

    var lastOutputFolder: URL? {
        jobs.reversed().compactMap { $0.result?.outputFolder }.first
    }

    var activeJob: Job? {
        jobs.first(where: { $0.state.isRunning })
    }

    // MARK: Formatting helpers

    var rateText: String {
        if let hz = settings.rate.hz { return Format.rate(hz) }
        return Format.rate(44100)
    }

    var outputDescription: String {
        if settings.format == .aac {
            return L("setup.outputAAC", rateText)
        }
        return L("setup.outputSummary", settings.format.label, settings.depth, rateText)
    }

    var shortOutputPath: String {
        let path = settings.resolvedOutputRoot.path
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    static func mapStems(_ raw: [String: String]) -> [Stem: URL] {
        var mapped: [Stem: URL] = [:]
        for (key, value) in raw {
            guard let stem = Stem(rawValue: key) else { continue }
            mapped[stem] = URL(fileURLWithPath: value)
        }
        return mapped
    }

    // MARK: Persistence

    private func persist() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}
