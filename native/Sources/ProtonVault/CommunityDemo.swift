import SwiftUI

struct CommunityDemoPost: Identifiable, Decodable {
    enum CodingKeys: String, CodingKey { case id, appid, game, title, author, chip, memory, backend, resolution, fps, note, likes, downloads, customFix, configuration }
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
    @State private var chip = "All chips"
    @State private var backend = "All backends"
    @AppStorage("ProtonVault.communityDemoLikes") private var liked = ""
    @AppStorage("ProtonVault.communityDemoFavorites") private var favorites = ""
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
            (tab != "Saved" || WorkspaceState.favorites(favorites).contains(p.id)) &&
            (search.isEmpty || [p.game,p.title,p.author,p.chip,p.backend,p.note].joined(separator:" ").localizedCaseInsensitiveContains(search))
        }
        if tab == "Trending" { return list.sorted { $0.likes > $1.likes } }
        if tab == "Latest" { return list }
        return list
    }
    var body: some View {
        VStack(spacing:0) {
            switch account.signedIn ? (draft == nil ? route : .create) : .feed {
            case .feed:
                feedHeader
                Divider()
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        filters
                        if visible.isEmpty {
                            VStack(spacing:10) {
                                Image(systemName:"magnifyingglass").font(.largeTitle).foregroundStyle(.secondary)
                                Text(localPosts.isEmpty ? "No community configurations yet" : "No matching configurations").font(.headline)
                                if localPosts.isEmpty { Text(account.signedIn ? "No posts available. Refresh to retry." : "Sign in with Steam to access Community Presets.").foregroundStyle(.secondary) } else { Button("Reset filters") { resetFilters() }.buttonStyle(VaultActionStyle()) }
                            }.frame(maxWidth:.infinity).padding(40)
                        } else {
                            LazyVGrid(columns:[GridItem(.adaptive(minimum:290),spacing:16,alignment:.top)],spacing:16) {
                                ForEach(visible) { post in card(post) }
                            }
                        }
                    }.padding(24).frame(maxWidth:1250,alignment:.leading)
                }.floatingScrollbar()
            case .detail(let id):
                if let post = localPosts.first(where: { $0.id == id }) {
                    detailPage(post)
                } else {
                    Button("Back to community") { route = .feed }.buttonStyle(VaultActionStyle())
                }
            case .create:
                CommunityPublishDemo(games:games, draft:draft, cancel:{ draft = nil; route = .feed }) { post in
                    guard !publishing else { return }
                    publishing = true
                    onlineError = ""
                    Task {
                        defer { publishing = false }
                        do {
                            try await account.publishCommunity(post)
                            draft = nil
                            resetFilters()
                            tab = "Latest"
                            route = .feed
                            await refreshOnline()
                        } catch let error as VaultFailure { onlineError = error.localizedDescription }
                        catch { onlineError = "Publishing failed. Check your connection or sign in again." }
                    }
                }
            }
            if publishing { VaultLoadingView(title:"Publishing preset", message:"Please wait while ProtonVault saves your configuration.").padding() }
            if !onlineError.isEmpty { Text(onlineError).foregroundStyle(.secondary).padding() }
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .overlay {
            VaultLoadingOverlay(active: account.busy && !account.signedIn, title: "Signing in with Steam", message: account.message + "\nPlease wait for ProtonVault to finish connecting your account.", cancel: { account.cancel() })
        }
        .task(id: account.signedIn) { await refreshOnline() }
    }
    private func refreshOnline() async {
        localPosts = []
        onlineError = ""
        guard account.signedIn else { return }
        do { localPosts = try await account.communityPosts() }
        catch { onlineError = "Online community unavailable. Check your connection or sign in again." }
    }
    private func resetFilters() {
        search = ""; chip = "All chips"; backend = "All backends"; tab = "Discover"
    }
    private var feedHeader: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(alignment:.center) {
                VStack(alignment:.leading,spacing:4) {
                    Text("Community").font(.system(size:29,weight:.bold))
                    Text("Discover configurations shared by Mac gamers.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer(minLength:8)
                if account.signedIn {
                    HStack(spacing: 10) {
                        AsyncImage(url: account.avatarURL) { image in image.resizable().scaledToFill() } placeholder: { Image(systemName: "person.crop.circle.fill").resizable().foregroundStyle(.secondary) }.frame(width: 36, height: 36).clipShape(Circle())
                        VStack(alignment: .leading, spacing: 3) {
                            Text(account.username ?? "Steam account").font(.callout.weight(.semibold)).lineLimit(1)
                            Button("Sign out") { account.signOut() }.buttonStyle(.plain).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } else if account.busy {
                    Button("Cancel sign-in") { account.cancel() }.buttonStyle(VaultActionStyle())
                } else {
                    Button { account.signIn() } label: { Label("Sign in with Steam",systemImage:"person.crop.circle") }.buttonStyle(VaultActionStyle())
                }
                Button { Task { await refreshOnline() } } label: { Label("Refresh",systemImage:"arrow.clockwise") }.buttonStyle(VaultActionStyle()).disabled(!account.signedIn)
                Button { route = .create } label: { Label("Create",systemImage:"plus") }.buttonStyle(VaultActionStyle(primary:true)).disabled(!account.signedIn)
            }
            if !account.message.isEmpty { Text(account.message).font(.callout).foregroundStyle(.secondary) }
            HStack {
                Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                TextField("Search games, configurations or creators",text:$search).textFieldStyle(.plain)
                if !search.isEmpty {
                    Button { search = "" } label: { Image(systemName:"xmark.circle.fill").frame(width:30,height:30).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("Clear search")
                }
            }.padding(.horizontal,12).frame(height:42).background(VaultTheme.surface,in:RoundedRectangle(cornerRadius:10))
            HStack(spacing:5) {
                ForEach(["Discover","Trending","Latest","Fixes & Mods","Saved"],id:\.self) { name in
                    Button { tab = name } label: {
                        Text(name).font(.callout.weight(.medium)).lineLimit(1)
                            .frame(maxWidth:.infinity,minHeight:40)
                            .foregroundStyle(tab == name ? Color.white : Color.primary)
                            .background(tab == name ? Color.accentColor : Color.clear,in:RoundedRectangle(cornerRadius:8))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(tab == name ? .isSelected : [])
                }
            }.padding(5).background(VaultTheme.surface,in:RoundedRectangle(cornerRadius:12))
        }.padding(.horizontal,24).padding(.top,18).padding(.bottom,14)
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
            Text("\(visible.count) configurations").font(.caption).foregroundStyle(.secondary)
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
            hero(p,height:148)
            VStack(alignment:.leading, spacing:9) {
                HStack(alignment:.top) {
                    Text(p.title).font(.headline).lineLimit(2)
                    Spacer(minLength:4)
                    Text(p.fps + " FPS").font(.caption.weight(.semibold)).foregroundStyle(.green).fixedSize()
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
        HStack(spacing:6) {
            Button { liked = WorkspaceState.toggle(p.id,in:liked) } label: {
                Label(String(p.likes + (WorkspaceState.favorites(liked).contains(p.id) ? 1 : 0)), systemImage:WorkspaceState.favorites(liked).contains(p.id) ? "heart.fill":"heart")
                    .foregroundStyle(WorkspaceState.favorites(liked).contains(p.id) ? Color.pink : Color.primary)
                    .padding(.horizontal,9).frame(minHeight:38)
                    .background(Color.primary.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(true).help("Online likes not enabled").accessibilityLabel("Like preset")
            Label(String(p.downloads),systemImage:"arrow.down.circle")
                .foregroundStyle(.secondary).padding(.horizontal,4).frame(minHeight:38)
            Button { favorites = WorkspaceState.toggle(p.id,in:favorites) } label: {
                Image(systemName:WorkspaceState.favorites(favorites).contains(p.id) ? "bookmark.fill":"bookmark")
                    .frame(width:38,height:38)
                    .background(Color.primary.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).help("Save locally").accessibilityLabel("Bookmark preset")
        }.font(.system(size:14,weight:.medium)).fixedSize()
    }
    private func viewButton(_ p: CommunityDemoPost) -> some View {
        Button { route = .detail(p.id) } label: {
            Text("View preset").font(.system(size:13,weight:.semibold))
                .padding(.horizontal,12).frame(minHeight:38)
                .foregroundStyle(.white)
                .background(Color(red:0.035,green:0.51,blue:1),in:RoundedRectangle(cornerRadius:8))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).fixedSize()
    }
    private func tag(_ s:String) -> some View {
        Text(s).font(.caption2.weight(.medium)).lineLimit(1).padding(.horizontal,7).padding(.vertical,4)
            .background(Color.primary.opacity(0.07),in:Capsule())
    }
    private func metric(_ title:String,_ value:String,_ icon:String) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Label(title,systemImage:icon).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold))
        }.padding(16).frame(maxWidth:.infinity,alignment:.leading)
        .background(Color.primary.opacity(0.055),in:RoundedRectangle(cornerRadius:10))
    }
    private func detail(_ p:CommunityDemoPost) -> some View {
        VStack(alignment:.leading,spacing:20) {
            hero(p,height:260).clipShape(RoundedRectangle(cornerRadius:10))
            Text(p.title).font(.title2.bold())
            Text("by " + p.author).foregroundStyle(.secondary)
            Text(p.note)
            LazyVGrid(columns:[GridItem(.adaptive(minimum:150),spacing:12)],spacing:12) {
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
