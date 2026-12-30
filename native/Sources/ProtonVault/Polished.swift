import SwiftUI
import Combine
import AppKit
import UniformTypeIdentifiers

private enum VaultStyle {
    static let blue = Color(red: 0.035, green: 0.51, blue: 1)
    static let surface = VaultTheme.surface
    static let canvas = VaultTheme.canvas
    static let stroke = VaultTheme.stroke
    static let corner: CGFloat = 11
}

struct PolishedVaultView: View {
    @EnvironmentObject private var menuRoute: VaultMenuRoute
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("ProtonVault.appearance") private var appearance = "system"
    @StateObject private var communityAccount = CommunityAccount()
    @AppStorage("ProtonVault.setupCompleted.v1") private var setupCompleted = false
    @State private var sidebarLimit = 12
    @State private var sidebarLoading = false
    @State private var sidebarViewport: CGFloat = 0
    @State private var integrationLibrary: [Game] = []
    @State private var integrationSearch = ""
    @State private var integrationFilter = "All"
    private var filteredIntegrationGames: [Game] {
        let installedIDs = Set(games.map(\.id))
        return integrationLibrary.filter { game in
            (integrationSearch.isEmpty || game.name.localizedCaseInsensitiveContains(integrationSearch) || game.id.contains(integrationSearch)) &&
            (integrationFilter == "All" || (integrationFilter == "Installed" && installedIDs.contains(game.id)) || (integrationFilter == "Enabled" && isManaged(game.id)) || (integrationFilter == "Disabled" && !isManaged(game.id)))
        }
    }
    @State private var managedIDs: Set<String> = []
    @State private var managementAccount = ""
    @State private var managementKnown = false
    @State private var bulkManagement: Bool? = nil
    @State private var bulkAccount = ""
    @State private var bulkIDs: Set<String> = []
    private func prepareBulkManagement(_ enabled: Bool) {
        bulkAccount = account
        bulkIDs = Set(games.filter { $0.id != "228980" }.map(\.id))
        bulkManagement = enabled
        showBulkManagement = true
    }
    @State private var showBulkManagement = false
    private func refreshManagement() {
        managementAccount = account
        integrationLibrary = Vault.integrationGames(user: account)
        if let ids = try? Vault.managedGames(user: account) { managedIDs = ids; managementKnown = true }
        else { managedIDs = []; managementKnown = false }
    }
    private func isManaged(_ id: String) -> Bool {
        installed && managementKnown && managementAccount == account && managedIDs.contains(id)
    }
    private func changeManagement(_ ids: Set<String>, enabled: Bool) {
        attempt {
            try Vault.setManagement(ids, user: account, enabled: enabled)
            refreshManagement()
            reloadLive()
        }
    }
    @State private var showSetup = false
    @State private var tourStep: Int? = nil
    @State private var communityDraft: CommunityShareDraft?
    @State private var games: [Game] = Vault.games()
    @State private var accounts: [String] = Vault.users()
    @State private var account: String = Vault.users().count == 1 ? Vault.users()[0] : ""
    @State private var presets: [Preset] = []
    @State private var expandedPresets: Set<UUID> = []
    @State private var selection: String? = "home"
    @State private var filter = ""
    @AppStorage("ProtonVault.libraryExpanded") private var libraryExpanded = true
    @AppStorage("ProtonVault.favoritesExpanded") private var favoritesExpanded = true
    @AppStorage("ProtonVault.sidebarCollapsed") private var sidebarCollapsed = false
    @AppStorage("ProtonVault.searchTipDismissed") private var searchTipDismissed = false
    @State private var globeMonitor: Any?

    @AppStorage("ProtonVault.hiddenGames") private var hiddenGameStorage = ""
    @AppStorage("ProtonVault.recentGames") private var recentGameStorage = ""
    @AppStorage("ProtonVault.favorites") private var favoriteStorage = ""
    @AppStorage("ProtonVault.activity") private var activityStorage = ""
    @State private var showPalette = false
    @State private var pendingCommand: WorkspaceCommand?
    @State private var pendingCaptureGame: String?

    @State private var tab = "Presets"
    @State private var storeData: [String: StoreSnapshot] = [:]
    @State private var storeLoading = false
    @State private var storeTask: Task<Void, Never>?

    @State private var noteDraft = ""
    @State private var editing: Preset?
    @State private var importedPost: CommunityDemoPost?
    @State private var importedID: UUID?
    @State private var applying: Preset?
    @State private var deleting: Preset?
    @State private var showApply = false
    @State private var showDelete = false
    @State private var toastQueue = ToastQueue()
    @State private var toastExpiryTask: Task<Void, Never>?
    @State private var didLoad = false
    @State private var installed = FileManager.default.fileExists(atPath: Vault.plugin.path)
    @State private var live: Preset?
    @State private var pendingUpdate: Preset?
    @State private var showUpdate = false
    @State private var liveError: String?
    @State private var liveFromDisk = false
    @State private var runnerDefaults: [String: [String: String]] = [:]
    @State private var liveTask: Task<Void, Never>?
    @State private var liveLoading = false
    @State private var observedSteamRunning = Vault.steamRunning
    @State private var liveKey = ""
    @State private var prefixStatus: LiveSteam.PrefixStatus?
    @State private var prefixStatusUnavailable = false
    @State private var prefixTask: Task<Void, Never>?
    @State private var prefixKey = ""
    @State private var prefixNextCheck = Date.distantPast
    @State private var prefixBusy = false
    @State private var applyBaseline: Preset?
    @State private var applyAccount = ""


    private var fullLibrary: [Game] {
        var indexed = Dictionary(uniqueKeysWithValues: games.filter { $0.id != "228980" }.map { ($0.id, $0) })
        for preset in presets where indexed[preset.appid] == nil && preset.appid != "228980" {
            indexed[preset.appid] = Game(id: preset.appid, name: preset.game_name)
        }
        return indexed.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private var hiddenGameIDs: Set<String> { Set(hiddenGameStorage.split(separator: ",").map(String.init)) }
    private var library: [Game] { fullLibrary.filter { !hiddenGameIDs.contains($0.id) } }
    private var hiddenGames: [Game] { fullLibrary.filter { hiddenGameIDs.contains($0.id) } }
    private func setHidden(_ game: Game, _ hidden: Bool) {
        var ids = hiddenGameIDs
        if hidden { ids.insert(game.id) } else { ids.remove(game.id) }
        hiddenGameStorage = ids.sorted().joined(separator: ",")
        if hidden && selection == game.id { selection = "home" }
        if hidden { notify("Presets are preserved. Restore this game in Overview → Settings → Hidden games.", title: game.name + " hidden", kind: .info) }
    }
    @ViewBuilder private var hiddenGamesControl: some View {
        if !hiddenGameIDs.isEmpty {
            HStack {
                Label("Hidden games", systemImage: "eye.slash")
                Spacer()
                Menu("\(hiddenGameIDs.count) hidden") {
                    ForEach(hiddenGames) { game in Button("Unhide " + game.name) { setHidden(game, false) } }
                    Divider()
                    Button("Unhide all") { hiddenGameStorage = "" }
                }.frame(maxWidth: 250)
            }
        }
    }
    private var selectedGame: Game? { library.first { $0.id == selection } }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                WindowDragArea().frame(height: 38)
                Button(action: toggleSidebar) {
                    HStack(spacing: 12) {
                        ProtonVaultBrandIcon(size: 32).frame(width: 34)
                        if !sidebarCollapsed {
                            Text("ProtonVault").font(.title3.weight(.semibold)).transition(.opacity)
                            Spacer(minLength: 0)
                            Image(systemName: "sidebar.left").foregroundStyle(.secondary)
                        }
                    }.frame(maxWidth: .infinity, alignment: sidebarCollapsed ? .center : .leading)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).keyboardShortcut("\\", modifiers: .command)
                    .help(sidebarCollapsed ? "Expand sidebar" : "Collapse sidebar")
                    .accessibilityLabel(sidebarCollapsed ? "Expand sidebar" : "Collapse sidebar")
                HStack(spacing: 8) {
                    Button { showPalette = true } label: {
                        Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.secondary).frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).keyboardShortcut("k", modifiers: .command)
                        .help("Command palette (⌘K)").accessibilityLabel("Command palette")
                    if !sidebarCollapsed {
                        TextField("Filter games", text: $filter).textFieldStyle(.plain)
                        if !filter.isEmpty {
                            Button { filter = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain)
                        }
                    }
                }.padding(4).background(Color.primary.opacity(sidebarCollapsed ? 0 : 0.06), in: RoundedRectangle(cornerRadius: 8))
                    .padding(.horizontal, 12).padding(.bottom, 12)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 3) {
                        if !sidebarCollapsed { Text("WORKSPACE").font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.horizontal, 10).padding(.bottom, 4) }
                        ForEach(WorkspaceDestination.workspace) { destination in
                            navRow(destination.title, symbol: destination.icon, id: destination.rawValue)
                        }
                        Divider().padding(.vertical, 8)
                        let pinned = filteredLibrary.filter { WorkspaceState.favorites(favoriteStorage).contains($0.id) }
                        if !pinned.isEmpty {
                            sidebarSection("FAVORITES", expanded: $favoritesExpanded)
                            if favoritesExpanded || !filter.isEmpty {
                                ForEach(pinned) { game in
                                    navRow(game.name, symbol: "gamecontroller", id: game.id, game: game)
                                        .contextMenu { gameQuickActions(game) }
                                }
                            }
                            Divider().padding(.vertical, 8)
                        }
                        sidebarSection("LIBRARY · \(library.count)", expanded: $libraryExpanded)
                        if libraryExpanded || !filter.isEmpty {
                            ForEach(Array(filteredLibrary.prefix(sidebarLimit))) { game in
                                navRow(game.name, symbol: "gamecontroller", id: game.id, game: game)
                                    .contextMenu { gameQuickActions(game) }
                            }
                            if filteredLibrary.count > sidebarLimit {
                                Group {
                                    if sidebarLoading {
                                        VaultLoadingView(title: "Loading games", message: "", compact: true)
                                    } else {
                                        Color.clear.frame(height: 8)
                                    }
                                }.frame(maxWidth: .infinity)
                                .background(GeometryReader { proxy in
                                    Color.clear.preference(key: SidebarEndPreference.self, value: proxy.frame(in: .named("sidebarViewport")).minY)
                                })
                                .task(id: sidebarLoading) {
                                    guard sidebarLoading else { return }
                                    do {
                                        try await Task.sleep(for: .milliseconds(650))
                                        try Task.checkCancellation()
                                        sidebarLimit += 12
                                    } catch {}
                                    sidebarLoading = false
                                }
                            }
                        }
                    }.padding(.horizontal, 12).floatingScrollbar()
                    .onChange(of: filter) { _ in sidebarLimit = 12; sidebarLoading = false }
                }
                .coordinateSpace(name: "sidebarViewport")
                .background(GeometryReader { proxy in
                    Color.clear.onAppear { sidebarViewport = proxy.size.height }
                        .onChange(of: proxy.size.height) { sidebarViewport = $0 }
                })
                .onPreferenceChange(SidebarEndPreference.self) { y in
                    if sidebarViewport > 0 && y >= 0 && y <= sidebarViewport - 8 && !sidebarLoading && filteredLibrary.count > sidebarLimit {
                        sidebarLoading = true
                    }
                }
                Divider()
                navRow(WorkspaceDestination.settings.title, symbol: WorkspaceDestination.settings.icon, id: WorkspaceDestination.settings.rawValue)
                    .padding(.horizontal, 12).padding(.top, 6)
                HStack(spacing: 8) {
                    Button(action: refresh) {
                        Image(systemName: "arrow.clockwise").frame(width: 32, height: 32)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                    }.buttonStyle(.plain).keyboardShortcut("r", modifiers: .command).help("Refresh library (⌘R)")
                    if !sidebarCollapsed {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(library.count) games · \(presets.count) presets").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                }.padding(12)
            }.frame(width: sidebarCollapsed ? 76 : 244)
                .clipped()
                .background(VaultTheme.sidebarBackground)
            Rectangle().fill(VaultStyle.stroke).frame(width: 1)
            Group {
                if selection == "favorites" { favoritesPage }
                else if selection == "all-presets" { allPresetsPage }
                else if selection == "activity" { activityPage }
                else if selection == "settings" { settingsPage }
                else if selection == "plugin" { pluginPage.padding(.top, 12) }
                else if selection == "community" { communityPage }
                else if let game = selectedGame { gamePage(game) }
                else { homePage.padding(.top, 12) }
            }.id(selection)
                .modifier(QuickPageAppearance())
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(VaultTheme.workspaceBackground)
        }
        .overlay(alignment: .bottom) {
            if let step = tourStep {
                HStack(spacing:16) {
                    Image(systemName:"sparkles").foregroundStyle(Color.blue)
                    VStack(alignment:.leading,spacing:5) {
                        Text(["Your library","Your presets","The community"][step]).font(.headline)
                        Text(["Choose a game in the sidebar to manage its configuration.","All Presets keeps your saved configurations together.","Discover and share presets when community access is available."][step]).font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Skip") { tourStep = nil }.buttonStyle(.plain)
                    Button(step == 2 ? "Finish" : "Next") {
                        if step == 2 { tourStep = nil }
                        else { tourStep = step+1; selection = step == 0 ? "all-presets" : "community" }
                    }.buttonStyle(.borderedProminent)
                }.padding(18).background(.regularMaterial,in:RoundedRectangle(cornerRadius:14)).padding(24)
            }
        }
        .overlay {
            if showSetup {
                SetupAssistant(account:communityAccount,finish:{ tour in
                    setupCompleted = true
                    refresh()
                    selection = "home"
                    withAnimation(reduceMotion ? nil : .easeInOut(duration:0.18)) { showSetup = false; tourStep = tour ? 0 : nil }
                },install:{installPlugin()})
                .transition(.opacity)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if !toastQueue.items.isEmpty {
                VaultToastStack(items: toastQueue.items, dismiss: { id in
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { toastQueue.dismiss(id) }; scheduleToastExpiry()
                })
            }
        }
        .tint(VaultStyle.blue)
        .preferredColorScheme(appearance == "light" ? .light : (appearance == "dark" ? .dark : nil))
        .ignoresSafeArea(.container, edges: .top)
        .onReceive(menuRoute.$request) { request in
            guard let request else { return }
            if editing != nil || showApply || showDelete || showUpdate || showPalette {
                notify("Finish the current action before opening another page.", kind: .warning)
                menuRoute.request = nil
                return
            }
            selection = request.destination
            if request.search { showPalette = true }
            menuRoute.request = nil
        }
        .onAppear {
            if globeMonitor == nil {
                globeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    guard event.keyCode == 40, event.modifierFlags.contains(.function),
                          event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty,
                          event.window?.isSheet != true, editing == nil, !showPalette else { return event }
                    showPalette = true
                    return nil
                }
            }
            guard !didLoad else { return }
            didLoad = true
            if SetupPolicy.shouldPresent(completed:setupCompleted,existingLibrary:FileManager.default.fileExists(atPath:Vault.store.path),existingPlugin:installed) { showSetup = true }
            else { setupCompleted = true }
            do { presets = try Vault.load() } catch { notify(error.localizedDescription) }
        }
        .onDisappear { if let globeMonitor { NSEvent.removeMonitor(globeMonitor) }; globeMonitor = nil }
        .onChange(of: communityAccount.signedIn) { signedIn in
            if !signedIn { communityDraft = nil }
        }
        .onChange(of: selection) { _ in
            tab = "Presets"
            liveTask?.cancel()
            prefixTask?.cancel()
            storeTask?.cancel()
            live = nil
            liveFromDisk = false
            liveError = nil
            liveLoading = false
            prefixStatus = nil
            prefixStatusUnavailable = false
            prefixKey = ""
            prefixBusy = false
            storeLoading = false
            if let game = selectedGame {
                rememberGame(game.id)
                noteDraft = UserDefaults.standard.string(forKey: "ProtonVault.notes.\(game.id)") ?? ""
            }
            if pendingCaptureGame != selection { pendingCaptureGame = nil }
        }
        .task(id: selection) {
            // Let the new page render before reading Steam or the store cache.
            try? await Task.sleep(nanoseconds: 80_000_000)
            guard !Task.isCancelled else { return }
            if selectedGame != nil { runnerDefaults = EditorRunner.installedDefaults() }
            reloadLive()
            reloadStore()
        }
        .onChange(of: account) { _ in pendingCaptureGame = nil; reloadLive() }
        .sheet(isPresented: $showPalette, onDismiss: {
            let command = pendingCommand
            pendingCommand = nil
            command?.perform()
        }) {
            WorkspacePalette(commands: workspaceCommands, cancel: { showPalette = false }, execute: {
                pendingCommand = $0
                showPalette = false
            })
        }
        .sheet(item: $editing) { preset in
            Editor(preset: preset, communityImport: importedID == preset.id) { changed in
                if presets.contains(where: { $0.id == changed.id }) {
                    pendingUpdate = changed
                    editing = nil
                    showUpdate = true
                } else {
                    persistPreset(changed)
                }
            } cancel: { editing = nil; importedPost = nil; importedID = nil }
            .overlay(alignment: .bottomTrailing) {
                if !toastQueue.items.isEmpty {
                    VaultToastStack(items: toastQueue.items, dismiss: { id in
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { toastQueue.dismiss(id) }; scheduleToastExpiry()
                    })
                }
            }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in refreshSteamLifecycle() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in refreshSteamLifecycle() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if selectedGame != nil { runnerDefaults = EditorRunner.installedDefaults() }
            refreshManagement()
            reloadLive()
        }
        .onChange(of: account) { _ in refreshManagement() }
        .onChange(of: selection) { value in if value == "plugin" { refreshManagement() } }
        .confirmationDialog("Change marker for installed games?", isPresented: $showBulkManagement) {
            Button(bulkManagement == true ? "Enable installed" : "Disable installed") {
                guard account == bulkAccount, let enabled = bulkManagement else { notify("Steam account changed. Please retry."); return }
                changeManagement(bulkIDs, enabled: enabled)
            }
        } message: { Text("Change the optional marker for \(bulkIDs.count) installed games in \(Vault.accountLabel(bulkAccount)).") }
        .task {
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 1_000_000_000) } catch { break }
                refreshSteamLifecycle()
            }
        }
        .task {
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 5_000_000_000) } catch { break }
                if selection == "plugin" { refreshManagement() }
                if editing == nil && !showPalette && !showApply && selectedGame != nil && !liveLoading { reloadLive() }
            }
        }
        .confirmationDialog("Replace saved preset?", isPresented: $showUpdate, titleVisibility: .visible) {
            Button("Save as new preset") {
                guard var copy = pendingUpdate else { return }
                copy.id = UUID()
                copy.name += " (copy)"
                persistPreset(copy)
                pendingUpdate = nil
            }
            Button("Replace existing preset", role: .destructive) {
                guard let changed = pendingUpdate else { return }
                persistPreset(changed)
                pendingUpdate = nil
            }
            Button("Cancel", role: .cancel) { pendingUpdate = nil }
        } message: {
            Text("Your original snapshot is protected. Replacing it requires confirmation.")
        }
        .confirmationDialog("Apply this preset?", isPresented: $showApply, titleVisibility: .visible) {
            Button("Apply Preset") {
                guard let p = applying else { return }
                attempt {
                    guard let baseline = applyBaseline, account == applyAccount,
                          selectedGame?.id == p.appid else { throw VaultFailure(message: "Selection changed. Review the preset again.") }
                    try Vault.applyPreset(p, user: account, expected: baseline)
                    recordActivity("Applied preset · " + p.game_name)
                    reloadLive()
                    notify("Compatibility tool and launch options saved. Reopen Steam; runner changes may require a manual prefix rebuild.", title: "Preset applied", kind: .success)
                }
            }
        } message: {
            Text(applyPreview)
        }
        .confirmationDialog("Delete this preset?", isPresented: $showDelete, titleVisibility: .visible) {
            Button("Delete preset", role: .destructive) {
                guard let p = deleting else { return }
                attempt {
                    let updated = presets.filter { $0.id != p.id }
                    try Vault.save(updated)
                    presets = updated
                    recordActivity("Deleted " + p.name + " · " + p.game_name)
                    notify("The saved preset was removed. Steam settings are unchanged.", title: "Preset deleted", kind: .success)
                }
            }
        } message: {
            Text("The saved preset will be deleted from ProtonVault. Steam's current settings will not change.")
        }
    }


    private func isFavorite(_ game: Game) -> Bool { WorkspaceState.favorites(favoriteStorage).contains(game.id) }
    private func toggleFavorite(_ game: Game) {
        favoriteStorage = WorkspaceState.toggle(game.id, in: favoriteStorage)
    }
    private func recordActivity(_ title: String) {
        activityStorage = WorkspaceState.record(title, in: activityStorage)
    }
    private var favoritesPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                pageTitle("Favorites", description: "Your pinned games")
                let pinned = library.filter { isFavorite($0) }
                if pinned.isEmpty { Text("Right-click a game to add it to Favorites.").foregroundStyle(.secondary) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 245), spacing: 16)], spacing: 12) {
                    ForEach(pinned) { game in
                        DashboardGameCard(game: game, count: presets.filter { $0.appid == game.id }.count) { selection = game.id }
                            .contextMenu { gameQuickActions(game) }
                    }
                }
            }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private var allPresetsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                pageTitle("All Presets", description: "Manage saved configurations across your library")
                if presets.isEmpty { Text("No saved presets yet.").foregroundStyle(.secondary) }
                ForEach(fullLibrary) { game in
                    let saved = presets.filter { $0.appid == game.id }
                    if !saved.isEmpty {
                        Text(game.name).font(.headline)
                        ForEach(saved) { p in
                            panel {
                                HStack {
                                    Button(p.name) { setHidden(game, false); selection = game.id }
                                        .buttonStyle(.plain).font(.callout.weight(.medium))
                                        .lineLimit(2).help("Open " + game.name)
                                    Spacer()
                                    Button("Copy") { copyOptions(p) }
                                    Button("Edit") { editing = p }
                                    Button("Export") { exportPreset(p) }
                                    Button("Delete", role: .destructive) { deleting = p; showDelete = true }
                                }
                            }
                        }
                    }
                }
            }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private var activityPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                pageTitle("Activity", description: "Recent local preset actions")
                let events = WorkspaceState.events(activityStorage)
                if events.isEmpty { Text("No activity recorded yet.").foregroundStyle(.secondary) }
                ForEach(events) { event in
                    panel {
                        HStack {
                            Image(systemName: "clock").foregroundStyle(.secondary)
                            Text(event.title)
                            Spacer()
                            Text(event.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private var settingsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                pageTitle("Settings", description: "Manage your ProtonVault experience.")
                settingsSection("Appearance", icon: "paintpalette") {
                    Text("Application theme").font(.callout.weight(.medium))
                    HStack(spacing: 12) {
                        ForEach(["system", "light", "dark"], id: \.self) { mode in
                            Button { appearance = mode } label: {
                                VStack(spacing: 10) {
                                    HStack(spacing: 4) {
                                        RoundedRectangle(cornerRadius: 4).fill(mode == "light" ? Color.gray.opacity(0.25) : Color.white.opacity(0.12)).frame(width: 22)
                                        VStack(spacing: 4) {
                                            RoundedRectangle(cornerRadius: 3).fill(VaultStyle.blue).frame(height: 8)
                                            ForEach(0..<2) { _ in RoundedRectangle(cornerRadius: 3).fill(mode == "light" ? Color.gray.opacity(0.25) : Color.white.opacity(0.14)) }
                                        }
                                    }.padding(8).frame(height: 58)
                                    .background(mode == "light" ? Color.white : Color(red: 0.06, green: 0.10, blue: 0.16), in: RoundedRectangle(cornerRadius: 6))
                                    Label(mode.capitalized, systemImage: appearance == mode ? "checkmark.circle.fill" : mode == "system" ? "desktopcomputer" : mode == "light" ? "sun.max" : "moon")
                                        .font(.callout.weight(.medium))
                                }.padding(10).frame(maxWidth: .infinity)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 9))
                                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(appearance == mode ? VaultStyle.blue : VaultStyle.stroke, lineWidth: appearance == mode ? 2 : 1))
                            }.buttonStyle(.plain).accessibilityAddTraits(appearance == mode ? .isSelected : [])
                        }
                    }
                    Divider()
                    settingsRow("Compact sidebar", detail: "Show navigation icons only.", icon: "sidebar.left") {
                        Toggle("Compact sidebar", isOn: $sidebarCollapsed).labelsHidden().toggleStyle(.switch)
                    }
                }
                settingsSection("Accounts & integrations", icon: "person.crop.circle") {
                    settingsRow("Local Steam account", detail: "Library and game configurations on this Mac.", icon: "person") {
                        Menu {
                            Button("Choose account") { account = "" }
                            ForEach(accounts, id: \.self) { value in Button(Vault.accountLabel(value)) { account = value } }
                        } label: { Text(account.isEmpty ? "Choose account" : Vault.accountLabel(account)).lineLimit(1) }
                        .menuStyle(.borderlessButton).frame(maxWidth: 240)
                    }
                    Divider()
                    settingsRow("Community Presets", detail: communityStatus, icon: "globe") {
                        if communityAccount.signedIn {
                            CommunityAccountMenu(account: communityAccount)
                        } else {
                            Button("Open Community") { selection = "community" }.buttonStyle(VaultActionStyle())
                        }
                    }
                    Divider()
                    settingsRow("Permissions & setup", detail: "Review access and replay onboarding.", icon: "shield") {
                        Button("Open setup") { showSetup = true; tourStep = nil }.buttonStyle(VaultActionStyle())
                    }
                    Divider()
                    settingsRow("NotProton integration", detail: "Manage compatibility integration.", icon: "puzzlepiece.extension") {
                        Button("Manage") { selection = "plugin" }.buttonStyle(VaultActionStyle())
                    }
                }
                settingsSection("Library & data", icon: "externaldrive") {
                    if !hiddenGameIDs.isEmpty { hiddenGamesControl; Divider() }
                    settingsRow("Export backup", detail: "Save your local presets to a JSON file.", icon: "square.and.arrow.up") {
                        Button("Export") { exportGlobal() }.buttonStyle(VaultActionStyle()).disabled(presets.isEmpty)
                    }
                    Divider()
                    settingsRow("Import presets", detail: "Restore or import existing configurations.", icon: "square.and.arrow.down") {
                        Button("Import") { importGlobal() }.buttonStyle(VaultActionStyle())
                    }
                }
                settingsSection("About", icon: "info.circle") {
                    HStack(spacing: 12) {
                        ProtonVaultBrandIcon(size: 48)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("ProtonVault").font(.headline)
                            Text((Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Development build") + ((Bundle.main.object(forInfoDictionaryKey: "ProtonVaultReleaseChannel") as? String).map { "-" + $0 } ?? "") + " · GPL-3.0").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Divider()
                    settingsRow("Releases and updates", detail: "View official GitHub releases.", icon: "arrow.triangle.2.circlepath") {
                        Button("View releases") { if let url = URL(string:"https://github.com/flixerdev/ProtonVault/releases") { NSWorkspace.shared.open(url) } }.buttonStyle(VaultActionStyle())
                    }
                    if let url = Bundle.main.url(forResource: "LICENSE", withExtension: "txt") {
                        Divider()
                        settingsRow("Open-source license", detail: "GNU General Public License v3.0.", icon: "doc.text") {
                            Button("View license") { NSWorkspace.shared.open(url) }.buttonStyle(VaultActionStyle())
                        }
                    }
                }
            }.frame(maxWidth: 850, alignment: .leading).padding(24).frame(maxWidth: .infinity, alignment: .center)
        }
    }
    private func settingsSection<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon).font(.headline).foregroundStyle(.primary)
            panel { VStack(alignment: .leading, spacing: 14) { content() } }
        }
    }
    private func settingsRow<Control: View>(_ title: String, detail: String, icon: String, @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 17)).foregroundStyle(.secondary).frame(width: 26)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.callout.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
            control()
        }.frame(minHeight: 44)
    }
    private func importGlobal() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.json]
        picker.allowsMultipleSelection = false
        guard picker.runModal() == .OK, let url = picker.url else { return }
        attempt {
            let incoming = try WorkspaceState.decodeImport(Data(contentsOf: url))
            if incoming.count == 1, var value = incoming.first {
                value.id = UUID()
                editing = value
                return
            }
            let alert = NSAlert()
            alert.messageText = "Import \(incoming.count) presets?"
            alert.informativeText = "Existing presets are preserved. No Steam settings will be changed."
            alert.addButton(withTitle: "Import")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            let updated = WorkspaceState.merge(presets, incoming: incoming)
            try Vault.save(updated)
            presets = updated
            recordActivity("Imported \(incoming.count) presets")
            notify("Existing presets were preserved.", title: "Vault imported", kind: .success)
        }
    }
    private func exportGlobal() {
        let picker = NSSavePanel()
        picker.allowedContentTypes = [.json]
        picker.nameFieldStringValue = "ProtonVault-backup.json"
        picker.message = "Launch options may contain private paths or credentials. Review before sharing."
        guard picker.runModal() == .OK, let url = picker.url else { return }
        attempt {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(presets).write(to: url, options: .atomic)
            recordActivity("Exported vault")
            notify("Your local preset backup is ready.", title: "Vault exported", kind: .success)
        }
    }

    private var filteredLibrary: [Game] {
        library.filter { game in
            filter.isEmpty || game.name.localizedCaseInsensitiveContains(filter) ||
            presets.contains { $0.appid == game.id && $0.name.localizedCaseInsensitiveContains(filter) }
        }
    }
    private func sidebarSection(_ title: String, expanded: Binding<Bool>) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { expanded.wrappedValue.toggle() }
        } label: {
            HStack {
                if !sidebarCollapsed { Text(title).font(.caption.weight(.semibold)); Spacer() }
                Image(systemName: expanded.wrappedValue ? "chevron.down" : "chevron.right").font(.caption.weight(.semibold))
            }.foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.horizontal, 10).padding(.vertical, 6)
            .contentShape(Rectangle())
        }.buttonStyle(.plain).help(title).accessibilityLabel(title)
    }
    private func toggleSidebar() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            if !sidebarCollapsed { filter = "" }
            sidebarCollapsed.toggle()
        }
    }
    private func navRow(_ title: String, symbol: String, id: String, game: Game? = nil, soon: Bool = false) -> some View {
        let active = selection == id
        return Button {
            selection = id
        } label: {
            HStack(spacing: 10) {
                Group {
                    if let game { GameArt(game: game, size: 26) }
                    else { Image(systemName: symbol).font(.system(size: 16, weight: .medium)) }
                }.frame(width: 28, height: 28)
                if !sidebarCollapsed {
                    Text(title).font(.callout.weight(active ? .semibold : .regular)).lineLimit(1)
                    Spacer(minLength: 0)
                    if soon { Text("Soon").font(.caption2.weight(.semibold)).foregroundStyle(active ? Color.white : VaultStyle.blue) }
                }
            }
            .padding(.horizontal, 9)
            .frame(maxWidth: .infinity, alignment: sidebarCollapsed ? .center : .leading)
            .frame(height: 39)
            .contentShape(Rectangle())
        }.buttonStyle(VaultNavigationStyle(selected: active))
            .accessibilityAddTraits(active ? .isSelected : [])
            .help(title).accessibilityLabel(title)
    }

    private func pageTitle(_ text: String, description: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text).font(.system(size: 26, weight: .semibold))
            Text(description).font(.body).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(VaultStyle.surface, in: RoundedRectangle(cornerRadius: VaultStyle.corner))
            .overlay(RoundedRectangle(cornerRadius: VaultStyle.corner).strokeBorder(VaultStyle.stroke))
    }

    private var homePage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !searchTipDismissed {
                    searchTip.transition(.opacity.combined(with: .move(edge: .top)))
                }
                dashboardHeader
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 12), count: 3), spacing: 12) {
                    metric("Installed games", value: String(games.filter { $0.id != "228980" }.count), symbol: "gamecontroller")
                    metric("Saved presets", value: String(presets.count), symbol: "square.stack.3d.up")
                    metric("Games with presets", value: String(Set(presets.map(\.appid)).count), symbol: "checkmark.circle")
                }
                dashboardLibrary
                Text("Settings").font(.title2.weight(.semibold))
                panel {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 12) {
                            Image(systemName: "puzzlepiece.extension").frame(width: 24).foregroundStyle(.secondary)
                            Text("Integration").font(.callout.weight(.medium))
                            Spacer()
                            Text(installed ? "Installed" : "Not installed").font(.callout).foregroundStyle(.secondary)
                            Button(installed ? "Reinstall" : "Install") { installPlugin() }
                                .buttonStyle(.bordered)
                        }.padding(.vertical, 12)
                        Divider()
                        HStack(spacing: 12) {
                            Image(systemName: "person.crop.circle").frame(width: 24).foregroundStyle(.secondary)
                            Text("Steam account").font(.callout.weight(.medium))
                            Spacer()
                            Picker("Steam account", selection: $account) {
                                Text("Choose account").tag("")
                                ForEach(accounts, id: \.self) { Text(Vault.accountLabel($0)).tag($0) }
                            }.labelsHidden().frame(maxWidth: 250)
                        }.padding(.vertical, 12)
                        Divider()
                        HStack(spacing: 12) {
                            Image(systemName: "paintbrush").frame(width: 24).foregroundStyle(.secondary)
                            Text("Appearance").font(.callout.weight(.medium))
                            Spacer()
                            Picker("Appearance", selection: $appearance) {
                                Text("System").tag("system")
                                Text("Light").tag("light")
                                Text("Dark").tag("dark")
                            }.labelsHidden().pickerStyle(.segmented).frame(width: 220)
                        }.padding(.vertical, 12)
                        if !hiddenGameIDs.isEmpty {
                            Divider()
                            HStack(spacing: 12) {
                                Image(systemName: "eye.slash").frame(width: 24).foregroundStyle(.secondary)
                                Text("Hidden games").font(.callout.weight(.medium))
                                Spacer()
                                Menu("\(hiddenGameIDs.count) hidden") {
                                    ForEach(hiddenGames) { game in Button("Unhide " + game.name) { setHidden(game, false) } }
                                    ForEach(hiddenGameIDs.subtracting(Set(hiddenGames.map(\.id))).sorted(), id: \.self) { id in
                                        Button("Unhide App " + id) { setHidden(Game(id:id,name:id), false) }
                                    }
                                    Divider()
                                    Button("Unhide all") { hiddenGameStorage = "" }
                                }.frame(maxWidth: 250)
                            }.padding(.vertical, 12)
                        }
                    }.padding(.vertical, -8)
                }
            }.padding(24).frame(maxWidth: 1100, alignment: .leading).frame(maxWidth: .infinity, alignment: .center).floatingScrollbar()
        }
    }

    private var recentGames: [Game] {
        recentGameStorage.split(separator: ",").compactMap { id in library.first { $0.id == String(id) } }
    }
    private func rememberGame(_ id: String) {
        var ids = recentGameStorage.split(separator: ",").map(String.init).filter { $0 != id }
        ids.insert(id, at: 0)
        recentGameStorage = ids.prefix(8).joined(separator: ",")
    }
    private var searchTip: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").font(.title2).foregroundStyle(VaultStyle.blue)
            VStack(alignment: .leading, spacing: 4) {
                Text("Quick Search").font(.callout.bold())
                Text("Search games, presets and actions with ⌘K or the sidebar search button.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button { withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { searchTipDismissed = true } } label: {
                Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).frame(width: 30, height: 30)
            }.buttonStyle(.plain).help("Dismiss this tip permanently").accessibilityLabel("Dismiss search tip")
        }.padding(13).background(VaultStyle.blue.opacity(0.07), in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(VaultStyle.blue.opacity(0.35)))
    }
    private var dashboardHeader: some View {
        Text("Library").font(.system(size: 26, weight: .semibold))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    private var dashboardLibrary: some View {
        let recent = recentGames
        let displayed = recent.isEmpty ? Array(library.prefix(6)) : Array(recent.prefix(6))
        return VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(recent.isEmpty ? "Games" : "Recently opened").font(.title2.weight(.semibold))
                Spacer()
                Button { showPalette = true } label: { Label("Browse", systemImage: "arrow.right") }.buttonStyle(VaultActionStyle())
            }
            if displayed.isEmpty {
                panel { Label("No games detected. Refresh your Steam library.", systemImage: "gamecontroller").foregroundStyle(.secondary) }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 245), spacing: 16)], spacing: 12) {
                    ForEach(displayed) { game in
                        DashboardGameCard(game: game, count: presets.filter { $0.appid == game.id }.count) { selection = game.id }
                            .contextMenu { gameQuickActions(game) }
                    }
                }
            }
        }
    }
    private func launchGame(_ game: Game) {
        if selectedGame?.id == game.id, let status = prefixStatus, status.inProgress || status.needsRebuild || status.rebuild == "failed" {
            notify("Review the NotProton prefix status before launching this game.", title: "Prefix requires attention", kind: .warning)
            return
        }
        guard games.contains(where: { $0.id == game.id }), SteamStore.valid(game.id),
              let url = URL(string: "steam://run/" + game.id) else { return }
        if !NSWorkspace.shared.open(url) { notify("Steam could not launch this game.") }
    }
    private func openSteam(_ game: Game) {
        if let url = URL(string: "steam://nav/games/details/" + game.id), !NSWorkspace.shared.open(url) {
            notify("Steam could not open this game page.")
        }
    }
    private func copyOptions(_ preset: Preset) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(preset.launch_options, forType: .string)
        notify("Paste them manually into Steam → Properties → General.", title: "Launch options copied", kind: .info)
    }
    private func captureQuick(_ game: Game) {
        guard !account.isEmpty else { notify("Select a Steam account in Overview first.", title: "Steam account required", kind: .warning); return }
        if selection == game.id, let live, live.appid == game.id, liveError == nil {
            var copy = live; copy.id = UUID(); editing = copy
        } else {
            pendingCaptureGame = game.id
            if selection == game.id { reloadLive() } else { selection = game.id }
        }
    }
    @ViewBuilder private func gameQuickActions(_ game: Game) -> some View {
        Button { toggleFavorite(game) } label: { Label(isFavorite(game) ? "Remove from Favorites" : "Add to Favorites", systemImage: isFavorite(game) ? "star.slash" : "star") }
        Button { selection = game.id; tab = "Presets" } label: { Label("View presets", systemImage: "square.stack.3d.up") }
        Button { launchGame(game) } label: { Label("Launch Game", systemImage: "play.fill") }.disabled(!games.contains { $0.id == game.id })
        Button { openSteam(game) } label: { Label("Open in Steam", systemImage: "arrow.up.right.square") }
        Divider()
        Button { captureQuick(game) } label: { Label("Capture current configuration", systemImage: "camera") }.disabled(account.isEmpty)
        Button { importPreset(for: game) } label: { Label("Import preset…", systemImage: "square.and.arrow.down") }
        Button { setHidden(game, true) } label: { Label("Hide game", systemImage: "eye.slash") }
        let saved = presets.filter { $0.appid == game.id }
        if saved.count == 1, let preset = saved.first {
            Button { sharePreset(preset) } label: { Label("Share to Community", systemImage: "square.and.arrow.up") }
        } else if !saved.isEmpty {
            Menu("Share to Community") {
                ForEach(saved) { p in Button(p.name) { sharePreset(p) } }
            }
        }
        if !saved.isEmpty {
            Menu("Copy launch options") {
                ForEach(saved) { p in Button(p.name) { copyOptions(p) } }
            }
            Menu("Edit preset") {
                ForEach(saved) { p in Button(p.name) { editing = p } }
            }
        }
    }
    private var workspaceCommands: [WorkspaceCommand] {
        var items: [WorkspaceCommand] = WorkspaceDestination.allCases.map { destination in
            .init(id: destination.rawValue, title: destination.title, subtitle: "Workspace", icon: destination.icon, keywords: "navigation " + (destination == .integration ? "NotProton plugin install" : ""), perform: { selection = destination.rawValue })
        }
        items.append(.init(id: "refresh", title: "Refresh library", subtitle: "Steam games and accounts", icon: "arrow.clockwise", keywords: "reload sync", perform: refresh))
        items.append(.init(id: "import-global", title: "Import preset", subtitle: "JSON file", icon: "square.and.arrow.down", keywords: "import", perform: importGlobal))
        items.append(.init(id: "export-global", title: "Export vault", subtitle: "All saved presets", icon: "square.and.arrow.up", keywords: "backup json", perform: exportGlobal))
        items.append(.init(id: "preview-notifications", title: "Preview notifications", subtitle: "Show sample notifications without changing anything", icon: "bell.badge", keywords: "test demo toast", perform: {
            notify("This is a sample confirmation.", title: "Preset saved · Preview", kind: .success)
            notify("This is a sample information message.", title: "Launch options copied · Preview", kind: .info)
            notify("This is a sample persistent warning.", title: "Prefix warning · Preview", kind: .warning)
        }))
        if let game = selectedGame {
            items.append(.init(id: "capture-current", title: "Capture current configuration", subtitle: game.name, icon: "camera", keywords: "save preset", perform: { captureQuick(game) }))
            items.append(.init(id: "import-current", title: "Import preset", subtitle: game.name, icon: "square.and.arrow.down", keywords: "json", perform: { importPreset(for: game) }))
        }
        let ordered = recentGames + library.filter { game in !recentGames.contains(game) }
        for game in ordered {
            items.append(.init(id: "game-" + game.id, title: game.name, subtitle: "Open game · " + String(presets.filter { $0.appid == game.id }.count) + " presets", icon: "gamecontroller", keywords: "library", perform: { selection = game.id }))
            if games.contains(where: { $0.id == game.id }) {
                items.append(.init(id: "launch-" + game.id, title: "Launch Game", subtitle: game.name, icon: "play.fill", keywords: "play start", perform: { launchGame(game) }))
            }
            items.append(.init(id: "steam-" + game.id, title: "Open in Steam", subtitle: game.name, icon: "arrow.up.right.square", keywords: "steam", perform: { openSteam(game) }))
        }
        for p in presets {
            items.append(.init(id: "edit-" + p.id.uuidString, title: "Edit " + p.name, subtitle: p.game_name, icon: "slider.horizontal.3", keywords: "preset configuration", perform: { editing = p }))
            items.append(.init(id: "copy-" + p.id.uuidString, title: "Copy " + p.name, subtitle: p.game_name, icon: "doc.on.doc", keywords: "launch options preset", perform: { copyOptions(p) }))
        }
        return items
    }

    private func metric(_ label: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 18, weight: .medium))
                    .foregroundStyle(VaultStyle.blue).frame(width: 30, height: 30)
                    .background(VaultStyle.blue.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
                Text(value).font(.system(size: 23, weight: .semibold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.65)
                Spacer(minLength: 0)
            }
            Text(label).font(.callout.weight(.medium)).foregroundStyle(.secondary)
                .lineLimit(2).frame(minHeight: 18, alignment: .topLeading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }.padding(12)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .background(VaultStyle.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(VaultStyle.stroke))
    }

    private var pluginPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                pageTitle("Integration", description: "NotProton plugin settings")
                settingsSection("Plugin", icon: "puzzlepiece.extension") {
                    settingsRow("ProtonVault", detail: installed ? "Installed" : "Not installed", icon: "puzzlepiece.extension") {
                        Button(installed ? "Reinstall" : "Install") { installPlugin() }
                            .buttonStyle(VaultActionStyle())
                    }
                    Text("Restart Steam after installing or updating the plugin.").font(.caption).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Installed games").font(.headline)
                        Spacer()
                        Text("\(managedIDs.count) of \(integrationLibrary.count) enabled").font(.caption).foregroundStyle(.secondary)
                    }
                    Text("The plugin is optional. You can apply presets without it.").font(.callout).foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        VaultSearchField(prompt: "Search games", text: $integrationSearch)
                        Picker("Filter", selection: $integrationFilter) {
                            ForEach(["All", "Enabled", "Disabled"], id: \.self) { Text($0) }
                        }.labelsHidden().pickerStyle(.segmented).controlSize(.large).frame(maxWidth: 240)
                        Menu("Actions") {
                            Button("Enable all") { prepareBulkManagement(true) }
                            Button("Disable all") { prepareBulkManagement(false) }
                        }.controlSize(.large).fixedSize().disabled(!installed || !managementKnown || observedSteamRunning)
                    }
                    if observedSteamRunning {
                        Text("Quit Steam to change plugin settings here.").font(.caption).foregroundStyle(.secondary)
                    } else if !managementKnown {
                        Text("Select a Steam account first.").font(.caption).foregroundStyle(.secondary)
                    }
                    panel {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            if filteredIntegrationGames.isEmpty {
                                Text("No games found.").foregroundStyle(.secondary).padding(10)
                            }
                            ForEach(filteredIntegrationGames) { game in
                                HStack(spacing: 12) {
                                    GameArt(game: game, size: 26)
                                    Text(game.name).font(.callout)
                                    Spacer()
                                    Toggle("Enable plugin for " + game.name, isOn: Binding(get: { isManaged(game.id) }, set: { changeManagement([game.id], enabled: $0) }))
                                        .labelsHidden().toggleStyle(.switch).controlSize(.small)
                                        .disabled(!installed || !managementKnown || observedSteamRunning)
                                }.padding(.vertical, 7)
                                if game.id != filteredIntegrationGames.last?.id { Divider() }
                            }
                        }
                    }
                }
            }.frame(maxWidth: 850, alignment: .leading).padding(24).frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private func sharePreset(_ preset: Preset) {
        communityDraft = CommunityShareDraft(preset: preset)
        selection = "community"
    }

    private func importCommunityPreset(_ post: CommunityDemoPost) {
        attempt {
            let configuration = post.configuration ?? CommunityConfiguration.reported(post.backend)
            let installedTools = Set(EditorRunner.installed().map(\.id))
            let value = try configuration.makePreset(appid: post.appid, game: post.game, title: post.title, installedTools: installedTools)
            importedPost = post
            importedID = value.id
            editing = value
        }
    }

    private var communityStatus: String {
        if !communityAccount.message.isEmpty { return communityAccount.message }
        if !communityAccount.signedIn { return "Sign in with Steam to discover and share presets." }
        return communityAccount.persistent ? "Stays signed in on this Mac until the session expires." : "Signed in until you quit ProtonVault."
    }

    private var communityPage: some View { CommunityDemoView(account:communityAccount,games:library, draft:$communityDraft, importPreset: importCommunityPreset) }

    private func gamePage(_ game: Game) -> some View {
        let saved = presets.filter { $0.appid == game.id }
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                gameHero(game)
                VStack(alignment: .leading, spacing: 20) {
                VaultTabBar(selection: $tab)

                prefixNotice(game)

                Group {
                if tab == "Presets" {
                    VStack(alignment: .leading, spacing: 15) {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 10) {
                                    presetHeading(saved.count)
                                    Spacer(minLength: 8)
                                    presetButtons(game)
                                }
                                VStack(alignment: .leading, spacing: 12) {
                                    presetHeading(saved.count)
                                    presetButtons(game)
                                }
                            }
                            if saved.isEmpty {
                                VStack(spacing: 10) {
                                    Image(systemName: "archivebox").font(.system(size: 30)).foregroundStyle(.secondary)
                                    Text("No saved presets").font(.headline)
                                    Text("Capture current Steam settings or import a preset.")
                                        .font(.callout).foregroundStyle(.secondary)
                                }.frame(maxWidth: .infinity).padding(.vertical, 35)
                            } else {
                                ForEach(saved) { p in presetCard(p) }
                            }
                    }
                } else if tab == "Configuration" {
                    panel {
                        VStack(alignment: .leading, spacing: 13) {
                            Text("Current Configuration").font(.title2.bold())
                            if liveFromDisk { Text("Last saved Steam configuration · unsaved changes may not appear yet").font(.caption).foregroundStyle(.secondary) }

                            if let live = live, live.appid == game.id {
                                Text("Compatibility tool").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                Text(PresetSummary.toolName(live.compat_tool)).font(.headline).textSelection(.enabled)
                                if let liveError { Label(liveError, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange) }
                                PresetSummaryView(preset: live)
                                Divider()
                                Text("Launch options").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                Text(live.launch_options.isEmpty ? "(empty)" : live.launch_options)
                                    .font(.system(.callout, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
                                Button { var copy = live; copy.id = UUID(); editing = copy } label: { Label("Save as Preset", systemImage: "plus") }
                                    .buttonStyle(VaultActionStyle(primary: true)).disabled(liveError != nil)
                            } else {
                                Text(liveError ?? "Select a Steam account to read the current configuration.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } else if tab == "Game Info" {
                    gameInfoPage(game, saved: saved)
                } else {
                    panel {
                        VStack(alignment: .leading, spacing: 13) {
                            Text("Notes").font(.title2.weight(.semibold))
                            Text("Notes are local and excluded from exports.")
                                .font(.callout).foregroundStyle(.secondary)
                            TextEditor(text: $noteDraft)
                                .font(.body).frame(minHeight: 220)
                                .padding(6).background(VaultStyle.canvas, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(VaultStyle.stroke))
                            HStack {
                                Text("\(noteDraft.count) / 10,000").font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Button("Save Notes") {
                                    UserDefaults.standard.set(noteDraft, forKey: "ProtonVault.notes.\(game.id)")
                                    notify("Your notes are saved locally.", title: "Notes saved", kind: .success)
                                }
                                .buttonStyle(VaultActionStyle(primary: true))
                                .disabled(noteDraft.count > 10_000)
                            }
                        }
                    }
                }
                }.id(tab).modifier(TabContentFade())

                }.padding(25).frame(maxWidth: 1100, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .center)
            }.frame(maxWidth: .infinity, alignment: .leading).floatingScrollbar()
        }
    }

    private func gameInfoPage(_ game: Game, saved: [Preset]) -> some View {
        let installed = games.contains { $0.id == game.id }
        return VStack(alignment: .leading, spacing: 16) {
            StoreInfoView(snapshot: storeData[game.id], loading: storeLoading) { reloadStore(force: true) }
            Text("Installation").font(.title2.weight(.semibold))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 12), count: 3), spacing: 12) {
                metric("Steam AppID", value: game.id, symbol: "number")
                metric("Saved presets", value: String(saved.count), symbol: "square.stack.3d.up")
                metric("Installation", value: installed ? "Detected" : "Not detected", symbol: "internaldrive")
            }
            panel {
                VStack(alignment: .leading, spacing: 14) {
                    Label("Library details", systemImage: "gamecontroller").font(.headline)
                    LabeledContent("Current runner", value: live.map { PresetSummary.toolName($0.compat_tool) } ?? "Unavailable")
                    Divider()
                    LabeledContent("Prefix status", value: prefixStatus.map { $0.inProgress ? "Rebuilding" : $0.needsRebuild ? "Rebuild required" : $0.rebuild == "failed" ? "Rebuild failed" : "No rebuild required" } ?? "Unavailable")
                }.font(.callout)
            }
            panel {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Game shortcuts", systemImage: "arrow.up.right.square").font(.headline)
                    HStack {
                        Button { if let url = URL(string: "steam://nav/games/details/" + game.id) { NSWorkspace.shared.open(url) } } label: { Label("Open in Steam", systemImage: "gamecontroller") }
                            .buttonStyle(VaultActionStyle(primary: true))
                        Button { if let url = URL(string: "https://store.steampowered.com/app/" + game.id) { NSWorkspace.shared.open(url) } } label: { Label("Store page", systemImage: "arrow.up.right") }
                            .buttonStyle(VaultActionStyle())
                    }
                }
            }
        }
    }

    private func gameHero(_ game: Game) -> some View {
        return ZStack(alignment: .bottomLeading) {
            AsyncSteamArt(appid: game.id, kind: .hero) {
                Color(red: 0.08, green: 0.15, blue: 0.25)
            }
            LinearGradient(stops: [.init(color: .black.opacity(0.08), location: 0), .init(color: .clear, location: 0.30), .init(color: .black.opacity(0.80), location: 0.82), .init(color: .black.opacity(0.95), location: 1)], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .bottom, spacing: 14) {
                GameArt(game: game, size: 62)
                VStack(alignment: .leading, spacing: 7) {
                    SteamGameTitle(game: game)
                    if let review = storeData[game.id]?.overall {
                        Label("\(review.percent)% positive · \(review.label)", systemImage: "hand.thumbsup.fill")
                            .font(.caption.weight(.semibold)).foregroundStyle(.white)
                    }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 8) {
                    Button { launchGame(game) } label: { Label("Launch Game", systemImage: "play.fill") }
                        .buttonStyle(VaultActionStyle(primary: true, accent: Color(red: 0.13, green: 0.55, blue: 0.30)))
                        .disabled(!games.contains { $0.id == game.id })
                        .help("Launch with current Steam settings")
                    Button { openSteam(game) } label: { Label("Open in Steam", systemImage: "arrow.up.right.square") }
                        .buttonStyle(VaultActionStyle(foreground: .white, neutralFill: .white.opacity(0.13)))
                }.fixedSize(horizontal: true, vertical: false)
            }.padding(22).foregroundStyle(.white)
        }.frame(height: 270).clipped()
            .overlay(alignment: .top) {
                WindowDragArea().frame(height: 32)
            }
    }

    private func presetHeading(_ count: Int) -> some View {
        HStack(spacing: 9) {
            Text("Presets").font(.title2.weight(.semibold))
            Text("\(count)")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(Color.primary.opacity(0.07), in: Capsule())
        }
    }

    private func presetButtons(_ game: Game) -> some View {
        HStack(spacing: 12) {
            Button { importPreset(for: game) } label: {
                Label("Import", systemImage: "square.and.arrow.down")
            }.buttonStyle(VaultActionStyle())
            Button { if let live, live.appid == game.id, liveError == nil { var copy = live; copy.id = UUID(); editing = copy } } label: {
                Label("Capture Current", systemImage: "plus")
            }.buttonStyle(VaultActionStyle(primary: true)).disabled(live == nil || liveError != nil || live?.appid != game.id)
                .help(liveError ?? "Save a verified current configuration as a new preset")
        }
    }

    private func presetCard(_ preset: Preset) -> some View {
        let state = presetState(preset)
        let appearance = presetAppearance(state)
        let matches = state == .applied
        let expanded = expandedPresets.contains(preset.id)
        let summary = PresetSummary(preset, installed: runnerDefaults)
        let currentSummary = liveError == nil && live?.appid == preset.appid ? live.map { PresetSummary($0) } : nil
        let currentSettings = currentSummary.map { $0.cpu + $0.graphics } ?? []
        return VStack(alignment: .leading, spacing: 16) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                    if expanded { expandedPresets.remove(preset.id) }
                    else { expandedPresets.insert(preset.id) }
                }
            } label: {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 12) {
                        presetGlyph(appearance.symbol, tint: appearance.tint)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(preset.name).font(.title3.bold())
                            Text(PresetSummary.toolName(preset.compat_tool))
                                .font(.callout).foregroundStyle(.secondary)
                            Label(appearance.title, systemImage: appearance.symbol)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(appearance.tint)

                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.down")
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(VaultStyle.blue)
                    }
                    VaultTileGrid(minimum: 135) {
                        ForEach(summary.cardSettings) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.label).font(.caption).foregroundStyle(.secondary)
                                Text(item.displayValue).font(.callout.weight(.semibold))
                                    .foregroundStyle(item.color)
                                if item.reference {
                                    Text("Runner reference").font(.caption2).foregroundStyle(.secondary)
                                }
                                if let current = currentSettings.first(where: { $0.label == item.label }),
                                          current.value != "Unknown", item.value != "Unknown", current.value != item.value {
                                    Label((liveFromDisk ? "Steam: " : "Current: ") + current.value, systemImage: "arrow.triangle.swap")
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(item.reference ? Color.secondary : Color.orange)
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(alignment: .leading) {
                                if ["Enabled", "Disabled", "Unknown"].contains(item.value) {
                                    RoundedRectangle(cornerRadius: 2).fill(item.color).frame(width: 3).padding(.vertical, 5)
                                }
                            }
                        }
                    }
                    Text(expanded ? "Hide full configuration" : "Show full configuration")
                        .font(.caption.weight(.medium)).foregroundStyle(VaultStyle.blue)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(expanded ? "Collapse " + preset.name : "Expand " + preset.name)
            if expanded {
                Divider()
                if !preset.compat_tool.isEmpty {
                    LabeledContent("Tool identifier", value: preset.compat_tool)
                        .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                }
                PresetSummaryView(preset: preset, resolved: summary)
                Divider()
                Text("Raw launch options").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(preset.launch_options.isEmpty ? "No launch options" : preset.launch_options)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
            }
            if liveFromDisk {
                Label("Reading saved Steam settings. Unsaved changes may not appear yet.", systemImage: "info.circle").font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack(alignment: .center, spacing: 12) {
                Text(summary.referenceTool.map { "Saved runner unavailable. Reference values use \($0)." } ?? appearance.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                presetActions(preset, state: state)
            }
        }
        .padding(18)
        .background(VaultStyle.canvas, in: RoundedRectangle(cornerRadius: 11))
        .background(appearance.tint.opacity(0.04), in: RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).fill(appearance.tint.opacity(matches ? 0.065 : 0.025)).allowsHitTesting(false))
        .overlay(RoundedRectangle(cornerRadius: 11)
            .strokeBorder(appearance.tint.opacity(matches ? 0.55 : 0.24), lineWidth: matches ? 1.5 : 1))
        .contextMenu { Button { sharePreset(preset) } label: { Label("Share to Community", systemImage: "square.and.arrow.up") } }
    }

    private func presetGlyph(_ symbol: String, tint: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 23, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: 52, height: 52)
            .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 11))
    }

    private func presetState(_ preset: Preset) -> ApplyToolState {
        if PresetSummary.runnerFamily(preset.compat_tool) != nil, runnerDefaults[preset.compat_tool] == nil {
            return .noRunner
        }
        return ApplyToolState.resolve(account: !account.isEmpty, runner: preset.compat_tool, running: observedSteamRunning, loading: liveLoading && live == nil, failed: liveError != nil, current: live?.appid == preset.appid ? live?.compat_tool : nil, optionsMatch: live.map { PresetSummary.equivalentOptions($0.launch_options, preset.launch_options) } ?? false, defaultsMatch: live.map { preset.matchesDefaults(of: $0) } ?? false)
    }

    private func presetAppearance(_ state: ApplyToolState) -> (title: String, symbol: String, tint: Color, detail: String) {
        switch state {
        case .applied:
            return (liveFromDisk ? "Matches saved Steam settings" : "Currently applied", "checkmark.circle.fill", .green, liveFromDisk ? "All saved settings match" : "All configuration settings match")
        case .optionsChanged:
            return ("Configuration differs", "arrow.left.arrow.right", .orange, "Launch options differ from this preset")
        case .defaultsChanged:
            return ("Runner defaults differ", "exclamationmark.triangle", .orange, "Review the captured runner defaults")
        case .ready:
            return ("Ready to apply", "square.stack.3d.up", VaultStyle.blue, "Different compatibility tool")
        case .steamOpen:
            return ("Steam must be closed", "lock", .secondary, "Quit Steam to switch compatibility tools")
        case .checking:
            return ("Checking configuration", "clock", .secondary, "Reading Steam settings")
        case .unavailable:
            return ("Configuration unavailable", "questionmark.circle", .secondary, "Steam settings could not be read")
        case .noAccount:
            return ("Select account", "person.crop.circle", .secondary, "Choose a Steam account to compare")
        case .noRunner:
            return ("Choose runner", "square.stack.3d.up", .secondary, "Select an installed compatibility tool in Edit.")
        }
    }

    private func presetActions(_ preset: Preset, state: ApplyToolState) -> some View {
        return HStack(spacing: 10) {
            Button {
                if state == .noRunner { editing = preset }
                else if state == .optionsChanged && observedSteamRunning { copyOptions(preset) }
                else if state == .defaultsChanged { expandedPresets.insert(preset.id) }
                else { applyBaseline = live; applyAccount = account; applying = preset; showApply = true }
            } label: {
                Label(state == .applied && liveFromDisk ? "Matches saved Steam settings" : (state == .ready || (state == .optionsChanged && !observedSteamRunning) ? "Apply Preset" : state.title), systemImage: state == .noRunner ? "pencil" : state == .applied ? "checkmark.circle" : state == .optionsChanged ? "doc.on.doc" : state == .defaultsChanged ? "exclamationmark.triangle" : "play")
            }
            .buttonStyle(VaultActionStyle(primary: state == .noRunner || state == .ready || state == .optionsChanged || state == .defaultsChanged))
            .disabled(state != .noRunner && state != .ready && state != .optionsChanged && state != .defaultsChanged)
            .help(state == .noRunner ? "Select an installed runner in Edit." : state == .optionsChanged && observedSteamRunning
                ? "Copy the saved launch options to paste into Steam."
                : account.isEmpty ? "Select a Steam account first" : "Quit Steam to apply the compatibility tool and launch options. Review both changes before confirming. Runner defaults are unchanged.")
            Menu {
                Button("Copy Launch Options") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(preset.launch_options, forType: .string)
                    notify("Paste into Steam → Properties → General → Launch Options.", title: "Launch options copied", kind: .info)
                }
                Button("Edit") { editing = preset }
                Button("Export…") { exportPreset(preset) }
                Button { sharePreset(preset) } label: { Label("Share to Community", systemImage: "square.and.arrow.up") }
                Divider()
                Button("Delete…", role: .destructive) {
                    deleting = preset
                    showDelete = true
                }
            } label: {
                Image(systemName: "ellipsis").frame(width: 36, height: 36).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
            }
            .menuStyle(.borderlessButton).fixedSize()
            .accessibilityLabel("More options for \(preset.name)")
        }.fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder private func prefixNotice(_ game: Game) -> some View {
        if let status = prefixStatus, String(status.appid) == game.id {
            if status.inProgress || status.needsRebuild || status.rebuild == "failed" {
                panel {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: status.inProgress ? "hourglass" : "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.orange).font(.title2)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(status.inProgress ? "Prefix rebuild in progress" : status.rebuild == "failed" ? "Prefix rebuild failed" : "Prefix rebuild required").font(.headline)
                            Text(status.running ? "Quit the game before rebuilding its prefix in NotProton." : "Check NotProton’s compatibility settings. Prefer Backup & Rebuild Prefix to preserve your existing prefix.")
                                .font(.callout).foregroundStyle(.secondary)
                            Text("ProtonVault never rebuilds or deletes your prefix.").font(.caption).foregroundStyle(.secondary)
                            Button("Open game in Steam") {
                                if let url = URL(string: "steam://nav/games/details/\(game.id)") { NSWorkspace.shared.open(url) }
                            }.buttonStyle(.bordered)
                        }
                        Spacer(minLength: 0)
                    }
                }
            } else if tab == "Configuration" {
                Label("NotProton reports no prefix rebuild required", systemImage: "checkmark.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }
        } else if prefixStatusUnavailable && tab == "Configuration" {
            Label("Prefix status unavailable. Check NotProton before launching after a tool change.", systemImage: "info.circle")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func reloadStore(force: Bool = false) {
        storeTask?.cancel()
        storeLoading = false
        guard let game = selectedGame else { return }
        if storeData[game.id] == nil { storeData[game.id] = SteamStore.cached(game.id) }
        if !force, let cached = storeData[game.id], cached.overall != nil, cached.details != nil, Date().timeIntervalSince(cached.fetched) < 21_600 { return }
        storeLoading = true
        storeTask = Task { @MainActor in
            let result = await SteamStore.fetch(game.id, force: force)
            guard !Task.isCancelled, selectedGame?.id == game.id else { return }
            if let result { storeData[game.id] = result }
            storeLoading = false
        }
    }

    private func refreshSteamLifecycle() {
        let running = Vault.steamRunning
        guard running != observedSteamRunning else { return }
        observedSteamRunning = running
        showApply = false
        applyBaseline = nil
        reloadLive()
    }
    private func reloadLive() {
        liveTask?.cancel()
        let steamWasRunning = Vault.steamRunning
        observedSteamRunning = steamWasRunning
        let key = account + ":" + (selectedGame?.id ?? "") + ":" + String(steamWasRunning)
        if key != prefixKey {
            prefixTask?.cancel()
            prefixKey = key
            prefixBusy = false
            prefixNextCheck = .distantPast
            prefixStatus = nil
            prefixStatusUnavailable = false
        }
        // Preserve the last verified snapshot during routine polling.
        // Clear it immediately when the account, game or Steam mode changes.
        if key != liveKey {
            liveKey = key
            live = nil
            liveFromDisk = false
            liveError = nil
        }
        liveLoading = false
        guard let game = selectedGame, !account.isEmpty else { return }
        let selectedAccount = account
        liveLoading = true
        liveTask = Task { @MainActor in
            do {
                let snapshot: Preset
                var diskFallback = false
                if steamWasRunning {
                    do { snapshot = try await LiveSteam.capture(game, user: selectedAccount) }
                    catch {
                        try Task.checkCancellation()
                        diskFallback = true
                        snapshot = try await Task.detached(priority: .utility) { try Vault.capture(game, user: selectedAccount) }.value
                    }
                } else {
                    snapshot = try await Task.detached(priority: .utility) { try Vault.capture(game, user: selectedAccount) }.value
                }
                guard !Task.isCancelled, liveKey == key, account == selectedAccount, selectedGame?.id == game.id else { return }
                guard Vault.steamRunning == steamWasRunning else { reloadLive(); return }
                if live?.appid != snapshot.appid || live?.game_name != snapshot.game_name ||
                    live?.launch_options != snapshot.launch_options || live?.compat_tool != snapshot.compat_tool ||
                    live?.executable_name != snapshot.executable_name || live?.default_snapshot != snapshot.default_snapshot {
                    live = snapshot
                }
                liveFromDisk = diskFallback
                if liveError != nil { liveError = nil }
                liveLoading = false
                if pendingCaptureGame == game.id {
                    pendingCaptureGame = nil
                    guard editing == nil else { return }
                    var copy = snapshot
                    copy.id = UUID()
                    editing = copy
                }
                if Vault.steamRunning && !prefixBusy && Date() >= prefixNextCheck {
                    prefixBusy = true
                    prefixTask = Task { @MainActor in
                        defer {
                            if !Task.isCancelled && prefixKey == key { prefixBusy = false }
                        }
                        do {
                            let status = try await LiveSteam.prefixStatus(game, user: selectedAccount)
                            guard !Task.isCancelled, liveKey == key, account == selectedAccount, selectedGame?.id == game.id, Vault.steamRunning == steamWasRunning else { return }
                            prefixStatus = status
                            prefixStatusUnavailable = false
                            prefixNextCheck = Date().addingTimeInterval(status.inProgress ? 3 : 15)
                        } catch {
                            guard !Task.isCancelled, liveKey == key, account == selectedAccount, selectedGame?.id == game.id else { return }
                            prefixStatus = nil
                            prefixStatusUnavailable = true
                            prefixNextCheck = Date().addingTimeInterval(30)
                        }
                    }
                } else if !Vault.steamRunning { prefixStatusUnavailable = true }
            } catch {
                guard !Task.isCancelled, liveKey == key, account == selectedAccount, selectedGame?.id == game.id else { return }
                let message = "Unable to verify current settings: " + error.localizedDescription
                live = nil
                liveFromDisk = false
                if liveError != message { liveError = message }
                liveLoading = false
                if pendingCaptureGame == game.id { pendingCaptureGame = nil; notify(message) }
            }
        }
    }
    private var applyPreview: String {
        guard let old = applyBaseline, let new = applying else { return "Current configuration unavailable." }
        let before = PresetSummary(old), after = PresetSummary(new)
        let oldSettings = before.cpu + before.graphics
        let differences = (after.cpu + after.graphics).compactMap { item -> String? in
            guard let prior = oldSettings.first(where: { $0.label == item.label }), prior.value != item.value else { return nil }
            return item.label + ": " + prior.value + " → " + item.value
        }
        return "Account: " + Vault.accountLabel(applyAccount) + "\nGame: " + new.game_name
            + "\nCompatibility tool: " + (old.compat_tool == new.compat_tool ? "Unchanged" : "\(old.compat_tool) → \(new.compat_tool)")
            + "\n" + differences.joined(separator: "\n")
            + "\nLaunch options before: " + (old.launch_options.isEmpty ? "(empty)" : old.launch_options)
            + "\nLaunch options after: " + (new.launch_options.isEmpty ? "(empty)" : new.launch_options)
            + "\n\nBackups are created before writing. Global runner defaults are unchanged. Tool changes may require a manual prefix rebuild."

    }

    private func persistPreset(_ changed: Preset) {
        attempt {
            var updated = presets.filter { $0.id != changed.id }
            updated.append(changed)
            try Vault.save(updated)
            presets = updated
            if importedID == changed.id, let post = importedPost, post.saved != nil || post.author == "MacGamingDB" {
                Task { do { try await communityAccount.communityActivity(id:post.id,kind:"import",enabled:true,source:post.author == "MacGamingDB" ? "macgamingdb" : "protonvault",gameId:post.appid) } catch { notify("Preset saved locally, but the import counter could not synchronize.",title:"Community",kind:.success) } }
            }
            importedPost = nil; importedID = nil
            editing = nil
            recordActivity("Saved " + changed.name + " · " + changed.game_name)
            notify("Your configuration is saved locally.", title: "Preset saved", kind: .success)
        }
    }
    private func refresh() {
        if selectedGame != nil { runnerDefaults = EditorRunner.installedDefaults() }
        SteamArtwork.invalidate()
        menuRoute.reload()
        games = Vault.games()
        accounts = Vault.users()
        if !account.isEmpty && !accounts.contains(account) { account = "" }
        installed = FileManager.default.fileExists(atPath: Vault.plugin.path)
        refreshManagement()
        reloadLive()
    }
    private func notify(_ message: String, title: String = "Action unsuccessful", kind: ToastKind = .error) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
            toastQueue.add(kind, title: title, message: message)
        }
        scheduleToastExpiry()
    }
    private func scheduleToastExpiry() {
        toastExpiryTask?.cancel()
        guard let deadline = toastQueue.items.compactMap({ item in
            item.kind.duration.map { item.created.addingTimeInterval($0) }
        }).min() else { return }
        toastExpiryTask = Task { @MainActor in
            let delay = max(0, deadline.timeIntervalSinceNow)
            do { try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000) + 1_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.20)) { toastQueue.expire(at: Date()) }
            scheduleToastExpiry()
        }
    }
    private func attempt(_ action: () throws -> Void) {
        do { try action() } catch { notify(error.localizedDescription) }
    }
    private func installPlugin() {
        attempt {
            try Vault.install()
            installed = true
            notify("Restart Steam to load the ProtonVault marker.", title: "Plugin installed", kind: .warning)
        }
    }
    private func importPreset(for game: Game) {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.json]
        picker.allowsMultipleSelection = false
        guard picker.runModal() == .OK, let url = picker.url else { return }
        attempt {
            let bytes = try Data(contentsOf: url)
            guard bytes.count <= 262_144 else { throw VaultFailure(message: "Preset file is too large.") }
            var value = try JSONDecoder().decode(Preset.self, from: bytes)
            try Vault.validatePreset(value, appid: game.id)
            value.id = UUID()
            editing = value
        }
    }
    private func exportPreset(_ preset: Preset) {
        let picker = NSSavePanel()
        picker.allowedContentTypes = [.json]
        picker.nameFieldStringValue = "ProtonVault-\(preset.appid).json"
        picker.message = "Launch options may contain private paths or credentials. Review before sharing."
        guard picker.runModal() == .OK, let url = picker.url else { return }
        attempt {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(preset).write(to: url, options: .atomic)
            notify("Your JSON file is ready to share.", title: "Preset exported", kind: .success)
        }
    }
}

private struct SidebarEndPreference: PreferenceKey {
    static var defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = min(value, nextValue()) }
}
