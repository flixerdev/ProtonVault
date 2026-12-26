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
