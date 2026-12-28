import SwiftUI
import AppKit
import Combine

final class VaultMenuRoute: ObservableObject {
    struct Request {
        let destination: String
        var search = false
    }
    @Published var request: Request?
    @Published private(set) var games: [Game] = []
    @Published private(set) var presets: [Preset] = []
    @Published private(set) var failure: String?
    private var observer: AnyCancellable?
    init() {
        reload()
        observer = NotificationCenter.default.publisher(for: .vaultPresetsChanged)
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.reload() }
    }
    func reload() {
        games = Vault.games()
        do { presets = try Vault.load(); failure = nil }
        catch { presets = []; failure = error.localizedDescription }
    }
}

struct VaultStatusMenu: View {
    @Environment(\.openWindow) private var openWindow
    @EnvironmentObject private var route: VaultMenuRoute
    @AppStorage("ProtonVault.favorites") private var favorites = ""
    @AppStorage("ProtonVault.recentGames") private var recent = ""
    private var games: [Game] { route.games }
    private var presets: [Preset] { route.presets }
    private var failure: String? { route.failure }
    static var icon: NSImage {
        if let url = Bundle.main.url(forResource: "ProtonVault-Brand", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            image.size = NSSize(width: 19, height: 19)
            image.isTemplate = true
            return image
        }
        let image = NSImage(systemSymbolName: "square.stack.3d.up", accessibilityDescription: "ProtonVault") ?? NSImage(size: NSSize(width: 19, height: 19))
        image.isTemplate = true
        return image
    }
    private var library: [Game] {
        var indexed: [String: Game] = [:]
        for game in games where game.id != "228980" { indexed[game.id] = game }
        for p in presets where p.appid != "228980" && indexed[p.appid] == nil {
            indexed[p.appid] = Game(id: p.appid, name: p.game_name)
        }
        return indexed.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    var body: some View {
        Button("Open ProtonVault") { open(WorkspaceDestination.overview.rawValue) }
        Button("Search games and presets…") { open(WorkspaceDestination.overview.rawValue, search: true) }
        Divider()
        let pinned = library.filter { WorkspaceState.favorites(favorites).contains($0.id) }
        let recentGames = recent.split(separator: ",").compactMap { id in library.first { $0.id == String(id) } }
        if let failure {
            Text("Presets unavailable: " + failure)
        }
        if !pinned.isEmpty {
            Menu("Favorites") { ForEach(pinned) { game in gameMenu(game) } }
        }
        if !recentGames.isEmpty {
            Menu("Recently opened") { ForEach(recentGames.prefix(6)) { game in gameMenu(game) } }
        }
        Menu("Game library") {
            if library.isEmpty { Text("No games detected") }
            ForEach(library) { game in gameMenu(game) }
        }
        Button("All saved presets") { open(WorkspaceDestination.presets.rawValue) }
        Button("Activity") { open(WorkspaceDestination.activity.rawValue) }
        Divider()
        Button("Refresh library") { route.reload() }
        Button("Settings…") { open(WorkspaceDestination.settings.rawValue) }
        Button("Quit ProtonVault") { NSApp.terminate(nil) }

    }
    private func gameMenu(_ game: Game) -> some View {
        Menu(game.name) {
            Button("Open game in ProtonVault") { open(game.id) }
            Button(WorkspaceState.favorites(favorites).contains(game.id) ? "Remove from Favorites" : "Add to Favorites") {
                favorites = WorkspaceState.toggle(game.id, in: favorites)
            }
            if games.contains(where: { $0.id == game.id }) {
                Button("Review and launch…") { openSteam(game) }
            }
            let saved = presets.filter { $0.appid == game.id }
            if !saved.isEmpty {
                Divider()
                ForEach(saved) { p in
                    Menu(p.name) {
                        Button("Copy launch options") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(p.launch_options, forType: .string)
                        }
                        Button("View presets") { open(game.id) }
                    }
                }
            }
        }
    }
    private func openSteam(_ game: Game) {
        // Route through the full app so prefix warnings are not bypassed.
        open(game.id)
    }
    private func open(_ destination: String, search: Bool = false) {
        route.request = .init(destination: destination, search: search)
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }

}
extension Notification.Name {
    static let vaultPresetsChanged = Notification.Name("ProtonVault.presetsChanged")
}
