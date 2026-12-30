import Foundation

/// Saves and restores the settings in user defaults.
struct SettingsStore {
    private let defaults: UserDefaults
    private let key = "settings"

    /// Creates a store backed by `defaults`.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The saved settings, or the defaults if none can be read. A setting added since the
    /// settings were saved takes its default, and the others keep their saved values.
    func load() -> AppSettings {
        guard let data = defaults.data(forKey: key),
              let saved = Self.dictionary(from: data),
              let fallback = try? JSONEncoder().encode(AppSettings()),
              let complete = Self.dictionary(from: fallback),
              let merged = try? JSONSerialization.data(
                withJSONObject: complete.merging(saved) { _, new in new }),
              let settings = try? JSONDecoder().decode(AppSettings.self, from: merged) else {
            return AppSettings()
        }
        return settings
    }

    /// The top level of a JSON object, or nil if `data` is not one.
    private static func dictionary(from data: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    /// Writes `settings` to user defaults.
    func save(_ settings: AppSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: key)
    }
}
