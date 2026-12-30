import Foundation

struct PreferenceStore {
    private let defaults: UserDefaults
    private let key = "appInputRules.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> Preferences {
        guard let data = defaults.data(forKey: key),
              let settings = try? JSONDecoder().decode(Preferences.self, from: data)
        else { return Preferences() }
        return settings
    }

    func save(_ preferences: Preferences) {
        if let data = try? JSONEncoder().encode(preferences) {
            defaults.set(data, forKey: key)
        }
    }
}
