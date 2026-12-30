import SwiftUI

struct MGSummary: Decodable { let reportCount: Int; let averageFPS: Double?; let representative: MGReport? }
struct MGGame: Decodable, Identifiable {
    let id: String
    let name: String
    let performance: String?
    let releaseYear: Int?
    let summary: MGSummary?
}
struct MGPage: Decodable {
    let games: [MGGame]
    let nextCursor: Int?
}
struct MGHardware: Decodable { let model: String?; let ram: Int? }
struct MGReport: Decodable, Identifiable {
    let id: String
    let chipset, chipsetVariant, playMethod, translationLayer, performance: String?
    let fps: Double?
    let hardware: MGHardware?
    let graphicsSettings, resolution, softwareVersion, notes: String?
}
struct MGDetail: Decodable {
    let game: MGGame
    let reviews: [MGReport]
}
private actor MGRequestGate {
    static let shared = MGRequestGate()
    private var active = 0
    func acquire(interactive: Bool) async throws {
        while active >= (interactive ? 4 : 3) { try await Task.sleep(for: .milliseconds(150)) }
        try Task.checkCancellation()
        active += 1
    }
    func release() { active -= 1 }
}
func mgFetch<T: Decodable>(_ path: String, interactive: Bool = false) async throws -> T {
    var base = "https://protonvault-api.duckdns.org"
    #if DEBUG
    if let raw = ProcessInfo.processInfo.environment["PROTONVAULT_CATALOG_URL"], let u = URL(string: raw), u.host == "127.0.0.1" { base = raw }
    #endif
    guard let url = URL(string: base + path) else { throw URLError(.badURL) }
    for attempt in 0..<3 {
        try await MGRequestGate.shared.acquire(interactive: interactive)
        let result: (Data, URLResponse)
        do { result = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 8)) }
        catch { await MGRequestGate.shared.release(); throw error }
        await MGRequestGate.shared.release()
        let status = (result.1 as? HTTPURLResponse)?.statusCode
        if status == 200, result.0.count <= 4194304 { return try JSONDecoder().decode(T.self, from: result.0) }
        if attempt < (interactive ? 1 : 2) && (status == 503 || status == 429) {
            try await Task.sleep(for: .seconds(status == 429 ? (interactive ? 3 : 15) : 2 * (attempt + 1)))
        } else { throw URLError(.badServerResponse) }
    }
    throw URLError(.badServerResponse)
}
struct MacGamingDBFeed: View {
    let search: String
    let viewportHeight: CGFloat
    let active: Bool
    let openGame: (MGGame) -> Void
    @State private var games: [MGGame] = []
    @State private var cursor: Int? = 0
    @State private var loading = false
    @State private var failed = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 16)], spacing: 16) {
                ForEach(games.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }) { game in
                    MGFeedCard(game: game, open: { openGame(game) })
                }
            }
            if failed { Button("Retry online reports") { Task { await load() } }.buttonStyle(VaultActionStyle()) }
            else if cursor != nil {
                Group {
                    if loading { VaultLoadingView(title: "Loading more games", message: "Discovering community configurations…") }
                    else { Color.clear.frame(height: 12) }
                }.frame(maxWidth: .infinity)
                    .background(GeometryReader { proxy in
                        Color.clear.preference(key: MGEndPreference.self, value: proxy.frame(in: .named("communityViewport")).minY)
                    })
            }
        }
        .onPreferenceChange(MGEndPreference.self) { y in
            guard active, !loading, !failed, cursor != nil, viewportHeight > 0, y >= 0, y <= viewportHeight - 12 else { return }
            Task { await load() }
        }
        .task { if games.isEmpty { await load() } }
    }
    @MainActor private func load() async {
        guard !loading, let offset = cursor else { return }
        loading = true; failed = false
        defer { loading = false }
        do {
            if offset > 0 { try await Task.sleep(for: .milliseconds(650)) }
            let page: MGPage = try await mgFetch("/catalog/online?cursor=" + String(offset))
            try Task.checkCancellation()
            var seen = Set(games.map(\.id))
            games.append(contentsOf: page.games.filter { seen.insert($0.id).inserted })
            cursor = page.nextCursor.flatMap { $0 > offset ? $0 : nil }
        } catch { if !Task.isCancelled { failed = true } }
    }
}
struct MacGamingDBDetail: View {
    let game: MGGame
    @ObservedObject var account: CommunityAccount
    var initialReportID: String? = nil
    let close: () -> Void
    let importPreset: (CommunityDemoPost) -> Void
    @State private var detail: MGDetail?
    @State private var failed = false
    @State private var chip = "All chips"
    @State private var runtime = "All play methods"
    @State private var retry = 0
    @State private var selected: MGReport?
    @State private var stats: CommunityAccount.ActivityStats?
    @State private var activityBusy = false
    @State private var activityError = false
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { if selected != nil { selected = nil } else { close() } } label: {
                    Label(selected == nil ? "Back to community" : "Back to reports", systemImage: "chevron.left")
                }.buttonStyle(VaultActionStyle())
                Spacer()
                Button { close() } label: { Image(systemName: "xmark") }.buttonStyle(VaultActionStyle())
            }.padding(16)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ZStack(alignment: .bottomLeading) {
                        AsyncSteamArt(appid: game.id, kind: .hero) {
                            ZStack { Color.gray.opacity(0.2); Image(systemName: "gamecontroller").font(.largeTitle) }
                        }
                        LinearGradient(colors: [.black.opacity(0.85), .clear], startPoint: .bottom, endPoint: .center)
                        SteamGameTitle(game: Game(id: game.id, name: game.name), height: 88, maxWidth: 360, fallbackFont: .largeTitle.bold())
                            .foregroundStyle(.white)
                            .padding(22)
                    }.frame(height: 260).clipped().clipShape(RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel(game.name)
                    if selected == nil, let detail, let primary = detail.reviews.sorted(by: { $0.runtimeLabel < $1.runtimeLabel }).first(where: { report in
                        let counts = Dictionary(grouping: detail.reviews, by: { $0.runtimeLabel }).mapValues { $0.count }
                        return counts[report.runtimeLabel] == counts.values.max()
                    }) {
                        MGRuntimeBadge(report: primary)
                    }
                    Link("Community configurations · MacGamingDB", destination: URL(string: "https://macgamingdb.app")!).font(.caption)
                    if let selected {
                        reportDetail(selected)
                    } else if let detail {
                        HStack {
                            Text("Community reports (\(detail.reviews.count))").font(.headline)
                            Spacer()
                            Picker("Chip", selection: $chip) {
                                ForEach(["All chips"] + Array(Set(detail.reviews.compactMap(\.chipset))).sorted(), id: \.self) { Text($0).tag($0) }
                            }.labelsHidden().frame(maxWidth: 150)
                            Picker("Play method", selection: $runtime) {
                                ForEach(["All play methods"] + ["CrossOver", "Native", "Parallels"], id: \.self) { Text($0).tag($0) }
                            }.labelsHidden().frame(maxWidth: 160)
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 12, alignment: .top)], spacing: 12) {
                            ForEach(detail.reviews.filter { (chip == "All chips" || $0.chipset == chip) && (runtime == "All play methods" || $0.playMethodLabel == runtime) }) { r in reportCard(r) }
                        }
                    } else if failed {
                        VStack(spacing: 12) {
                            Text("Reports temporarily unavailable").font(.headline)
                            Button("Try again") { failed = false; retry += 1 }.buttonStyle(VaultActionStyle(primary: true))
                        }.frame(maxWidth: .infinity).padding(32)
                    } else {
                        VaultLoadingView(title: "Loading configurations", message: "Fetching community reports from MacGamingDB…").frame(maxWidth: .infinity)
                    }
                }.padding(24).frame(maxWidth: 1250, alignment: .leading)
            }.floatingScrollbar()
        }.frame(maxWidth: .infinity, maxHeight: .infinity).task(id: retry) {
            do { let value: MGDetail = try await mgFetch("/catalog/online/" + game.id, interactive: true); if value.game.id == game.id { detail = value; if let initialReportID { selected = value.reviews.first { $0.id == initialReportID } } } else { failed = true } }
            catch { if !Task.isCancelled { failed = true } }
        }
    }
    private func hardware(_ r: MGReport) -> String {
        [r.chipset, r.chipsetVariant == "BASE" ? nil : r.chipsetVariant, r.hardware?.ram.map { "\($0) GB" }].compactMap{$0}.joined(separator:" · ")
    }
    private func pretty(_ value: String?) -> String? { value?.replacingOccurrences(of:"_",with:" ").capitalized }
    private func reportCard(_ r: MGReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName:"person.crop.circle.fill").foregroundStyle(.secondary)
                Text(hardware(r)).font(.callout.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 4)
                if let fps = r.fps { Text(String(format:"%.0f FPS",fps)).font(.caption.weight(.semibold)).foregroundStyle(FPSDisplay.color(fps)).fixedSize() }
            }
            MGRuntimeBadge(report: r)
            Text([r.resolution,pretty(r.graphicsSettings).map { "In-game graphics: " + $0 }].compactMap{$0}.joined(separator:" · ")).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Text(r.notes.flatMap { $0.isEmpty ? nil : "“" + $0 + "”" } ?? "No written comment").font(.callout).foregroundStyle(.secondary).lineLimit(3).frame(height: 48, alignment:.topLeading)
            Divider()
            HStack {
                Text("MacGamingDB").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("View Preset") { selected = r }.buttonStyle(VaultActionStyle(primary:true))
            }
        }.padding(12).frame(maxWidth:.infinity,alignment:.leading).background(VaultTheme.surface,in:RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).strokeBorder(VaultTheme.stroke))
    }
    private func reportDetail(_ r: MGReport) -> some View {
        VStack(alignment:.leading,spacing:16) {
            Text("Reported configuration").font(.title2.bold())
            HStack(spacing:16) {
                if let stats {
                    Label(String(stats.views),systemImage:"eye")
                    Label(String(stats.downloads),systemImage:"arrow.down.circle")
                    Button {
                        activityBusy = true
                        Task {
                            defer { if selected?.id == r.id { activityBusy = false } }
                            do {
                                try await account.communityActivity(id:r.id,kind:"bookmark",enabled:!stats.saved,source:"macgamingdb",gameId:game.id)
                                let updated = try await account.activityStats(id:r.id,source:"macgamingdb")
                                guard selected?.id == r.id, !Task.isCancelled else { return }
                                self.stats = updated
                                activityError = false
                            } catch { if selected?.id == r.id { activityError = true } }
                        }
                    } label: { Label(String(stats.saves),systemImage:stats.saved ? "bookmark.fill" : "bookmark") }.buttonStyle(.plain).disabled(activityBusy)
                } else { Text("Statistics unavailable").foregroundStyle(.secondary) }
                if activityError { Text("Could not synchronize").foregroundStyle(.secondary) }
            }.font(.caption)
            .task(id:r.id) {
                stats = nil
                activityBusy = false
                activityError = false
                do {
                    try await account.communityActivity(id:r.id,kind:"view",enabled:true,source:"macgamingdb",gameId:game.id)
                    let updated = try await account.activityStats(id:r.id,source:"macgamingdb")
                    guard selected?.id == r.id, !Task.isCancelled else { return }
                    stats = updated
                } catch { if !Task.isCancelled, selected?.id == r.id { activityError = true } }
            }
            MGRuntimeBadge(report: r)
            if let notes = r.notes, !notes.isEmpty { Text("“" + notes + "”").textSelection(.enabled) }
            LazyVGrid(columns:[GridItem(.adaptive(minimum:150),spacing:10)],spacing:10) {
                metric("Hardware",hardware(r))
                metric("Graphics backend",r.runtimeLabel)
                metric("Resolution",r.resolution ?? "Not reported")
                metric("Reported FPS",r.fps.map{String(format:"%.0f",$0)} ?? "Not reported")
                metric("In-game graphics settings",pretty(r.graphicsSettings) ?? "Not reported")
                metric("Software version",r.softwareVersion ?? "Not reported")
            }
            if let model = r.hardware?.model { Text(model).foregroundStyle(.secondary) }
            Divider()
            Label("External report · Review missing launch options before saving",systemImage:"shield").font(.callout).foregroundStyle(.secondary)
            if r.playMethodLabel == "CrossOver" {
                Button("Import preset") {
                    importPreset(CommunityDemoPost(id:r.id, appid:game.id, game:game.name, title:game.name + " · Community preset", author:"MacGamingDB", chip:hardware(r), memory:r.hardware?.ram.map { "\($0) GB" } ?? "Not reported", backend:r.runtimeLabel, resolution:r.resolution ?? "Not reported", fps:r.fps.map { String(format:"%.0f",$0) } ?? "Not reported", note:r.notes ?? "", likes:0, downloads:0))
                }.buttonStyle(VaultActionStyle(primary:true))
            } else {
                Text("This play method is not importable into a NotProton runner.").font(.caption).foregroundStyle(.secondary)
            }
        }.padding(16).background(VaultTheme.surface,in:RoundedRectangle(cornerRadius:12))
    }
    private func metric(_ label: String,_ value: String) -> some View {
        VStack(alignment:.leading,spacing:6) { Text(label).font(.caption).foregroundStyle(.secondary); Text(value).font(.headline) }.frame(maxWidth:.infinity,alignment:.leading).padding(12).background(Color.primary.opacity(0.04),in:RoundedRectangle(cornerRadius:8))
    }
}

struct MGFeedCard: View {
    let game: MGGame
    let open: () -> Void
    @State private var fetchedSummary: MGSummary?
    private var summary: MGSummary? { fetchedSummary ?? game.summary }
    private var average: Double? { summary?.averageFPS }
    private var representative: MGReport? { summary?.representative }
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            ZStack(alignment:.bottomLeading) {
                AsyncSteamArt(appid:game.id,kind:.hero) {
                    ZStack { Color.gray.opacity(0.25); Image(systemName:"gamecontroller").font(.largeTitle).foregroundStyle(.secondary) }
                }
                LinearGradient(colors:[.black.opacity(0.8),.clear],startPoint:.bottom,endPoint:.top)
                SteamGameTitle(game: Game(id: game.id, name: game.name), height: 57, maxWidth: 220, fallbackFont: .title2.bold()).foregroundStyle(.white).padding(12)
            }.frame(height:136).clipped()
            VStack(alignment:.leading,spacing:7) {
                Text(game.name).font(.system(size:16,weight:.semibold)).lineLimit(1).help(game.name)
                Label("MacGamingDB",systemImage:"person.crop.circle.fill").font(.caption).foregroundStyle(.secondary)
                HStack {
                    MGMetalRank(value: game.performance)
                    Spacer(minLength:4)
                    if let average {
                        VStack(alignment:.trailing,spacing:1) {
                            Text(String(format:"%.0f",average)).font(.title2.weight(.semibold)).monospacedDigit().foregroundStyle(FPSDisplay.color(average))
                            Text("Avg. FPS").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                if let r = representative {
                    ViewThatFits(in:.horizontal) {
                        HStack(spacing:5) { hardwarePill(r); MGRuntimeBadge(report:r) }
                        VStack(alignment:.leading,spacing:5) { hardwarePill(r); MGRuntimeBadge(report:r) }
                    }
                    HStack(alignment:.top,spacing:10) {
                        spec("Resolution",r.resolution ?? "Not reported","display")
                        Rectangle().fill(Color.primary.opacity(0.12)).frame(width:1,height:30)
                        spec("Graphics quality",r.graphicsSettings?.capitalized ?? "Not reported","slider.horizontal.3")
                    }.frame(height:32,alignment:.topLeading).padding(7).background(Color.black.opacity(0.13),in:RoundedRectangle(cornerRadius:9))
                    HStack(alignment:.top,spacing:8) {
                        Image(systemName:"quote.opening").foregroundStyle(.secondary)
                        Text(r.notes.flatMap{$0.isEmpty ? nil : $0} ?? "No written comment").font(.caption.italic()).foregroundStyle(.secondary).lineLimit(2).frame(maxWidth:.infinity,alignment:.leading)
                    }.frame(height:28,alignment:.topLeading)
                    Divider()
                    HStack(spacing:8) {
                        Image(systemName:"chart.bar.xaxis").foregroundStyle(.secondary)
                        VStack(alignment:.leading,spacing:2) {
                            Text("Most reported configuration").font(.caption.weight(.medium))
                            Text("Based on \(summary?.reportCount ?? 0) reports").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Text(summary.map { "\($0.reportCount) reports · View game profile" } ?? "Hardware reports available in game profile").font(.callout).foregroundStyle(.secondary).frame(minHeight:76,alignment:.topLeading)
                }
                HStack { Spacer(); Button("View presets",action:open).buttonStyle(VaultActionStyle(primary:true)) }
            }.padding(12)
        }.frame(maxWidth:.infinity,alignment:.leading).background(VaultTheme.surface,in:RoundedRectangle(cornerRadius:12)).clipShape(RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).strokeBorder(VaultTheme.stroke).allowsHitTesting(false))
        .task(id: game.id) {
            guard summary?.representative == nil else { return }
            do {
                try await Task.sleep(for: .milliseconds(450))
                let detail: MGDetail = try await mgFetch("/catalog/online/" + game.id)
                try Task.checkCancellation()
                guard detail.game.id == game.id else { return }
                let groups = Dictionary(grouping: detail.reviews.filter { $0.playMethodLabel != nil }, by: { $0.playMethodLabel ?? "" })
                let dominant = groups.sorted { $0.value.count == $1.value.count ? $0.key < $1.key : $0.value.count > $1.value.count }.first?.value ?? []
                let configs = Dictionary(grouping: dominant, by: { [$0.chipset,$0.chipsetVariant,$0.translationLayer,$0.resolution,$0.graphicsSettings,$0.hardware?.ram.map(String.init)].map { $0 ?? "" }.joined(separator: "|") })
                let representative = configs.sorted { $0.value.count == $1.value.count ? $0.key < $1.key : $0.value.count > $1.value.count }.first?.value.sorted { $0.id < $1.id }.first
                let fps = detail.reviews.compactMap(\.fps).filter { $0.isFinite && $0 >= 0 }
                fetchedSummary = MGSummary(reportCount: detail.reviews.count, averageFPS: fps.isEmpty ? nil : fps.reduce(0,+)/Double(fps.count), representative: representative)
            } catch {}
        }
    }
    private func hardwarePill(_ r:MGReport) -> some View {
        pill([r.chipset,r.chipsetVariant == "BASE" ? nil : r.chipsetVariant,r.hardware?.ram.map { "\($0) GB" }].compactMap{$0}.joined(separator:" · "))
    }
    private func spec(_ title:String,_ value:String,_ icon:String) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Label(title,systemImage:icon).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.caption.weight(.medium)).fixedSize(horizontal:false,vertical:true)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private func pill(_ value:String) -> some View {
        Text(value).font(.caption.weight(.medium)).lineLimit(1).padding(.horizontal,8).padding(.vertical,4).background(Color.primary.opacity(0.06),in:Capsule())
    }
}

extension MGReport {
    var playMethodLabel: String? {
        switch playMethod?.uppercased() {
        case "CROSSOVER", "CROSS_OVER": return "CrossOver"
        case "NATIVE": return "Native"
        case "PARALLELS": return "Parallels"
        default: return nil
        }
    }

    var runtimeLabel: String {
        if playMethod == "NATIVE" { return "Native macOS" }
        if playMethod == "PARALLELS" { return "Parallels" }
        switch translationLayer {
        case "D3D_METAL": return "D3DMetal"
        case "DXVK": return "DXVK"
        case "DXMT": return "DXMT"
        default: return (translationLayer ?? playMethod)?.replacingOccurrences(of:"_",with:" ").capitalized ?? "Not reported"
        }
    }
}

private struct MGRuntimeBadge: View {
    let report: MGReport
    private var asset: String? {
        switch report.playMethod {
        case "CROSSOVER": return "crossover"
        case "PARALLELS": return "parallels"
        default: return nil
        }
    }
    private var label: String {
        if report.playMethod == "CROSSOVER" {
            return report.runtimeLabel == "Crossover" ? "CrossOver" : "CrossOver · " + report.runtimeLabel
        }
        return report.runtimeLabel
    }
    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            if let asset, let url = Bundle.module.url(forResource: asset, withExtension: "png"), let image = NSImage(contentsOf: url) {
                Image(nsImage: image).resizable().renderingMode(asset == "crossover" ? .template : .original).scaledToFit().frame(width: 15, height: 15).foregroundStyle(Color.primary)
            } else {
                Image(systemName: report.playMethod == "NATIVE" ? "apple.logo" : "desktopcomputer").font(.system(size: 13, weight: .medium)).frame(width: 15, height: 15)
            }
            Text(label).font(.system(size: 11, weight: .semibold)).lineLimit(1)
        }.padding(.horizontal, 8).frame(height: 25).background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.primary.opacity(0.09), lineWidth: 1))
        .accessibilityLabel(label)
    }
}

private struct MGEndPreference: PreferenceKey {
    static var defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = min(value, nextValue()) }
}
