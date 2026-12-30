import SwiftUI
import CryptoKit
import Security
import AppKit

@MainActor final class CommunityAccount: ObservableObject {
    enum Phase {
        case signedOut, opening, waiting, restoring, signedIn, signingOut
        case cancelled, failed, expired, unavailable, restoreUnavailable, storageError
    }

    @Published private(set) var phase: Phase = .signedOut
    @Published private(set) var username: String?
    @Published private(set) var avatarURL: URL?
    @Published private(set) var message = ""
    @Published var rememberMe = false
    private(set) var persistent = false
    var signedIn: Bool { phase == .signedIn || phase == .signingOut }
    var busy: Bool { phase == .restoring || phase == .opening || phase == .waiting || phase == .signingOut }

    private var token: String?
    private var loginTask: Task<Void, Never>?
    private let origin = URL(string: "https://protonvault-api.duckdns.org")!
    private let sessionStore: CommunitySessionStore
    private let openBrowser: (URL) -> Bool
    private let pollDelay: UInt64
    private let transport: (URLRequest) async throws -> (Int, Data)

    init(store: CommunitySessionStore = CommunitySessionStore(),
         openBrowser: @escaping (URL) -> Bool = { NSWorkspace.shared.open($0) },
         pollDelay: UInt64 = 10_000_000_000,
         transport: @escaping (URLRequest) async throws -> (Int, Data) = { request in
             let (data, response) = try await URLSession.shared.data(for: request)
             guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
             return (http.statusCode, data)
         }) {
        sessionStore = store
        self.openBrowser = openBrowser
        self.pollDelay = pollDelay
        self.transport = transport
        retryRestore()
    }

    private func transition(_ next: Phase, _ text: String = "") {
        message = text
        phase = next
    }

    private func clearSession(expired: Bool) {
        token = nil
        username = nil
        avatarURL = nil
        persistent = false
        rememberMe = false
        do {
            try sessionStore.remove()
            if expired { transition(.expired, "Your session expired. Sign in again.") }
            else { transition(.signedOut) }
        } catch {
            transition(.storageError, "Could not remove the saved session from this Mac. It may still be available after a restart.")
        }
    }

    func retryRemoval() {
        guard phase == .storageError else { return }
        clearSession(expired: false)
    }

    func retryRestore() {
        guard !busy, !signedIn else { return }
        let session: String
        do {
            guard let stored = try sessionStore.load() else { transition(.signedOut); return }
            session = stored
        } catch {
            transition(.storageError, "Could not read the saved session. Remove it before signing in again.")
            return
        }
        transition(.restoring, "Checking your ProtonVault session…")
        loginTask = Task {
            do {
                let (code, data) = try await request("me", bearer: session)
                if code == 401 { clearSession(expired: true); return }
                guard code == 200 else { throw URLError(.badServerResponse) }
                try applyProfile(data)
                token = session
                persistent = true
                transition(.signedIn)
            } catch {
                transition(.restoreUnavailable, "Community is temporarily unavailable. Your saved session is still on this Mac.")
            }
        }
    }

    private func applyProfile(_ data: Data) throws {
        guard let profile = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw URLError(.badServerResponse)
        }
        username = profile["username"] as? String
        avatarURL = nil
        if let raw = profile["avatar"] as? String, let url = URL(string: raw), url.scheme == "https" {
            avatarURL = url
        }
    }
    private func request(_ path:String, method:String = "GET", body:[String:Any]? = nil, bearer:String? = nil, query:[URLQueryItem] = []) async throws -> (Int,Data) {
        var components = URLComponents(url:origin.appendingPathComponent(path),resolvingAgainstBaseURL:false)!
        if !query.isEmpty { components.queryItems = query }
        var req = URLRequest(url:components.url!)
        req.httpMethod = method
        req.timeoutInterval = 20
        if let body { req.httpBody = try JSONSerialization.data(withJSONObject:body); req.setValue("application/json",forHTTPHeaderField:"Content-Type") }
        if let bearer { req.setValue("Bearer " + bearer,forHTTPHeaderField:"Authorization") }
        try Task.checkCancellation()
        let result = try await transport(req)
        try Task.checkCancellation()
        if result.0 == 401, let bearer, bearer == token, phase == .signedIn {
            clearSession(expired: true)
        }
        return result
    }
    enum ActivityError: Error, Equatable {
        case rejected(Int)
    }

    func communityActivity(id: String, kind: String, enabled: Bool, source: String = "protonvault", gameId: String? = nil) async throws {
        guard let token else { throw URLError(.userAuthenticationRequired) }
        var body:[String:Any] = ["source":source,"id":id,"kind":kind,"enabled":enabled]
        if let gameId { body["gameId"] = gameId }
        let (status,_) = try await request("community/activity",method:"POST",body:body,bearer:token)
        guard self.token == token else { throw CancellationError() }
        guard status == 200 else { throw ActivityError.rejected(status) }
    }
    struct SavedReference: Decodable, Identifiable {
        let source:String; let id:String; let gameId:String?
    }
    func savedReferences() async throws -> [SavedReference] {
        guard let token else { throw URLError(.userAuthenticationRequired) }
        let (status,data) = try await request("community/saved",bearer:token)
        guard status == 200, self.token == token else { throw URLError(.badServerResponse) }
        struct Response: Decodable { let presets:[SavedReference] }
        return try JSONDecoder().decode(Response.self,from:data).presets
    }
    struct ActivityStats: Decodable { let views, downloads, saves: Int; let saved: Bool }
    func activityStats(id:String, source:String) async throws -> ActivityStats {
        guard let token else { throw URLError(.userAuthenticationRequired) }
        let (status,data) = try await request("community/activity",bearer:token,query:[URLQueryItem(name:"source",value:source),URLQueryItem(name:"id",value:id)])
        guard status == 200, self.token == token else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(ActivityStats.self,from:data)
    }
    func communityPosts() async throws -> [CommunityDemoPost] {
        guard let token else { throw URLError(.userAuthenticationRequired) }
        let (status,data) = try await request("community/presets",bearer:token)
        guard status == 200, self.token == token else { throw URLError(.badServerResponse) }
        struct Feed: Decodable { let posts: [CommunityDemoPost] }
        return try JSONDecoder().decode(Feed.self,from:data).posts
    }
    func publishCommunity(_ post: CommunityDemoPost) async throws {
        guard let token else { throw URLError(.userAuthenticationRequired) }
        var payload: [String:Any] = ["id":post.id,"appid":post.appid,"game":post.game,"title":post.title,"chip":post.chip,"memory":post.memory,"backend":post.backend,"resolution":post.resolution,"fps":post.fps,"note":post.note]
        if let config = post.configuration {
            // Previous servers ignore extra fields; never report a successful
            // configuration upload if the API cannot preserve the payload.
            let (healthStatus, healthData) = try await request("health")
            struct Health: Decodable { let communityConfigurationVersion: Int? }
            guard healthStatus == 200,
                  let health = try? JSONDecoder().decode(Health.self, from: healthData),
                  (health.communityConfigurationVersion ?? 0) >= 1 else {
                throw VaultFailure(message: "The community server does not yet support configuration sharing. Please try again later.")
            }
            guard config.isValid else { throw VaultFailure(message: "Unsupported community configuration.") }
            payload["configuration"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(config))
        }
        if let fix = post.customFix { payload["customFix"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(fix)) }
        let (status,_) = try await request("community/presets",method:"POST",body:payload,bearer:token)
        guard status == 201 || status == 200 else { throw URLError(.badServerResponse) }
    }
    func signIn() {
        guard !busy, !signedIn, phase != .restoreUnavailable, phase != .storageError else { return }
        do { try sessionStore.remove() }
        catch {
            transition(.storageError, "Could not remove the previous session. Try again before signing in.")
            return
        }
        let keepSession = rememberMe
        transition(.opening, "Opening Steam in your browser…")
        loginTask = Task {
            defer { rememberMe = false }
            do {
                var bytes = [UInt8](repeating:0,count:32)
                guard SecRandomCopyBytes(kSecRandomDefault,bytes.count,&bytes) == errSecSuccess else { throw URLError(.unknown) }
                let verifier = Data(bytes).base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
                let challenge = SHA256.hash(data:Data(verifier.utf8)).map { String(format:"%02x",$0) }.joined()
                let (status,data) = try await request("auth/start",method:"POST",body:["challenge":challenge])
                if status >= 500 { throw URLError(.cannotConnectToHost) }
                guard status == 200,
                      let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let state = obj["state"] as? String, !state.isEmpty,
                      let raw = obj["url"] as? String, let url = URL(string: raw),
                      url.scheme == "https", url.host == origin.host, url.path == "/auth/browser",
                      url.user == nil, url.password == nil, url.port == nil || url.port == 443 else {
                    throw URLError(.badServerResponse)
                }
                guard openBrowser(url) else { throw URLError(.cannotOpenFile) }
                transition(.waiting, "Complete Steam sign-in in your browser.")
                for _ in 0..<28 {
                    try await Task.sleep(nanoseconds: pollDelay)
                    let (code,result) = try await request("auth/exchange",method:"POST",body:["state":state,"verifier":verifier])
                    if code == 202 || code == 429 { continue }
                    if code >= 500 { throw URLError(.cannotConnectToHost) }
                    guard code == 200,
                          let obj = try JSONSerialization.jsonObject(with: result) as? [String: Any],
                          let session = obj["token"] as? String, !session.isEmpty else {
                        throw URLError(.userAuthenticationRequired)
                    }
                    let (verified,profileData) = try await request("me",bearer:session)
                    if verified >= 500 { throw URLError(.cannotConnectToHost) }
                    guard verified == 200 else { throw URLError(.userAuthenticationRequired) }
                    try Task.checkCancellation()
                    try applyProfile(profileData)
                    token = session
                    do {
                        if keepSession { try sessionStore.save(session) }
                        persistent = keepSession
                        transition(.signedIn)
                    } catch {
                        transition(.signedIn, "Could not save your session. Sign in again when you reopen ProtonVault.")
                    }
                    return
                }
                transition(.expired, "Steam sign-in timed out. Try again.")
            } catch {
                if Task.isCancelled {
                    transition(.cancelled, "Sign-in cancelled.")
                } else if let network = error as? URLError,
                          [.notConnectedToInternet, .timedOut, .cannotConnectToHost, .cannotFindHost,
                           .networkConnectionLost, .dnsLookupFailed].contains(network.code) {
                    transition(.unavailable, "Community is temporarily unavailable. Check your connection and try again.")
                } else {
                    transition(.failed, "Could not complete Steam sign-in. Try again.")
                }
            }
        }
    }

    func cancel() {
        guard phase == .opening || phase == .waiting else { return }
        loginTask?.cancel()
    }

    func signOut() {
        guard phase == .signedIn, let token else { return }
        transition(.signingOut, "Signing out…")
        Task {
            do {
                let (status, _) = try await request("auth/logout", method: "POST", bearer: token)
                guard status == 204 || status == 401 else { throw URLError(.badServerResponse) }
                clearSession(expired: false)
            } catch {
                transition(.signedIn, "Could not sign out. Check your connection and try again.")
            }
        }
    }
}
