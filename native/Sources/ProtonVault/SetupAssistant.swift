import SwiftUI
import AppKit

enum SetupPolicy {
    static func shouldPresent(completed: Bool, existingLibrary: Bool, existingPlugin: Bool) -> Bool {
        !completed && !existingLibrary && !existingPlugin
    }
}

struct SetupAssistant: View {
    @ObservedObject var account: CommunityAccount
    let finish: (Bool) -> Void
    let install: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    @State private var games = 0
    @State private var steam = false
    @State private var plugin = false
    @State private var notProton = false
    @State private var scanned = false
    @State private var scanning = false
    private let steps = ["Welcome","Environment","Permissions","Community","Ready"]
    private func scan() {
        guard !scanning else { return }
        scanning = true
        Task {
            let result = await Task.detached {
                (Vault.games().count, FileManager.default.fileExists(atPath:Vault.steam.path), FileManager.default.fileExists(atPath:Vault.plugin.path), FileManager.default.fileExists(atPath:Vault.plugin.deletingLastPathComponent().deletingLastPathComponent().path))
            }.value
            games = result.0; steam = result.1; plugin = result.2; notProton = result.3
            scanned = true; scanning = false
        }
    }
    private func move(_ next: Int) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration:0.25)) { page = next }
        if next == 1 && !scanned { scan() }
    }
    var body: some View {
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:18) {
                VaultLoadingView(title:"ProtonVault",message:"Your games. Your configuration.").frame(maxWidth:240)
                ForEach(steps.indices,id:\.self) { i in
                    HStack(spacing:12) {
                        ZStack {
                            Circle().fill(i == page ? Color.blue : Color.white.opacity(0.08)).frame(width:26,height:26)
                            if i < page { Image(systemName:"checkmark").font(.caption.weight(.semibold)) }
                            else { Text(String(i+1)).font(.caption.weight(.semibold)) }
                        }
                        Text(steps[i]).font(.callout.weight(i == page ? .semibold : .regular))
                    }.foregroundStyle(i <= page ? Color.white : Color.white.opacity(0.55))
                }
                Spacer()
                Text("Designed for macOS\nBuilt by Flixer").font(.caption).foregroundStyle(.white.opacity(0.55))
            }.padding(28).frame(width:300).frame(maxHeight:.infinity,alignment:.topLeading)
                .background(LinearGradient(colors:[Color(red:0.09,green:0.20,blue:0.33),Color(red:0.06,green:0.09,blue:0.14)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .environment(\.colorScheme,.dark)
            Divider()
            VStack(alignment:.leading,spacing:20) {
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        switch page {
                        case 0:
                            heading("Make every game your own.","A better way to manage your Windows gaming experience on Mac.")
                            row("square.stack","Personal presets","Save and switch configurations per game.")
                            row("shippingbox","Compatibility tools","Manage your NotProton environment.")
                            row("globe","Community presets","Discover and share configurations.")
                        case 1:
                            heading("Your gaming environment","Discover installed games and integrations without changing your files.")
                            row("gamecontroller","Steam",scanned ? (steam ? "\(games) games detected" : "Steam library not found") : "Checking…")
                            row("shippingbox","NotProton",scanned ? (notProton ? "Directory detected" : "Not detected — set up later") : "Checking…")
                            row("cpu","Your Mac","\(ProcessInfo.processInfo.physicalMemory / 1_073_741_824) GB memory")
                            Button(scanning ? "Scanning…" : "Scan again",action:scan).disabled(scanning)
                        case 2:
                            heading("You're in control.","ProtonVault only needs access to the files used by your selected features.")
                            row("folder","Steam library",steam ? "Library detected. Preset changes require your confirmation." : "Not detected. You can continue without Steam.")
                            row("externaldrive","External libraries","Steam library locations are discovered during scans. macOS may request access to removable volumes.")
                            row("lock.shield","NotProton integration",plugin ? "Plugin installed" : "Optional plugin. Installation is never automatic.")
                            if !plugin && notProton { Button("Install NotProton plugin") { install(); scan() } }
                            Text("No screen recording, Accessibility or Full Disk Access is requested by this assistant.").font(.caption).foregroundStyle(.secondary)
                        case 3:
                            heading("Better together.","Connect your Steam account to participate in Community Presets. Local presets work without signing in.")
                            row("person.crop.circle",account.signedIn ? (account.username ?? "Steam connected") : "Connect with Steam",account.signedIn ? "Account connected" : "Secure browser-based authentication")
                            if !account.signedIn { Button("Sign in with Steam") { account.signIn() }.buttonStyle(.borderedProminent).disabled(account.busy) }
                            if !account.message.isEmpty { Text(account.message).font(.caption).foregroundStyle(.secondary) }
                            Text("Community is optional. Shared configurations are visible to signed-in community members when access is enabled.").font(.caption).foregroundStyle(.secondary)
                        default:
                            heading("You're ready to play.","Your workspace is ready. You can revisit setup anytime in Settings.")
                            row("gamecontroller","Environment",scanned ? "\(games) games detected" : "Configure later")
                            row("shippingbox","Integration",plugin ? "Plugin installed" : "Optional setup later")
                            row("person.crop.circle","Community",account.signedIn ? "Steam connected" : "Offline mode available")
                            Button("Take a quick tour") { finish(true) }.buttonStyle(.bordered)
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(2).id(page).transition(.opacity.combined(with:.offset(y:reduceMotion ? 0 : 6)))
                }
                HStack {
                    if page > 0 { Button("Back") { move(page-1) }.buttonStyle(.plain) }
                    Spacer()
                    Button("Skip setup") { if account.busy { account.cancel() }; finish(false) }.buttonStyle(.plain)
                    Button(page == 0 ? "Get started" : page == 4 ? "Open ProtonVault" : page == 3 && !account.signedIn ? "Skip for now" : "Continue") {
                        if page == 4 { finish(false) } else { move(page+1) }
                    }.buttonStyle(.borderedProminent).controlSize(.large).disabled(account.busy)
                }
            }.padding(36).frame(maxWidth:.infinity,maxHeight:.infinity)
        }.background(.background)
        .overlay { VaultLoadingOverlay(active:account.busy && !account.signedIn,title:"Signing in with Steam",message:account.message,cancel:{account.cancel()}) }
    }
    private func heading(_ title:String,_ detail:String) -> some View {
        VStack(alignment:.leading,spacing:9) {
            Text(title).font(.system(size:32,weight:.semibold))
            Text(detail).font(.body).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.padding(.bottom,12)
    }
    private func row(_ icon:String,_ title:String,_ detail:String) -> some View {
        HStack(spacing:14) {
            Image(systemName:icon).font(.title2).foregroundStyle(Color.blue).frame(width:42,height:42).background(Color.blue.opacity(0.10),in:RoundedRectangle(cornerRadius:10))
            VStack(alignment:.leading,spacing:5) { Text(title).font(.headline); Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true) }
            Spacer(minLength:0)
        }.padding(14).background(Color.primary.opacity(0.035),in:RoundedRectangle(cornerRadius:12))
    }
}
