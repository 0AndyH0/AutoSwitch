import Foundation

enum Language: String, Codable, CaseIterable {
    case chinese = "zh"
    case english = "en"

    var label: String {
        switch self {
        case .chinese: return "中文"
        case .english: return "英文"
        }
    }
}

struct InputSource: Equatable, Codable, Identifiable {
    let id: String
    let language: Language

    init(id: String, language: Language) {
        self.id = id
        self.language = language
    }

    // The first BCP 47 tag is the keyboard's intended language. ABC, for
    // example, also lists dozens of other languages it can type.
    init?(id: String, primaryLanguage: String?) {
        let tag = primaryLanguage?.lowercased().prefix { $0 != "-" && $0 != "_" }
        switch id {
        case "com.apple.keylayout.ABC", "com.apple.keylayout.US":
            self.init(id: id, language: .english)
        case _ where id.hasPrefix("com.apple.inputmethod.SCIM.") ||
                     id.hasPrefix("com.apple.inputmethod.TCIM."):
            self.init(id: id, language: .chinese)
        default:
            guard let tag, let language = Language(rawValue: String(tag)) else { return nil }
            self.init(id: id, language: language)
        }
    }
}

struct SourceCatalog: Equatable {
    let sources: [InputSource]

    func preferred(_ language: Language) -> InputSource? {
        let candidates = sources.filter { $0.language == language }
        let defaults = language == .chinese
            ? ["com.apple.inputmethod.SCIM.ITABC"]
            : ["com.apple.keylayout.ABC", "com.apple.keylayout.US"]
        for id in defaults {
            if let match = candidates.first(where: { $0.id == id }) { return match }
        }
        return candidates.first
    }

    func resolve(_ saved: InputSource) -> InputSource? {
        sources.first { $0 == saved } ?? preferred(saved.language)
    }
}

struct AppIdentity: Equatable, Codable, Identifiable {
    let id: String  // bundle identifier, independent of PID and localization
    let name: String
}

struct AppRule: Equatable, Codable, Identifiable {
    var app: AppIdentity
    var source: InputSource
    var locked = false
    var id: String { app.id }
}

struct Preferences: Equatable, Codable {
    var rules: [String: AppRule] = [:]
    var enabled = true
}

struct InputMemory {
    private(set) var preferences: Preferences
    private(set) var active: AppIdentity?
    // Acknowledgements of our own TIS selection must not be learned as user
    // edits, especially when a missing layout fell back to a different one.
    private var observed: InputSource?

    init(preferences: Preferences = Preferences()) {
        self.preferences = preferences
    }

    var sortedRules: [AppRule] {
        preferences.rules.values.sorted { lhs, rhs in
            if lhs.id == active?.id { return rhs.id != active?.id }
            if rhs.id == active?.id { return false }
            let order = lhs.app.name.localizedStandardCompare(rhs.app.name)
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
    }

    // Return a request only for an existing rule. On a first visit, inherit
    // the input source without touching the system's keyboard selection.
    mutating func enter(_ app: AppIdentity?, current: InputSource?) -> InputSource? {
        active = app
        observed = current
        guard preferences.enabled, let app else { return nil }
        if var rule = preferences.rules[app.id] {
            if rule.app != app {
                rule.app = app
                preferences.rules[app.id] = rule
            }
            return rule.source
        }
        if let current {
            preferences.rules[app.id] = AppRule(app: app, source: current)
        }
        return nil
    }

    mutating func didSelect(_ source: InputSource) {
        observed = source
    }

    mutating func inputChanged(to source: InputSource?, in appID: String) {
        guard preferences.enabled, let active, active.id == appID, source != observed else { return }
        observed = source
        guard let source, preferences.rules[appID]?.locked != true else { return }
        preferences.rules[appID] = AppRule(app: active, source: source)
    }

    mutating func choose(_ source: InputSource, for appID: String) -> InputSource? {
        guard var rule = preferences.rules[appID], !rule.locked else { return nil }
        rule.source = source
        preferences.rules[appID] = rule
        return preferences.enabled && active?.id == appID ? source : nil
    }

    mutating func toggleLock(_ appID: String) {
        preferences.rules[appID]?.locked.toggle()
    }

    mutating func forget(_ appID: String) {
        preferences.rules.removeValue(forKey: appID)
    }

    mutating func setEnabled(_ enabled: Bool, current: InputSource?) -> InputSource? {
        preferences.enabled = enabled
        return enter(active, current: current)
    }
}
