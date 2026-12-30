import SwiftUI

struct CommunityDemoPost: Identifiable, Decodable {
    enum CodingKeys: String, CodingKey { case id, appid, game, title, author, chip, memory, backend, resolution, fps, note, likes, downloads, views, saves, saved, customFix, configuration }
    let id: String
    let appid: String
    let game: String
    let title: String
    let author: String
    let chip: String
    let memory: String
    let backend: String
    let resolution: String
    let fps: String
    let note: String
    let likes: Int
    let downloads: Int
    var views: Int? = nil
    var saves: Int? = nil
    var saved: Bool? = nil
    var customFix: CommunityFix? = nil
    var configuration: CommunityConfiguration? = nil
    var fix: CommunityFix? { customFix }
    var steamGame: Game { Game(id: appid, name: game) }

    static let samples: [Self] = [
        .init(id:"odyssey", appid:"812140", game:"Assassin’s Creed Odyssey", title:"Balanced exploration", author:"AegeanRunner", chip:"M4", memory:"16 GB", backend:"DXMT · FEX", resolution:"1440p", fps:"45–60", note:"Balanced settings for exploring cities and sailing. Prefer consistent frame pacing.", likes:48, downloads:216),
        .init(id:"rdr2", appid:"1174180", game:"Red Dead Redemption 2", title:"Cinematic adventure", author:"MetalPilot", chip:"M4 Pro", memory:"24 GB", backend:"D3DMetal", resolution:"1440p", fps:"50–60", note:"Prioritizes visual quality for story missions and exploration.", likes:35, downloads:184),
        .init(id:"hogwarts", appid:"990080", game:"Hogwarts Legacy", title:"Smoother castle traversal", author:"FrameSmith", chip:"M3", memory:"16 GB", backend:"D3DMetal", resolution:"1080p", fps:"40–55", note:"Conservative texture settings for a more consistent experience.", likes:29, downloads:142),
        .init(id:"titanfall", appid:"1237970", game:"Titanfall 2", title:"High refresh campaign", author:"FrameHunter", chip:"M4", memory:"16 GB", backend:"DXMT · FEX", resolution:"1440p", fps:"90–120", note:"Performance-oriented configuration for the single-player campaign.", likes:24, downloads:97),
        .init(id:"origins", appid:"582160", game:"Assassin’s Creed Origins", title:"Egypt on a budget", author:"DesertByte", chip:"M2", memory:"16 GB", backend:"DXMT", resolution:"1080p", fps:"35–50", note:"A lightweight starting point for older Apple silicon.", likes:19, downloads:84),
        .init(id:"valhalla", appid:"2208920", game:"Assassin’s Creed Valhalla", title:"Nordic landscapes", author:"FjordFPS", chip:"M4 Max", memory:"48 GB", backend:"D3DMetal", resolution:"1440p", fps:"60–75", note:"Quality-first example for a higher performance tier.", likes:17, downloads:71),
        .init(id:"madmax", appid:"234140", game:"Mad Max", title:"Wasteland performance", author:"RoadRunner", chip:"M1", memory:"8 GB", backend:"DXMT", resolution:"1080p", fps:"40–60", note:"Low-memory example with conservative texture settings.", likes:31, downloads:132),
        .init(id:"shadow", appid:"356190", game:"Middle-earth: Shadow of War", title:"Mordor balanced", author:"SiliconForge", chip:"M4", memory:"16 GB", backend:"DXMT · FEX", resolution:"1440p", fps:"45–60", note:"A sample configuration for open-world combat.", likes:22, downloads:103),
        .init(id:"ryse", appid:"302510", game:"Ryse: Son of Rome", title:"Roman cinematic", author:"LegionMac", chip:"M3 Pro", memory:"18 GB", backend:"DXMT", resolution:"1440p", fps:"55–70", note:"A visual-quality example for the campaign.", likes:14, downloads:58),
        .init(id:"sniper", appid:"1029690", game:"Sniper Elite 5", title:"Quiet performance", author:"StealthSilicon", chip:"M4 Pro", memory:"24 GB", backend:"D3DMetal", resolution:"1440p", fps:"45–60", note:"A balanced example for large mission maps.", likes:12, downloads:49),
        .init(id:"deadspace", appid:"1693980", game:"Dead Space", title:"Stable exploration", author:"OrbitMac", chip:"M4", memory:"16 GB", backend:"D3DMetal", resolution:"1080p", fps:"30–45", note:"A conservative example focused on consistent pacing.", likes:9, downloads:38),
        .init(id:"unity", appid:"289650", game:"Assassin’s Creed Unity", title:"Paris performance", author:"ParisPixel", chip:"M2 Pro", memory:"16 GB", backend:"DXMT", resolution:"1080p", fps:"40–55", note:"A balanced example for dense city scenes.", likes:8, downloads:32)
    ]
}

enum CommunityRoute: Equatable {
    case feed, detail(String), create
}

struct CommunityDemoView: View {
    @State private var search = ""
    @State private var tab = "Discover"
    private let tabs = ["Discover", "Trending", "Latest", "Fixes & Mods", "Saved"]
    @State private var chip = "All chips"
    @State private var backend = "All backends"
    @State private var activityPending = Set<String>()
    @State private var activityRevision = 0
    @State private var route = CommunityRoute.feed
    @ObservedObject var account: CommunityAccount
    let games: [Game]
    @Binding var draft: CommunityShareDraft?
    let importPreset: (CommunityDemoPost) -> Void

    @State private var localPosts: [CommunityDemoPost] = []
    @State private var onlineError = ""
    @State private var publishing = false

    private var visible: [CommunityDemoPost] {
        let list = localPosts.filter { p in
            (chip == "All chips" || p.chip == chip) &&
            (backend == "All backends" || p.backend.contains(backend)) &&
            (tab != "Fixes & Mods" || p.fix != nil) &&
            (tab != "Saved" || p.saved == true) &&
            (search.isEmpty || [p.game,p.title,p.author,p.chip,p.backend,p.note].joined(separator:" ").localizedCaseInsensitiveContains(search))
        }
        if tab == "Trending" { return list.sorted { $0.likes > $1.likes } }
        if tab == "Latest" { return list }
        return list
    }
    @State private var communityViewport: CGFloat = 0
    @State private var externalGame: MGGame?
    @State private var externalReportID: String?
    @State private var externalSaved: [CommunityAccount.SavedReference] = []
    @State private var savedError = false
    @State private var savedGames: [String: MGGame] = [:]
    private var visibleBookmarks: [CommunityAccount.SavedReference] {
        guard tab == "Saved" else { return [] }
        return externalSaved.filter { search.isEmpty || bookmarkTitle($0).localizedCaseInsensitiveContains(search) }
    }

    private func bookmarkTitle(_ reference: CommunityAccount.SavedReference) -> String {
        savedGames[reference.gameId ?? ""]?.name ?? "Saved game report"
    }

    static func configurationLabel(posts: Int, external: Int) -> String {
        let count = posts + external
        return count == 1 ? "1 configuration" : "\(count) configurations"
    }
    @State private var loadingFeed = false
    @State private var feedGeneration = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if account.signedIn { feed }
            else { CommunityWelcome(account: account) }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: account.signedIn)
        .task(id: account.signedIn) { await refreshOnline(); await refreshSaved() }
        .task(id: tab) { if tab == "Saved" { await refreshSaved() } }

    }

    private var feed: some View {
        ZStack {
            VStack(spacing: 0) {
                feedHeader
                if !onlineError.isEmpty {
                    HStack {
                        Label(onlineError, systemImage: "exclamationmark.circle")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button { onlineError = "" } label: { Image(systemName: "xmark") }
                            .buttonStyle(.plain).accessibilityLabel("Dismiss error")
                    }.padding(.horizontal, 16).padding(.vertical, 8)
                }
                Divider()
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        filters
                        if loadingFeed && localPosts.isEmpty {
                            ProgressView("Loading Community Presets…").frame(maxWidth: .infinity).padding(40)
                        } else if tab != "Discover" && visible.isEmpty && onlineError.isEmpty && visibleBookmarks.isEmpty {
                            VStack(spacing:10) {
                                Image(systemName: tab == "Saved" ? "bookmark" : "magnifyingglass")
                                    .font(.title).foregroundStyle(.secondary)
                                Text(tab == "Saved" && externalSaved.isEmpty && !localPosts.contains(where: { $0.saved == true }) ? "No saved presets yet" :
                                     localPosts.isEmpty && tab != "Saved" ? "No community configurations yet" :
                                     "No matching configurations").font(.headline)
                                if localPosts.isEmpty && tab != "Saved" {
                                    Button("Refresh") { Task { await refreshOnline() } }.buttonStyle(VaultActionStyle())
                                } else if tab == "Saved" && externalSaved.isEmpty && !localPosts.contains(where: { $0.saved == true }) {
                                    Text("Use the bookmark button on a preset to save it here.").foregroundStyle(.secondary)
                                } else {
                                    Button("Reset filters") { resetFilters() }.buttonStyle(VaultActionStyle())
                                }
                            }.frame(maxWidth:.infinity).padding(40)
                        } else {
                            LazyVGrid(columns:[GridItem(.adaptive(minimum:290),spacing:16,alignment:.top)],spacing:16) {
                                ForEach(visible) { post in card(post) }
                            }
                        }
                        if tab == "Saved" {
                            if savedError { Text("External bookmarks unavailable").foregroundStyle(.secondary) }
                            ForEach(visibleBookmarks) { reference in
                                HStack {
                                    AsyncSteamArt(appid:reference.gameId ?? "",kind:.hero) {
                                        Image(systemName:"gamecontroller").foregroundStyle(.secondary)
                                    }.frame(width:110,height:62).clipped().clipShape(RoundedRectangle(cornerRadius:8))
                                    VStack(alignment:.leading,spacing:4) {
                                        Text(bookmarkTitle(reference)).font(.headline)
                                        Label("MacGamingDB · Saved preset",systemImage:"bookmark.fill").font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button("Open report") {
                                        Task {
                                            do {
                                                guard let gameId = reference.gameId else { return }
                                                let detail: MGDetail = try await mgFetch("/catalog/online/" + gameId,interactive:true)
                                                guard account.signedIn, detail.reviews.contains(where: { $0.id == reference.id }) else { savedError = true; return }
                                                externalReportID = reference.id
                                                externalGame = detail.game
                                            } catch { savedError = true }
                                        }
                                    }.buttonStyle(VaultActionStyle())
                                }.padding(12).background(VaultTheme.surface,in:RoundedRectangle(cornerRadius:12))
                            }
                        }
                        if tab == "Discover" { MacGamingDBFeed(search: search, viewportHeight: communityViewport, active: externalGame == nil && draft == nil && route == .feed, openGame: { externalReportID = nil; externalGame = $0 }) }
                    }.padding(24).frame(maxWidth:1250,alignment:.leading)
                }.coordinateSpace(name: "communityViewport")
                .background(GeometryReader { proxy in
                    Color.clear.onAppear { communityViewport = proxy.size.height }
                        .onChange(of: proxy.size.height) { communityViewport = $0 }
                })
                .floatingScrollbar().modifier(QuickPageAppearance())
            }
            .opacity(externalGame == nil && draft == nil && route == .feed ? 1 : 0)
            .allowsHitTesting(externalGame == nil && draft == nil && route == .feed)
            .accessibilityHidden(externalGame != nil || draft != nil || route != .feed)
            VStack(spacing:0) {
            if let externalGame, draft == nil {
                MacGamingDBDetail(game: externalGame, account: account, initialReportID: externalReportID, close: { self.externalGame = nil; self.externalReportID = nil; Task { await refreshSaved() } }, importPreset: importPreset).modifier(QuickPageAppearance())
            } else {
            switch draft == nil ? route : .create {
            case .feed:
                EmptyView()
            case .detail(let id):
                if let post = localPosts.first(where: { $0.id == id }) {
                    detailPage(post).modifier(QuickPageAppearance())
                } else {
                    Button("Back to community") { route = .feed }.buttonStyle(VaultActionStyle())
                }
            case .create:
                CommunityPublishDemo(games:games, draft:draft, cancel:{ draft = nil; route = .feed }) { post in
                    guard !publishing else { return }
                    let generation = feedGeneration
                    publishing = true
                    onlineError = ""
                    Task {
                        defer { if generation == feedGeneration { publishing = false } }
                        do {
                            try await account.publishCommunity(post)
                            guard account.signedIn, generation == feedGeneration else { return }
                            draft = nil
                            resetFilters()
                            tab = "Latest"
                            route = .feed
                            await refreshOnline()
                        } catch {
                            guard account.signedIn, generation == feedGeneration else { return }
                            onlineError = (error as? VaultFailure)?.localizedDescription ?? "Publishing failed. Check your connection or sign in again."
                        }
                    }
                }
            }
            }
            if publishing { VaultLoadingView(title:"Publishing preset", message:"Please wait while ProtonVault saves your configuration.").padding() }

            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .disabled(account.phase == .signingOut)
    }

    private func refreshSaved() async {
        guard account.signedIn else { externalSaved = []; savedGames = [:]; return }
        do {
            let refs = try await account.savedReferences()
            guard account.signedIn, !Task.isCancelled else { return }
            externalSaved = refs.filter { $0.source == "macgamingdb" }
            savedError = false
            for gameId in Set(externalSaved.compactMap(\.gameId)).sorted() where savedGames[gameId] == nil {
                guard account.signedIn, !Task.isCancelled else { return }
                if let detail: MGDetail = try? await mgFetch("/catalog/online/" + gameId) {
                    guard account.signedIn, !Task.isCancelled else { return }
                    savedGames[gameId] = detail.game
                }
            }
        } catch { if !Task.isCancelled { savedError = true } }
    }
    private func refreshOnline() async {
        guard account.signedIn else {
            feedGeneration += 1
            publishing = false
            localPosts = []
            onlineError = ""
            loadingFeed = false
            route = .feed
            resetFilters()
            tab = "Discover"
            return
        }
        guard !loadingFeed else { return }
        loadingFeed = true
        onlineError = ""
        let generation = feedGeneration
        defer { if generation == feedGeneration { loadingFeed = false } }
        do {
            let posts = try await account.communityPosts()
            if generation == feedGeneration && account.signedIn && !Task.isCancelled {
                localPosts = posts
            }
        }
        catch {
            if generation == feedGeneration && !Task.isCancelled && account.signedIn {
                onlineError = "Community is temporarily unavailable. Refresh to try again."
            }
        }
    }
    private func resetFilters() {
        search = ""; chip = "All chips"; backend = "All backends"
    }
    private var feedHeader: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(alignment:.center) {
                Text("Community").font(.system(size:26,weight:.semibold))
                Spacer(minLength:8)
                CommunityAccountMenu(account: account)
                Button { Task { await refreshOnline() } } label: { Label("Refresh",systemImage:"arrow.clockwise") }.buttonStyle(VaultActionStyle()).disabled(loadingFeed)
                Button { route = .create } label: { Label("Create",systemImage:"plus") }.buttonStyle(VaultActionStyle(primary:true))
            }
            if account.phase != .signingOut && !account.message.isEmpty { Text(account.message).font(.callout).foregroundStyle(.secondary) }
            VaultSearchField(prompt: "Search games, configurations or creators", text: $search)
            VaultTabBar(selection: $tab, tabs: tabs, icons: [], height: 32)
        }.padding(.horizontal,24).padding(.top,14).padding(.bottom,10)
    }
    private var filters: some View {
        HStack(spacing:12) {
            Picker("Chip",selection:$chip) {
                ForEach(["All chips"] + Array(Set(localPosts.map(\.chip))).sorted(),id:\.self) { Text($0).tag($0) }
            }.frame(maxWidth:200).controlSize(.large)
            Picker("Graphics",selection:$backend) {
                ForEach(["All backends","DXMT","D3DMetal","DXVK","Other"],id:\.self) { Text($0).tag($0) }
            }.frame(maxWidth:210).controlSize(.large)
            Spacer()
            Text(tab == "Discover" ? "" : Self.configurationLabel(posts: visible.count, external: visibleBookmarks.count))
                .font(.caption).monospacedDigit().foregroundStyle(.secondary)
        }
    }
    private func detailPage(_ post: CommunityDemoPost) -> some View {
        VStack(spacing:0) {
            HStack {
                Button { route = .feed } label: { Label("Back to community",systemImage:"chevron.left") }.buttonStyle(VaultActionStyle())
                Spacer()
                Button { route = .feed } label: { Image(systemName:"xmark") }.buttonStyle(VaultActionStyle()).accessibilityLabel("Close preset").keyboardShortcut(.cancelAction)
            }.padding(.horizontal,24).padding(.vertical,14)
            Divider()
            ScrollView {
                detail(post).padding(24).frame(maxWidth:1250,alignment:.leading)
            }.floatingScrollbar()
            Divider()
            HStack {
                Button("Close") { route = .feed }.buttonStyle(VaultActionStyle())
                Spacer()
                Button(post.configuration == nil ? "Create from reported settings" : "Import preset") { importPreset(post) }
                    .buttonStyle(VaultActionStyle(primary:true))
            }.padding(16).background(VaultTheme.surface)
        }
    }
    private func hero(_ p: CommunityDemoPost, height:CGFloat) -> some View {
        ZStack(alignment:.bottomLeading) {
            AsyncSteamArt(appid:p.appid, kind:.hero) {
                ZStack { Color.gray.opacity(0.25); Image(systemName:"gamecontroller").font(.largeTitle).foregroundStyle(.secondary) }
            }
            LinearGradient(colors:[.black.opacity(0.8),.clear], startPoint:.bottom, endPoint:.top)
            SteamGameTitle(game:p.steamGame, height:height * 0.42, maxWidth:220, fallbackFont:.title2.bold())
                .foregroundStyle(.white).padding(12)
        }.frame(height:height).clipped()
        .overlay(alignment:.topTrailing) {
            if let fix = p.fix {
                Label(fix.kind.rawValue,systemImage:"wrench.and.screwdriver")
                    .font(.caption.weight(.semibold)).foregroundStyle(fix.kind.color)
                    .padding(.horizontal,9).padding(.vertical,7)
                    .background(Color.black.opacity(0.85),in:Capsule()).padding(10).allowsHitTesting(false)
            }
        }
    }
    private func card(_ p: CommunityDemoPost) -> some View {
        VStack(alignment:.leading, spacing:0) {
            hero(p,height:136)
            VStack(alignment:.leading, spacing:7) {
                HStack(alignment:.top) {
                    Text(p.title).font(.headline).lineLimit(2)
                    Spacer(minLength:4)
                    Text(p.fps + " FPS").font(.caption.weight(.semibold)).foregroundStyle(FPSDisplay.color(Double(p.fps))).fixedSize()
                }
                Label(p.author,systemImage:"person.crop.circle.fill").font(.caption).foregroundStyle(.secondary)
                HStack(spacing:5) {
                    tag(p.chip + " · " + p.memory)
                    tag(p.backend)
                }
                Text(p.resolution + " · " + p.game).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Text(p.note).font(.callout).foregroundStyle(.secondary).lineLimit(2).frame(minHeight:36,alignment:.topLeading)
                if let fix = p.fix {
                    Label(fix.resources.isEmpty ? "Written fix instructions" : "\(fix.resources.count) fix resources",systemImage:"link")
                        .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                } else {
                    Text("No additional fix").font(.caption).foregroundStyle(.secondary)
                }
                Divider()
                ViewThatFits(in: .horizontal) {
                    HStack(spacing:8) {
                        socialActions(p)
                        Spacer(minLength:2)
                        viewButton(p)
                    }
                    VStack(alignment:.leading, spacing:10) {
                        socialActions(p)
                        viewButton(p).frame(maxWidth:.infinity, alignment:.trailing)
                    }
                }
            }.padding(13)
        }.frame(maxWidth:.infinity,alignment:.leading)
         .background(VaultTheme.surface,in:RoundedRectangle(cornerRadius:12))
         .clipShape(RoundedRectangle(cornerRadius:12))
         .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(VaultTheme.stroke).allowsHitTesting(false))
    }
    private func socialActions(_ p: CommunityDemoPost) -> some View {
        let saved = p.saved == true
        return HStack(spacing: 8) {
            if p.likes > 0 {
                Label(String(p.likes), systemImage: "heart").foregroundStyle(.secondary)
                    .accessibilityLabel("\(p.likes) likes")
            }
            if p.views != nil { Label(String(p.views ?? 0), systemImage: "eye").foregroundStyle(.secondary) }
            if p.views != nil || p.downloads > 0 {
                Label(String(p.downloads), systemImage: "arrow.down.circle").foregroundStyle(.secondary)
                    .accessibilityLabel("\(p.downloads) downloads")
            }
            Button { recordActivity(p, kind: "bookmark", enabled: !saved) } label: {
                HStack(spacing:4) {
                Image(systemName: saved ? "bookmark.fill" : "bookmark")
                    .foregroundStyle(saved ? Color.accentColor : Color.primary)
                    .scaleEffect(saved && !reduceMotion ? 1.12 : 1)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: saved)
                    .frame(minWidth:18,minHeight:26)
                    .contentShape(Rectangle())
                if let count = p.saves { Text(String(count)).foregroundStyle(.secondary) }
                }
            }.buttonStyle(.plain).disabled(p.saved == nil || activityPending.contains(p.id))
                .help(saved ? "Remove from Saved" : "Save to account")
                .accessibilityLabel(saved ? "Remove from Saved" : "Bookmark preset")
        }.font(.system(size:14,weight:.medium)).fixedSize()
    }
    private func recordActivity(_ p: CommunityDemoPost, kind: String, enabled: Bool) {
        guard p.saved != nil, activityPending.insert(p.id).inserted else { return }
        let generation = feedGeneration
        Task {
            defer { activityPending.remove(p.id) }
            do {
                try await account.communityActivity(id:p.id, kind:kind, enabled:enabled)
                guard generation == feedGeneration, account.signedIn else { return }
                if kind == "bookmark", let index = localPosts.firstIndex(where: { $0.id == p.id }),
                   localPosts[index].saved != enabled {
                    localPosts[index].saved = enabled
                    if let count = localPosts[index].saves {
                        localPosts[index].saves = max(0, count + (enabled ? 1 : -1))
                    }
                }
                activityRevision += 1
                let revision = activityRevision
                do {
                    let posts = try await account.communityPosts()
                    if revision == activityRevision && generation == feedGeneration && account.signedIn { localPosts = posts; onlineError = "" }
                } catch {
                    if revision == activityRevision && generation == feedGeneration && account.signedIn {
                        onlineError = "Activity recorded. Refresh to see the latest counts."
                    }
                }
            } catch {
                guard generation == feedGeneration, account.signedIn else { return }
                let action = kind == "bookmark" ? (enabled ? "save bookmark" : "remove bookmark") : "record activity"
                if case CommunityAccount.ActivityError.rejected(let status) = error {
                    onlineError = "Could not \(action) (HTTP \(status)). Try again."
                } else {
                    onlineError = "Could not confirm the change. Refresh to check."
                }
            }
        }
    }
    private func viewButton(_ p: CommunityDemoPost) -> some View {
        Button("View preset") { route = .detail(p.id); recordActivity(p, kind: "view", enabled: true) }
            .buttonStyle(VaultActionStyle(primary: true)).fixedSize()
    }
    private func tag(_ s:String) -> some View {
        Text(s).font(.caption2.weight(.medium)).lineLimit(1).padding(.horizontal,7).padding(.vertical,4)
            .background(Color.primary.opacity(0.07),in:Capsule())
    }
    private func metric(_ title:String,_ value:String,_ icon:String) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Label(title,systemImage:icon).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold))
        }.padding(12).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .background(Color.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:8))
    }
    private func detail(_ p:CommunityDemoPost) -> some View {
        VStack(alignment:.leading,spacing:20) {
            hero(p,height:260).clipShape(RoundedRectangle(cornerRadius:10))
            Text(p.title).font(.title2.bold())
            Text("by " + p.author).foregroundStyle(.secondary)
            Text(p.note)
            VaultTileGrid(minimum: 150) {
                metric("Hardware",p.chip + " · " + p.memory,"desktopcomputer")
                metric("Graphics",p.backend,"cpu")
                metric("Resolution",p.resolution,"display")
                metric("Reported FPS",p.fps,"speedometer")
            }
            Divider()
            if let fix = p.fix { CommunityFixSection(fix:fix) }
            Label(p.configuration == nil ? "This older or notes-only post has no saved configuration. Create a starting point from its reported graphics and translation settings, then choose your local runner." : "Review the shared settings before saving. Unsupported or unavailable runners must be selected locally. Steam is not changed by importing.",systemImage:"shield.checkered").font(.callout).foregroundStyle(.secondary)

        }.padding(20).frame(maxWidth:.infinity,alignment:.leading)
        .background(VaultTheme.surface,in:RoundedRectangle(cornerRadius:14))
    }
}
