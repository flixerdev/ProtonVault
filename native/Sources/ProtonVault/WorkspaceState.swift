import Foundation

struct WorkspaceEvent: Codable, Identifiable {
    var id = UUID()
    let title: String
    let date: Date
}
enum WorkspaceState {
    static func favorites(_ storage: String) -> Set<String> {
        Set(storage.split(separator: ",").map(String.init))
    }
    static func toggle(_ id: String, in storage: String) -> String {
        var ids = favorites(storage)
        if ids.contains(id) { ids.remove(id) } else { ids.insert(id) }
        return ids.sorted().joined(separator: ",")
    }
    static func events(_ storage: String) -> [WorkspaceEvent] {
        (try? JSONDecoder().decode([WorkspaceEvent].self, from: Data(storage.utf8))) ?? []
    }
    static func record(_ title: String, in storage: String) -> String {
        let next = Array(([WorkspaceEvent(title: String(title.prefix(250)), date: Date())] + events(storage)).prefix(100))
        return (try? JSONEncoder().encode(next)).flatMap { String(data: $0, encoding: .utf8) } ?? storage
    }
    static func decodeImport(_ data: Data) throws -> [Preset] {
        guard data.count <= 16 * 1024 * 1024 else { throw VaultFailure(message: "Import exceeds 16 MB.") }
        if let one = try? JSONDecoder().decode(Preset.self, from: data) {
            try Vault.validatePreset(one)
            return [one]
        }
        let values = try Vault.decodePresets(data)
        guard !values.isEmpty else { throw VaultFailure(message: "No presets in this backup.") }
        return values
    }
    static func merge(_ existing: [Preset], incoming: [Preset]) -> [Preset] {
        existing + incoming.map { value in
            var copy = value
            copy.id = UUID()
            return copy
        }
    }
}

enum WorkspaceDestination: String, CaseIterable, Identifiable {
    case overview = "home", presets = "all-presets", community, integration = "plugin", activity, favorites, settings
    var id: String { rawValue }
    static let workspace: [Self] = [.overview, .presets, .community, .integration, .activity]
    var title: String {
        switch self {
        case .overview: return "Overview"
        case .presets: return "All Presets"
        case .community: return "Community Presets"
        case .integration: return "Integration"
        case .activity: return "Activity"
        case .favorites: return "Favorites"
        case .settings: return "Settings"
        }
    }
    var icon: String {
        switch self {
        case .overview: return "house"
        case .presets: return "square.stack.3d.up"
        case .community: return "globe"
        case .integration: return "puzzlepiece.extension"
        case .activity: return "clock"
        case .favorites: return "star"
        case .settings: return "gearshape"
        }
    }
}

enum ApplyToolState: Equatable {
    case noAccount, noRunner, steamOpen, checking, unavailable, applied, optionsChanged, defaultsChanged, ready
    static func resolve(account: Bool, runner: String, running: Bool, loading: Bool, failed: Bool, current: String?, optionsMatch: Bool = true, defaultsMatch: Bool = true) -> Self {
        if !account { return .noAccount }
        if runner.isEmpty { return .noRunner }
        if loading { return .checking }
        if failed || current == nil { return .unavailable }
        if current != runner { return running ? .steamOpen : .ready }
        if !optionsMatch { return .optionsChanged }
        if !defaultsMatch { return .defaultsChanged }
        return .applied
    }
    var title: String {
        switch self {
        case .noAccount: return "Select account"
        case .noRunner: return "Choose runner"
        case .steamOpen: return "Quit Steam to apply"
        case .checking: return "Checking configuration…"
        case .unavailable: return "Configuration unavailable"
        case .applied: return "Already applied"
        case .optionsChanged: return "Copy Launch Options"
        case .defaultsChanged: return "Runner defaults differ"
        case .ready: return "Apply Preset"
        }
    }
}

extension Preset {
    func matchesDefaults(of current: Preset) -> Bool {
        guard let saved = default_snapshot, !saved.isEmpty else { return true }
        let actual = current.default_snapshot ?? [:]
        let explicit = PresetSummary(launch_options).values
        return Set(saved.keys).union(actual.keys).allSatisfy { key in
            explicit[key] != nil || saved[key] == actual[key]
        }
    }
}
