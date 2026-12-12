import Foundation

// MARK: - Request

struct EngineRequest {
    var input: URL
    var outputRoot: URL
    var preset: Preset
    var stems: [String]
    var format: AudioFormat
    var depth: Int
    var rate: SampleRate
    var normalize: Bool
    var modelDir: URL
    var bundledModels: URL?
    var trimStart: Double?
    var trimEnd: Double?
    var stemLabels: [String: String] = [:]

    func arguments(script: URL) -> [String] {
        var args: [String] = [
            script.path,
            input.path,
            "--out", outputRoot.path,
            "--preset", preset.rawValue,
            "--stems", stems.joined(separator: ","),
            "--format", format.rawValue,
            "--depth", String(depth),
            "--rate", rate.engineValue,
            "--model-dir", modelDir.path
        ]
        let labels = stems
            .map { "\($0)=\(stemLabels[$0] ?? $0)" }
            .joined(separator: ",")
        args += ["--name-pattern", "{track} ({label})", "--labels", labels]
        if let trimStart { args += ["--start", String(format: "%.3f", trimStart)] }
        if let trimEnd { args += ["--end", String(format: "%.3f", trimEnd)] }
        if let bundledModels { args += ["--bundled-models", bundledModels.path] }
        if !normalize { args.append("--no-normalize") }
        let tmp = FileManager.default
            .homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Caches/VocalCut/tmp", isDirectory: true)
        try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        args += ["--tmp", tmp.path]
        return args
    }
}

// MARK: - Process runner

final class EngineProcess {
    private let request: EngineRequest
    private let location: EngineLocation
    private let process = Process()
    private let stdoutPipe = Pipe()
    private let stderrPipe = Pipe()
    private var logHandle: FileHandle?
    private var didRequestCancel = false
    private var didFinish = false
    private var eventHandler: (@MainActor (EngineEvent) -> Void)?
    private var exitHandler: (@MainActor (Int32) -> Void)?

    private let stateLock = NSLock()
    private var openStreams = 2
    private var exitStatus: Int32?

    private let logLock = NSLock()
    private let stdoutQueue = DispatchQueue(label: "com.borasarang.vocalcut.engine.stdout")
    private let stderrQueue = DispatchQueue(label: "com.borasarang.vocalcut.engine.stderr")

    init(request: EngineRequest, location: EngineLocation) {
        var request = request
        request.bundledModels = location.bundledModels
        self.request = request
        self.location = location
    }

    func run(onEvent: @escaping @MainActor (EngineEvent) -> Void,
             onExit: @escaping @MainActor (Int32) -> Void) {
        eventHandler = onEvent
        exitHandler = onExit

        process.executableURL = location.python
        process.arguments = request.arguments(script: location.script)
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        var env = ProcessInfo.processInfo.environment
        env["PYTHONUNBUFFERED"] = "1"
        env["PYTHONWARNINGS"] = "ignore"
        // 번들 안에 __pycache__를 쓰지 않는다 — 앱 서명 봉인을 깨지 않기 위함.
        env["PYTHONDONTWRITEBYTECODE"] = "1"
        env["HF_HOME"] = location.modelDir.path
        env["HF_HUB_OFFLINE"] = "1"
        // GUI 앱은 터미널의 PATH를 물려받지 않는다. demucs가 mp3/ffmpeg를 찾도록 보강.
        let inherited = env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        var parts = inherited.split(separator: ":").map(String.init)
        for extra in ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"]
        where !parts.contains(extra) {
            parts.insert(extra, at: 0)
        }
        env["PATH"] = parts.joined(separator: ":")
        process.environment = env

        openLog()
        process.terminationHandler = { [weak self] proc in
            self?.processDidExit(proc.terminationStatus)
        }

        do {
            try process.run()
            log("started pid \(process.processIdentifier): \(request.arguments(script: location.script).joined(separator: " "))")
        } catch {
            log("launch failed: \(error.localizedDescription)")
            streamClosed()
            streamClosed()
            processDidExit(-1)
            return
        }

        readLines(from: stdoutPipe, queue: stdoutQueue) { [weak self] line in
            guard let self, let event = EngineEvent.decode(line: line) else { return }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { () -> Void in
                    self.eventHandler?(event)
                }
            }
        } onClose: { [weak self] in
            self?.streamClosed()
        }
        readLines(from: stderrPipe, queue: stderrQueue) { [weak self] line in
            self?.log(line)
        } onClose: { [weak self] in
            self?.streamClosed()
        }
    }

    func cancel() {
        guard !didRequestCancel, process.isRunning else { return }
        didRequestCancel = true
        log("cancel requested (SIGINT)")
        process.interrupt()
        let pid = process.processIdentifier
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self, self.process.isRunning else { return }
            self.log("escalating to SIGKILL")
            kill(pid, SIGKILL)
        }
    }

    var isRunning: Bool { process.isRunning }

    // MARK: Private

    private func readLines(from pipe: Pipe, queue: DispatchQueue,
                           onLine: @escaping (String) -> Void,
                           onClose: @escaping () -> Void) {
        let handle = pipe.fileHandleForReading
        queue.async {
            var buffer = Data()
            while true {
                let chunk: Data?
                do {
                    chunk = try handle.read(upToCount: 64 * 1024)
                } catch {
                    break
                }
                guard let chunk, !chunk.isEmpty else { break }
                buffer.append(chunk)
                while let newline = buffer.firstIndex(of: 0x0A) {
                    let lineData = buffer[..<newline]
                    buffer.removeSubrange(...newline)
                    if let line = String(data: lineData, encoding: .utf8) {
                        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty { onLine(trimmed) }
                    }
                }
            }
            if !buffer.isEmpty, let line = String(data: buffer, encoding: .utf8), !line.isEmpty {
                onLine(line)
            }
            try? handle.close()
            onClose()
        }
    }

    // 종료 통보는 자식 프로세스 종료 + 두 파이프 EOF가 모두 끝난 뒤에만 보낸다.
    // (stdout의 마지막 NDJSON `done` 이벤트가 onExit보다 늦게 도착해 결과를 놓치던 문제)

    private func streamClosed() {
        stateLock.lock()
        openStreams = max(0, openStreams - 1)
        let ready = openStreams == 0 && exitStatus != nil && !didFinish
        stateLock.unlock()
        if ready { deliverExit() }
    }

    private func processDidExit(_ status: Int32) {
        log("exit status \(status)")
        stateLock.lock()
        exitStatus = status
        let ready = openStreams == 0 && !didFinish
        stateLock.unlock()
        if ready { deliverExit() }
    }

    private func deliverExit() {
        stateLock.lock()
        guard !didFinish, openStreams == 0, let status = exitStatus else {
            stateLock.unlock()
            return
        }
        didFinish = true
        stateLock.unlock()
        DispatchQueue.main.async {
            MainActor.assumeIsolated { () -> Void in
                self.exitHandler?(status)
            }
        }
    }

    private func openLog() {
        let logs = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/VocalCut", isDirectory: true)
        try? FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        let url = logs.appendingPathComponent("engine.log")
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
        logHandle = try? FileHandle(forWritingTo: url)
        logHandle?.seekToEndOfFile()
        log("— \(ISO8601DateFormatter().string(from: Date())) —")
    }

    private func log(_ line: String) {
        logLock.lock()
        defer { logLock.unlock() }
        guard let handle = logHandle else { return }
        let text = line + "\n"
        if let data = text.data(using: .utf8) {
            try? handle.write(contentsOf: data)
        }
    }
}
