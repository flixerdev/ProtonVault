import SwiftUI

struct GameCatalogView: View {
    let appid: String
    @State private var result: GameCatalogResult?
    @State private var loading = false
    @State private var failed = false
    @State private var attempt = 0

    private var client: GameCatalogClient {
        #if DEBUG
        if let raw = ProcessInfo.processInfo.environment["PROTONVAULT_CATALOG_URL"],
           let url = URL(string: raw), url.host == "127.0.0.1" {
            return GameCatalogClient(baseURL: url)
        }
        #endif
        return GameCatalogClient(baseURL: URL(string: "https://protonvault-api.duckdns.org")!)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Online compatibility", systemImage: "globe").font(.headline)
                Spacer()
                Text("Highball").font(.caption).foregroundStyle(.secondary)
            }
            if loading {
                ProgressView("Checking compatibility…").controlSize(.small)
            } else if failed {
                Text("Online compatibility is temporarily unavailable.").foregroundStyle(.secondary)
                Button("Retry") { attempt += 1 }.buttonStyle(VaultActionStyle())
            } else if let result, result.appid == appid {
                if let profile = result.profile {
                    Text(profile.title).font(.headline)
                    Text(statusLabel(profile.status)).font(.callout)
                    if let renderer = profile.safeRenderer {
                        LabeledContent("Renderer hint", value: renderer == "d3dmetal" ? "D3DMetal" : renderer.uppercased())
                    }
                    if profile.recipeAvailable && !profile.status.hasPrefix("blocked-") {
                        Label("External recipe available", systemImage: "wrench").font(.caption)
                    }
                    DisclosureGroup("Source details") {
                        Text(profile.provenance).font(.caption).textSelection(.enabled)
                        if let url = URL(string: profile.sourceUrl) { Link("View source record", destination: url) }
                    }
                    Text("External evidence, not a verified ProtonVault preset.").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Game recognized. No curated compatibility information available.").foregroundStyle(.secondary)
                }
            }
        }
        .task(id: attempt) {
            loading = true
            failed = false
            result = nil
            do {
                let value = try await client.lookup(appid)
                guard !Task.isCancelled else { return }
                result = value
            } catch {
                guard !Task.isCancelled else { return }
                failed = true
            }
            loading = false
        }
    }

    private func statusLabel(_ status: String) -> String {
        switch status {
        case "verified-local": return "Verified by external provider"
        case "reported-upstream": return "Reported upstream"
        case "community": return "Community report"
        case "blocked-anticheat": return "Blocked by anti-cheat"
        case "blocked-publisher": return "Blocked by publisher"
        default: return "Unknown compatibility"
        }
    }
}

struct OnlineCatalogSection: View {
    let games: [Game]
    @State private var search = ""
    @State private var selected: String?
    private var filtered: [Game] {
        games.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.id == search }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Online compatibility").font(.title2.bold())
                Text("Browse external compatibility reports for your Steam games.").foregroundStyle(.secondary)
                VaultSearchField(prompt: "Search your games or Steam AppID", text: $search)
                if GameCatalogResult.validAppID(search) {
                    Button("Look up Steam AppID " + search) { selected = search }.buttonStyle(VaultActionStyle())
                }
                if let selected {
                    GameCatalogView(appid: selected).id(selected)
                        .padding(16).background(VaultTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                }
                ForEach(filtered, id: \.id) { game in
                    Button { selected = game.id } label: {
                        HStack {
                            Text(game.name)
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.padding(8)
                    }.buttonStyle(.plain)
                }
                if filtered.isEmpty { Text("No matching library games.").foregroundStyle(.secondary) }
            }.padding(24).frame(maxWidth: 1250, alignment: .leading)
        }.floatingScrollbar()
    }
}
