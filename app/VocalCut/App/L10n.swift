import Foundation
import Observation

/// Runtime language switch: `en` is the base, `ko` ships alongside it.
/// Views call `L10n.shared.t("key")`; reading `language` inside makes the
/// string re-resolve when the setting changes.
@Observable
final class L10n {
    static let shared = L10n()

    private static let defaultsKey = "vocalcut.language"

    var language: AppLanguage {
        didSet {
            guard language != oldValue else { return }
            UserDefaults.standard.set(language.rawValue, forKey: Self.defaultsKey)
            bundleCache.removeAll()
        }
    }

    private var bundleCache: [String: Bundle] = [:]

    private init() {
        let raw = UserDefaults.standard.string(forKey: Self.defaultsKey) ?? ""
        language = AppLanguage(rawValue: raw) ?? .system
    }

    func t(_ key: String) -> String {
        // Touch the observable property so SwiftUI re-evaluates on switch.
        _ = language
        let code = language.code
        let bundle = bundle(for: code)
        return NSLocalizedString(key, tableName: nil, bundle: bundle, value: key, comment: "")
    }

    func t(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), arguments: arguments)
    }

    private func bundle(for code: String) -> Bundle {
        if let cached = bundleCache[code] { return cached }
        let bundle: Bundle
        if let path = Bundle.main.path(forResource: code, ofType: "lproj"),
           let localized = Bundle(path: path) {
            bundle = localized
        } else {
            bundle = .main
        }
        bundleCache[code] = bundle
        return bundle
    }
}

/// Shorthand used across views.
func L(_ key: String) -> String {
    L10n.shared.t(key)
}

func L(_ key: String, _ arguments: CVarArg...) -> String {
    String(format: L10n.shared.t(key), arguments: arguments)
}
