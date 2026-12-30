import Foundation
import Testing
@testable import BumpCamM

/// Tests of saving and restoring settings.
struct SettingsStoreTests {
    /// Saved settings are read back unchanged.
    @Test func roundTrip() throws {
        let suite = "SettingsStoreTests"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SettingsStore(defaults: defaults)
        #expect(store.load() == AppSettings())
        var settings = AppSettings()
        settings.shape = .stars
        settings.sizeMode = .colorfulness
        settings.sizeDirection = .enlarge
        settings.background = BackgroundColor(red: 0.2, green: 0.4, blue: 0.6)
        store.save(settings)
        #expect(store.load() == settings)
    }

    /// Settings saved before an option existed keep their values.
    @Test func keepsOlderSettings() throws {
        let suite = "SettingsStoreTests.older"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var settings = AppSettings()
        settings.shape = .stars
        settings.columns = 96
        let data = try JSONEncoder().encode(settings)
        var saved = try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any])
        saved["sizeMode"] = nil
        saved["sizeDirection"] = nil
        defaults.set(try JSONSerialization.data(withJSONObject: saved), forKey: "settings")
        #expect(SettingsStore(defaults: defaults).load() == settings)
    }
}
