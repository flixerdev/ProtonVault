import SwiftUI

enum CommunityFixKind: String, CaseIterable, Identifiable, Codable {
    case required = "Fix"
    case included = "Mod"
    var id: String { rawValue }
    var color: Color { self == .required ? .orange : .blue }
}

struct CommunityResource: Identifiable, Codable {
    let id = UUID()
    enum CodingKeys: String, CodingKey { case title, url }
    let title: String
    let url: URL
    var domain: String { url.host ?? "" }
    static func validated(_ raw: String) -> URL? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.count <= 2048, !value.contains(where: { $0.isWhitespace || $0.isNewline }),
              let parts = URLComponents(string: value), parts.scheme?.lowercased() == "https",
              let host = parts.host, host.contains("."), parts.user == nil, parts.password == nil,
              parts.port == nil || parts.port == 443, let url = parts.url else { return nil }
        return url
    }
    var icon: String {
        if ["youtube.com","www.youtube.com","youtu.be"].contains(domain.lowercased()) { return "play.rectangle" }
        return "link"
    }
}

struct CommunityFix: Codable {
    let kind: CommunityFixKind
    let instructions: String
    let resources: [CommunityResource]
    static func sample(_ id: String, game: String) -> Self? {
        let kind: CommunityFixKind
        switch id {
        case "odyssey","deadspace": kind = .required
        case "hogwarts","unity": kind = .included
        case "rdr2","origins": kind = .required
        default: return nil
        }
        let query = game + " Apple silicon NotProton fixes"
        var video = URLComponents(string:"https://www.youtube.com/results")!
        video.queryItems = [URLQueryItem(name:"search_query",value:query)]
        let resources = [
            CommunityResource(title:"Example video search",url:video.url!),
            CommunityResource(title:"Example Steam discussion",url:URL(string:"https://steamcommunity.com/app/" + (id == "odyssey" ? "812140" : id == "deadspace" ? "1693980" : id == "hogwarts" ? "990080" : id == "unity" ? "289650" : id == "rdr2" ? "1174180" : "582160") + "/discussions/")!)
        ]
        return Self(kind:kind,instructions:"Illustrative fix notes only. These links lead to general resources, not a verified fix. Review compatibility and instructions before making changes.",resources:resources)
    }
}

struct CommunityFixSection: View {
    let fix: CommunityFix
    @Environment(\.openURL) private var openURL
    @State private var pending: CommunityResource?
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            Label(fix.kind.rawValue,systemImage:"wrench.and.screwdriver").font(.headline).foregroundStyle(fix.kind.color)
            Text(fix.instructions).font(.callout)
            ForEach(fix.resources) { resource in
                Button { pending = resource } label: {
                    HStack(spacing:10) {
                        Image(systemName:resource.icon).font(.title3).frame(width:26)
                        VStack(alignment:.leading,spacing:3) {
                            Text(resource.title).font(.callout.weight(.medium))
                            Text(resource.domain).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName:"arrow.up.right.square")
                    }.padding(10).frame(maxWidth:.infinity,alignment:.leading)
                    .background(Color.primary.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Label("Community links are unverified. Nothing is downloaded or run automatically.",systemImage:"shield").font(.caption).foregroundStyle(.secondary)
        }.padding(12).background(Color.primary.opacity(0.035),in:RoundedRectangle(cornerRadius:10))
        .alert("Open external website?",isPresented:Binding(get:{pending != nil},set:{if !$0 { pending = nil }}),presenting:pending) { resource in
            Button("Open in browser") { openURL(resource.url); pending = nil }
            Button("Cancel",role:.cancel) { pending = nil }
        } message: { resource in Text(resource.url.absoluteString) }
    }
}

enum CommunityResolution {
    static let options = [
        "640 × 480", "800 × 600", "1024 × 768", "1280 × 720 (720p)", "1280 × 800",
        "1366 × 768", "1440 × 900", "1600 × 900", "1680 × 1050",
        "1920 × 1080 (1080p)", "1920 × 1200", "2048 × 1152", "2304 × 1440",
        "2560 × 1080 (Ultrawide)", "2560 × 1440 (1440p)", "2560 × 1600",
        "2880 × 1800", "3024 × 1964", "3440 × 1440 (Ultrawide)", "3456 × 2234",
        "3840 × 1600", "3840 × 2160 (4K)", "3840 × 2400", "5120 × 1440 (Super ultrawide)",
        "5120 × 2880 (5K)", "6016 × 3384 (6K)", "7680 × 4320 (8K)", "Other / unlisted"
    ]
    static let defaultValue = "2560 × 1440 (1440p)"
}

struct CommunityShareDraft {
    let preset: Preset
    var game: Game { Game(id: preset.appid, name: preset.game_name) }
    var summary: PresetSummary { PresetSummary(preset) }

}

struct CommunityPublishDemo: View {
    let games: [Game]
    var draft: CommunityShareDraft? = nil
    let cancel: () -> Void
    let publish: (CommunityDemoPost) -> Void
    @State private var shareConfiguration = false
    @State private var hasFix = false
    @State private var kind = CommunityFixKind.required
    @State private var instructions = ""
    @State private var title = ""
    @State private var address = ""
    @State private var resources: [CommunityResource] = []
    @State private var postTitle = ""
    @State private var selectedGame: Game?
    @State private var gameQuery = ""
    @State private var remoteGames: [Game] = []
    @State private var searching = false
    @State private var searchError = false
    @State private var retrySearch = 0
    @State private var chip = "M4"
    @State private var memory = "16"
    @State private var backend = "DXMT"
    @State private var translation = "FEX"
    @State private var resolution = CommunityResolution.defaultValue
    @State private var fps = ""
    @State private var description = ""
    private var gameResults: [Game] {
        let q = clean(gameQuery)
        let local = games.filter { q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) || $0.id == q }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        var seen = Set<String>()
        let combined = (local + (q.isEmpty ? [] : remoteGames)).filter { seen.insert($0.id).inserted }
        return Array(combined.prefix(q.isEmpty ? 6 : 12))
    }
    private var game: Game? { selectedGame }
    private func clean(_ s:String) -> String { s.trimmingCharacters(in:.whitespacesAndNewlines) }
    private var validFPS: Bool { clean(fps).isEmpty || (Int(clean(fps)).map { (1...1000).contains($0) } ?? false) }
    private var validMemory: Bool { Int(clean(memory)).map { (1...1024).contains($0) } ?? false }
    private var canPublish: Bool {
        game != nil && (draft == nil || game?.id == draft?.preset.appid) && validFPS && validMemory && !clean(chip).isEmpty && CommunityResolution.options.contains(resolution) && !clean(postTitle).isEmpty &&
        (!hasFix || ((!clean(instructions).isEmpty || !resources.isEmpty) && clean(title).isEmpty && clean(address).isEmpty))
    }
    var body: some View {
        VStack(spacing:0) {
            header
            Divider()
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment:.leading,spacing:18) {
                        if proxy.size.width >= 880 {
                            HStack(alignment:.top,spacing:20) {
                                fields.frame(maxWidth:.infinity)
                                preview.frame(width:290)
                            }
                        } else {
                            fields
                            preview
                        }
                    }.padding(24).frame(maxWidth:1250,alignment:.leading)
                }.floatingScrollbar()
            }
            Divider()
            footer
        }.onAppear {
            guard let draft else { return }
            selectedGame = draft.game
            postTitle = draft.preset.name
            description = ""
            let graphics = draft.summary.graphics[0].value
            let emulator = draft.summary.cpu[0].value
            backend = ["DXMT","D3DMetal","DXVK","Automatic"].contains(graphics) ? graphics : "Other"
            translation = ["FEX","Rosetta","CrossArch","Automatic"].contains(emulator) ? emulator : "Other"
        }
    }
    private var header: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Button(action:cancel) { Label("Back to community",systemImage:"chevron.left") }.buttonStyle(VaultActionStyle())
                Spacer()
                Button(action:cancel) { Image(systemName:"xmark") }
                    .buttonStyle(VaultActionStyle()).accessibilityLabel("Close create preset").keyboardShortcut(.cancelAction)
            }
            HStack(alignment:.center,spacing:12) {
                Image(systemName:"square.and.pencil").font(.system(size:24,weight:.medium))
                    .foregroundStyle(Color.accentColor).frame(width:52,height:52)
                    .background(Color.accentColor.opacity(0.13),in:RoundedRectangle(cornerRadius:13))
                VStack(alignment:.leading,spacing:4) {
                    Text("Create preset").font(.system(size:27,weight:.bold))
                    Text("Share your game settings and performance.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
            }
        }.padding(.horizontal,24).padding(.vertical,14)
    }
    private var fields: some View {
        VStack(alignment:.leading,spacing:16) {
            section("Game & preset",icon:"gamecontroller") {
                gamePicker
                field("Preset title","e.g. Balanced 1440p",$postTitle)
                if let draft {
                    Toggle("Include supported captured settings", isOn: $shareConfiguration)
                    Text("Only the listed NotProton settings and compatibility tool identifier will be shared. Custom launch commands, paths, credentials, arguments and executable references are excluded. Review any notes you enter.")
                        .font(.caption).foregroundStyle(.secondary)
                    if shareConfiguration {
                        let config = CommunityConfiguration.capture(draft.preset)
                        Text(config.compatTool.isEmpty ? "No compatibility tool included" : config.compatTool)
                            .font(.caption).textSelection(.enabled)
                        Text(config.launchOptions.isEmpty ? "No supported explicit launch options captured" : config.launchOptions)
                            .font(.system(.caption, design:.monospaced)).textSelection(.enabled)
                    }
                }
                editor("Configuration notes","Describe graphics settings, launch options and what worked for you.",$description,minHeight:86)
            }
            section("Hardware & performance",icon:"speedometer") {
                HStack(alignment:.top,spacing:12) {
                    field("Apple chip","e.g. M4 Pro",$chip)
                    field("Unified memory (GB)","16",$memory)
                }
                HStack(alignment:.top,spacing:12) {
                    menu("Graphics",selection:$backend,options:["DXMT","D3DMetal","DXVK","Automatic","Other"])
                    menu("Translation",selection:$translation,options:["FEX","Rosetta","CrossArch","Automatic","Other"])
                }
                HStack(alignment:.top,spacing:12) {
                    menu("Resolution",selection:$resolution,options:CommunityResolution.options)
                    field("Average FPS · optional","60",$fps)
                }
                if !validFPS || !validMemory {
                    Label("Enter a positive whole number for FPS and memory.",systemImage:"exclamationmark.circle").font(.caption).foregroundStyle(.orange)
                }
            }
            section("Fixes & mods",icon:"wrench.and.screwdriver") {
                Toggle(isOn:$hasFix) {
                    VStack(alignment:.leading,spacing:4) {
                        Text("Include a fix or mod").font(.callout.weight(.semibold))
                        Text("Add instructions or links if the game needs extra steps.").font(.caption).foregroundStyle(.secondary)
                    }
                }.toggleStyle(.switch)
                if hasFix {
                    HStack(spacing:8) {
                        ForEach(CommunityFixKind.allCases) { item in
                            Button { kind = item } label: {
                                Label(item.rawValue,systemImage:item == .required ? "wrench" : "puzzlepiece.extension")
                                    .font(.callout.weight(.semibold)).frame(maxWidth:.infinity,minHeight:40)
                                    .foregroundStyle(kind == item ? Color.white : Color.primary)
                                    .background(kind == item ? Color.accentColor : Color.primary.opacity(0.06),in:RoundedRectangle(cornerRadius:9))
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityAddTraits(kind == item ? .isSelected : [])
                        }
                    }
                    editor("Instructions","Explain how to apply the fix or mod.",$instructions,minHeight:90)
                    field("Resource title","Video guide or mod page",$title)
                    field("Resource URL","https://…",$address)
                    HStack {
                        Text("\(resources.count)/5 links").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button { addResource() } label: { Label("Add link",systemImage:"plus") }
                            .buttonStyle(VaultActionStyle()).disabled(clean(title).isEmpty || CommunityResource.validated(address) == nil || resources.count >= 5)
                    }
                    if !address.isEmpty && CommunityResource.validated(address) == nil {
                        Text("Enter a valid HTTPS URL without embedded credentials.").font(.caption).foregroundStyle(.orange)
                    }
                    ForEach(resources) { resource in
                        HStack(spacing:10) {
                            Image(systemName:resource.icon).foregroundStyle(Color.accentColor)
                            VStack(alignment:.leading,spacing:3) {
                                Text(resource.title).lineLimit(1)
                                Text(resource.domain).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button { resources.removeAll { $0.id == resource.id } } label: { Image(systemName:"trash") }
                                .buttonStyle(VaultActionStyle()).accessibilityLabel("Remove "+resource.title)
                        }.padding(10).background(Color.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:9))
                    }
                    if !clean(title).isEmpty || !clean(address).isEmpty { Text("Add or clear the pending link before publishing.").font(.caption).foregroundStyle(.secondary) }
                }
            }
        }
    }
    private var gamePicker: some View {
        VStack(alignment:.leading,spacing:9) {
            fieldLabel("Game")
            if let game {
                HStack(spacing:12) {
                    GameArt(game:game,size:40)
                    VStack(alignment:.leading,spacing:4) {
                        Text(game.name).font(.callout.weight(.semibold)).lineLimit(2)
                        Text("Steam App ID "+game.id).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength:8)
                    if draft == nil {
                        Button("Change") { selectedGame = nil; gameQuery = ""; remoteGames = []; searchError = false }
                            .buttonStyle(VaultActionStyle())
                    }
                }.padding(10).background(Color.primary.opacity(0.055),in:RoundedRectangle(cornerRadius:10))
            } else {
                HStack(spacing:10) {
                    Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search Steam games, or paste a Steam app URL",text:$gameQuery).textFieldStyle(.plain)
                        .accessibilityLabel("Search Steam games")
                    if searching { ProgressView().controlSize(.small) }
                    if !gameQuery.isEmpty {
                        Button { gameQuery = ""; remoteGames = []; searchError = false } label: {
                            Image(systemName:"xmark.circle.fill").frame(width:30,height:30).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel("Clear game search")
                    }
                }.padding(.horizontal,12).frame(height:44)
                    .background(Color.primary.opacity(0.055),in:RoundedRectangle(cornerRadius:9))
                    .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(VaultTheme.stroke).allowsHitTesting(false))
                if clean(gameQuery).isEmpty {
                    if !gameResults.isEmpty { Text("Your library").font(.caption.weight(.medium)).foregroundStyle(.secondary) }
                    Text("Search the Steam Store for games you no longer have installed.").font(.caption).foregroundStyle(.secondary)
                } else if searchError {
                    Label("Steam search unavailable. Try again or choose a local result.",systemImage:"wifi.exclamationmark")
                        .font(.caption).foregroundStyle(.orange)
                    Button("Retry Steam search") { retrySearch += 1 }.buttonStyle(VaultActionStyle())
                } else if searching {
                    Text("Searching Steam…").font(.caption).foregroundStyle(.secondary)
                } else if clean(gameQuery).count < 2 {
                    Text("Enter at least two characters.").font(.caption).foregroundStyle(.secondary)
                } else if gameResults.isEmpty {
                    Text("No games found. Try a more specific title or Steam App ID.").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Select a result").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                }
                ForEach(gameResults) { result in
                    Button {
                        selectedGame = result
                        gameQuery = ""
                        remoteGames = []
                        searching = false
                    } label: {
                        HStack(spacing:10) {
                            GameArt(game:result,size:34)
                            VStack(alignment:.leading,spacing:3) {
                                Text(result.name).font(.callout.weight(.medium)).lineLimit(2)
                                Text(games.contains(where:{$0.id == result.id}) ? "Your library" : "Steam Store · "+result.id)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength:8)
                            Image(systemName:"plus.circle").foregroundStyle(Color.accentColor)
                        }.padding(8).frame(maxWidth:.infinity,alignment:.leading)
                            .background(Color.primary.opacity(0.035),in:RoundedRectangle(cornerRadius:8))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }.task(id: gameQuery+"|"+String(retrySearch)) {
            let query = clean(gameQuery)
            remoteGames = []
            searchError = false
            guard query.count >= 2, selectedGame == nil else { searching = false; return }
            searching = true
            do {
                try await Task.sleep(nanoseconds:400_000_000)
                let result = try await SteamStore.searchCatalog(query)
                guard !Task.isCancelled, clean(gameQuery) == query, selectedGame == nil else { return }
                remoteGames = result
                searching = false
            } catch {
                guard !Task.isCancelled, clean(gameQuery) == query, selectedGame == nil else { return }
                searchError = true
                searching = false
            }
        }
    }
    private var preview: some View {
        section("Live preview",icon:"eye") {
            if let game {
                ZStack(alignment:.bottomLeading) {
                    AsyncSteamArt(appid:game.id,kind:.hero) {
                        ZStack { Color.gray.opacity(0.2); Image(systemName:"gamecontroller").font(.largeTitle).foregroundStyle(.secondary) }
                    }
                    LinearGradient(colors:[.black.opacity(0.75),.clear],startPoint:.bottom,endPoint:.top)
                    SteamGameTitle(game:game,height:52,maxWidth:210,fallbackFont:.headline).foregroundStyle(.white).padding(10)
                }.frame(height:150).clipped().clipShape(RoundedRectangle(cornerRadius:10))
            }
            HStack(alignment:.top) {
                Text(clean(postTitle).isEmpty ? "Your preset title" : clean(postTitle)).font(.headline).lineLimit(2)
                Spacer(minLength:4)
                Text(clean(fps).isEmpty ? "— FPS" : clean(fps)+" FPS").font(.callout.weight(.semibold)).foregroundStyle(.green).fixedSize()
            }
            Label("Your Steam account",systemImage:"person.crop.circle.fill").font(.caption).foregroundStyle(.secondary)
            Text(clean(chip)+" · "+clean(memory)+" GB").font(.callout.weight(.medium))
            Text(backend+" · "+translation+" · "+clean(resolution)).font(.caption).foregroundStyle(.secondary)
            if hasFix { Label(kind.rawValue,systemImage:"wrench.and.screwdriver").font(.caption.weight(.semibold)).foregroundStyle(kind.color) }
            if !clean(description).isEmpty { Text(description).font(.callout).foregroundStyle(.secondary).lineLimit(4) }
            Divider()
            Label("Visible to signed-in community members.",systemImage:"lock.shield").font(.caption).foregroundStyle(.secondary)
        }
    }
    private var footer: some View {
        HStack(spacing:12) {
            if !canPublish { Text(hasFix && (!clean(title).isEmpty || !clean(address).isEmpty) ? "Add or clear the pending resource link." : hasFix && clean(instructions).isEmpty && resources.isEmpty ? "Add instructions or a resource link for your mod or fix." : "Check game, title, memory and FPS fields.").font(.caption).foregroundStyle(.secondary) }
            else { Label("Ready to publish",systemImage:"checkmark.circle.fill").font(.caption).foregroundStyle(.green) }
            Spacer(minLength:6)
            Button("Cancel",action:cancel).buttonStyle(VaultActionStyle())
            Button { submit() } label: { Label("Publish preset",systemImage:"arrow.up.right") }
                .buttonStyle(VaultActionStyle(primary:true)).disabled(!canPublish)
        }.padding(16).background(VaultTheme.surface)
    }
    private func addResource() {
        guard resources.count < 5, !clean(title).isEmpty, let url = CommunityResource.validated(address) else { return }
        resources.append(.init(title:String(clean(title).prefix(120)),url:url))
        title = ""; address = ""
    }
    private func submit() {
        guard canPublish, let game else { return }
        let fix = hasFix ? CommunityFix(kind:kind,instructions:String(instructions.prefix(4000)),resources:resources) : nil
        publish(CommunityDemoPost(id:UUID().uuidString,appid:game.id,game:game.name,title:String(clean(postTitle).prefix(120)),author:"Steam user",chip:clean(chip),memory:clean(memory)+" GB",backend:backend+" · "+translation,resolution:clean(resolution),fps:clean(fps).isEmpty ? "—" : clean(fps),note:clean(description).isEmpty ? "Community configuration." : String(description.prefix(2000)),likes:0,downloads:0,customFix:fix,configuration:shareConfiguration ? draft.map { CommunityConfiguration.capture($0.preset) } : nil))
    }
    private func section<Content:View>(_ title:String,icon:String,@ViewBuilder content:()->Content) -> some View {
        VStack(alignment:.leading,spacing:15) {
            Label(title,systemImage:icon).font(.headline)
            content()
        }.padding(18).frame(maxWidth:.infinity,alignment:.leading)
            .background(VaultTheme.surface,in:RoundedRectangle(cornerRadius:14))
            .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(VaultTheme.stroke).allowsHitTesting(false))
    }
    private func fieldLabel(_ title:String) -> some View {
        Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
    }
    private func field(_ label:String,_ placeholder:String,_ value:Binding<String>) -> some View {
        VStack(alignment:.leading,spacing:7) {
            fieldLabel(label)
            TextField(placeholder,text:value).textFieldStyle(.plain).font(.body)
                .padding(.horizontal,12).frame(height:40)
                .background(Color.primary.opacity(0.055),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(VaultTheme.stroke).allowsHitTesting(false))
                .accessibilityLabel(label)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private func menu(_ label:String,selection:Binding<String>,options:[String]) -> some View {
        VStack(alignment:.leading,spacing:7) {
            fieldLabel(label)
            Picker(label,selection:selection) { ForEach(options,id:\.self) { Text($0).tag($0) } }
                .labelsHidden().controlSize(.large)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private func editor(_ label:String,_ hint:String,_ value:Binding<String>,minHeight:CGFloat) -> some View {
        VStack(alignment:.leading,spacing:7) {
            fieldLabel(label)
            ZStack(alignment:.topLeading) {
                TextEditor(text:value).font(.body).scrollContentBackground(.hidden).padding(7).frame(minHeight:minHeight)
                    .accessibilityLabel(label)
                if value.wrappedValue.isEmpty {
                    Text(hint).font(.body).foregroundStyle(.secondary).padding(.horizontal,12).padding(.vertical,15).allowsHitTesting(false)
                }
            }.background(Color.primary.opacity(0.055),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(VaultTheme.stroke).allowsHitTesting(false))
        }
    }
}
