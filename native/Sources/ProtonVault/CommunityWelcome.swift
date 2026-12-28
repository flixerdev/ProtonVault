import SwiftUI

struct CommunityWelcome: View {
    @ObservedObject var account: CommunityAccount
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 780
            ScrollView {
                Group {
                    if account.busy {
                        CommunitySignIn(account: account)
                    } else if wide {
                        HStack(spacing: 48) {
                            introduction
                            signInPanel
                        }.frame(maxWidth: 820)
                    } else {
                        VStack(spacing: 18) {
                            introduction
                            signInPanel
                        }.frame(maxWidth: 400)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, wide ? 30 : 18)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                .transition(.opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: account.busy)
            }.floatingScrollbar()
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 12) {
            CommunityEmblem().accessibilityHidden(true)
            Text("Better gaming, together.")
                .font(.system(size: 30, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text("Find and share Community Presets for Windows games on Mac.")
                .font(.body).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 10) {
                benefit("gamecontroller", "Discover setups shared by Mac gamers.")
                benefit("wrench.and.screwdriver", "Find compatibility fixes for your games.")
                benefit("square.and.arrow.up", "Share a configuration that works for you.")
            }.padding(.top, 4)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func benefit(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.body.weight(.medium))
                .foregroundStyle(Color.accentColor).frame(width: 22).accessibilityHidden(true)
            Text(text).font(.callout).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var signInPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Community Presets").font(.title2.weight(.semibold))
            CommunitySignIn(account: account)
        }
        .padding(22)
        .frame(maxWidth: 400, alignment: .leading)
        .background(VaultTheme.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(VaultTheme.stroke))
    }
}

private struct CommunityEmblem: View {
    var body: some View {
        ZStack {
            Ellipse().stroke(Color.accentColor.opacity(0.35), lineWidth: 1)
                .frame(width: 172, height: 72).rotationEffect(.degrees(-12))
            ProtonVaultBrandIcon(size: 62)
            symbol("gamecontroller.fill").offset(x: -78, y: 22)
            symbol("slider.horizontal.3").offset(x: 70, y: -31)
            symbol("person.2.fill").offset(x: 44, y: 27)
        }.frame(width: 204, height: 106)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 15, weight: .medium))
            .foregroundStyle(Color.accentColor).frame(width: 34, height: 34)
            .background(VaultTheme.raised, in: Circle())
            .overlay(Circle().strokeBorder(VaultTheme.stroke))
    }
}

struct CommunitySignIn: View {
    @ObservedObject var account: CommunityAccount

    private var cancellation: (() -> Void)? {
        if account.phase == .restoring || account.phase == .signingOut { return nil }
        return { account.cancel() }
    }

    var body: some View {
        if account.busy {
            VaultLoadingView(title: account.phase == .restoring ? "Restoring session" : "Signing in with Steam",
                             message: account.message, cancel: cancellation)
        } else {
            VStack(alignment: .leading, spacing: 16) {
                if !account.message.isEmpty {
                    Text(account.message).font(.callout).fixedSize(horizontal: false, vertical: true)
                }
                if account.phase == .storageError {
                    Button("Retry removing saved session") { account.retryRemoval() }
                        .buttonStyle(VaultActionStyle())
                } else if account.phase == .restoreUnavailable {
                    Button("Retry connection") { account.retryRestore() }
                        .buttonStyle(VaultActionStyle(primary: true))
                } else {
                    Button { account.signIn() } label: {
                        Label("Sign in with Steam", systemImage: "person.crop.circle")
                            .frame(maxWidth: .infinity)
                    }.buttonStyle(VaultActionStyle(primary: true))
                    Toggle(isOn: $account.rememberMe) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Stay signed in on this Mac").font(.callout.weight(.medium))
                            Text("Keep your session between app launches.")
                                .font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.toggleStyle(.switch)
                        .accessibilityLabel("Stay signed in on this Mac")
                        .accessibilityHint("Keep your ProtonVault session between app launches.")
                    Label {
                        Text("If enabled, your session is stored in private local app data. Software running under your macOS account may access it.")
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "lock").accessibilityHidden(true)
                    }.font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct CommunityAccountMenu: View {
    @ObservedObject var account: CommunityAccount

    var body: some View {
        if account.phase == .signingOut {
            ProgressView("Signing out…").controlSize(.small)
        } else if account.signedIn {
            HStack(spacing: 6) {
                AsyncImage(url: account.avatarURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: "person.crop.circle.fill").resizable().foregroundStyle(.secondary)
                }.frame(width: 26, height: 26).clipShape(Circle()).accessibilityHidden(true)
                Menu {
                    Text(account.persistent ? "Stays signed in on this Mac" : "Signed in until you quit")
                    Button("Sign out", action: account.signOut)
                } label: {
                    Text(account.username ?? "Steam account").lineLimit(1)
                        .font(.callout.weight(.medium))
                }
                .menuStyle(.borderlessButton)
                .fixedSize().frame(maxWidth: 140)
                .accessibilityLabel("Community account, " + (account.username ?? "Steam"))
            }
        }
    }
}
