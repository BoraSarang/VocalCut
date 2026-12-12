import Foundation

// MARK: - Locating the bundled / development engine

struct EngineLocation {
    var root: URL
    var python: URL
    var script: URL
    var modelDir: URL
    var bundledModels: URL?

    var isBundled: Bool { root.path.contains(".app/Contents/Resources") }

    static func locate() -> Result<EngineLocation, EngineLocatorError> {
        let fm = FileManager.default
        var roots: [URL] = []

        if let resources = Bundle.main.resourceURL {
            roots.append(resources.appendingPathComponent("engine", isDirectory: true))
        }
        if let override = ProcessInfo.processInfo.environment["VOCALCUT_ENGINE_ROOT"], !override.isEmpty {
            roots.append(URL(fileURLWithPath: (override as NSString).expandingTildeInPath, isDirectory: true))
        }
        #if DEBUG
        // 소스 경로 기준으로 저장소 루트의 engine/을 찾는다(폴더 이름이 바뀌어도 동작).
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // Engine
            .deletingLastPathComponent()  // VocalCut
            .deletingLastPathComponent()  // app
            .deletingLastPathComponent()
        roots.append(repoRoot.appendingPathComponent("engine", isDirectory: true))
        #endif

        for root in roots {
            let script = root.appendingPathComponent("run.py")
            guard fm.fileExists(atPath: script.path) else { continue }

            let pythons = [
                root.appendingPathComponent("python/bin/python3"),
                root.appendingPathComponent(".venv/bin/python")
            ]
            guard let python = pythons.first(where: { fm.isExecutableFile(atPath: $0.path) }) else {
                return .failure(.pythonMissing(root))
            }

            let modelDir = resolveModelDir(root: root)
            let bundled = root.appendingPathComponent("models", isDirectory: true)
            let bundledModels = fm.fileExists(atPath: bundled.path) ? bundled : nil
            if !fm.fileExists(atPath: modelDir.path), bundledModels == nil {
                return .failure(.modelMissing(modelDir))
            }
            return .success(EngineLocation(root: root, python: python, script: script,
                                           modelDir: modelDir, bundledModels: bundledModels))
        }
        return .failure(.engineMissing)
    }

    private static func resolveModelDir(root: URL) -> URL {
        if let override = ProcessInfo.processInfo.environment["VOCALCUT_MODEL_DIR"], !override.isEmpty {
            return URL(fileURLWithPath: (override as NSString).expandingTildeInPath, isDirectory: true)
        }
        let appSupport = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/VocalCut/models", isDirectory: true)
        if FileManager.default.fileExists(atPath: appSupport.path) { return appSupport }
        // 번들 모델이 있으면 첫 실행 때 엔진이 이 경로로 복사한다.
        let bundled = root.appendingPathComponent("models", isDirectory: true)
        if FileManager.default.fileExists(atPath: bundled.path) { return appSupport }
        return bundled
    }
}

enum EngineLocatorError: Error, Equatable {
    case engineMissing
    case pythonMissing(URL)
    case modelMissing(URL)

    var message: String {
        switch self {
        case .engineMissing:
            return L("error.engineMissing.body")
        case .pythonMissing(let root):
            return "Python runtime not found in \(root.path)"
        case .modelMissing(let url):
            return L("error.modelMissing", url.path)
        }
    }
}
