import Foundation

/// Reads and writes `AppSettingsData` in `UserDefaults`.
///
/// Kept apart from `AppModel` so the persistence and v1→v2 migration rules can
/// be read (and eventually tested) without a running app model.
enum SettingsStore {
    private static let currentKey = "vocalcut.settings.v2"
    private static let legacyKey = "vocalcut.settings.v1"

    /// Loads saved settings, migrating the v0.1 layout once.
    ///
    /// v0.2.0 made instrumental output opt-in. The migration keeps the user's
    /// other choices but applies the new default, then rewrites the store so the
    /// fix-up runs only once.
    static func load() -> AppSettingsData {
        if let data = UserDefaults.standard.data(forKey: currentKey),
           let decoded = try? JSONDecoder().decode(AppSettingsData.self, from: data) {
            return decoded
        }
        if let data = UserDefaults.standard.data(forKey: legacyKey),
           var migrated = try? JSONDecoder().decode(AppSettingsData.self, from: data) {
            migrated.saveInstrumental = false
            save(migrated)
            return migrated
        }
        return .default
    }

    static func save(_ settings: AppSettingsData) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: currentKey)
    }
}
