import SwiftUI
import CryptoKit
import Security
import AppKit

@MainActor final class CommunityAccount: ObservableObject {
    @Published var signedIn = false
    @Published private(set) var username: String?
    @Published private(set) var avatarURL: URL?
    @Published var busy = false
    @Published var message = ""
    private var token: String?
    private var loginTask: Task<Void,Never>?
    private let origin = URL(string:"https://protonvault-api.duckdns.org")!
    private func request(_ path:String, method:String = "GET", body:[String:Any]? = nil, bearer:String? = nil) async throws -> (Int,Data) {
        var req = URLRequest(url:origin.appendingPathComponent(path))
        req.httpMethod = method
        req.timeoutInterval = 20
        if let body { req.httpBody = try JSONSerialization.data(withJSONObject:body); req.setValue("application/json",forHTTPHeaderField:"Content-Type") }
        if let bearer { req.setValue("Bearer " + bearer,forHTTPHeaderField:"Authorization") }
        let (data,response) = try await URLSession.shared.data(for:req)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (http.statusCode,data)
    }
    func communityPosts() async throws -> [CommunityDemoPost] {
        guard let token else { throw URLError(.userAuthenticationRequired) }
        let (status,data) = try await request("community/presets",bearer:token)
        guard status == 200 else { throw URLError(.badServerResponse) }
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
        guard !busy else { return }
        busy = true; message = "Opening Steam in your browser…"
        loginTask = Task {
            defer { busy = false }
            do {
                var bytes = [UInt8](repeating:0,count:32)
                guard SecRandomCopyBytes(kSecRandomDefault,bytes.count,&bytes) == errSecSuccess else { throw URLError(.unknown) }
                let verifier = Data(bytes).base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
                let challenge = SHA256.hash(data:Data(verifier.utf8)).map { String(format:"%02x",$0) }.joined()
                let (status,data) = try await request("auth/start",method:"POST",body:["challenge":challenge])
                guard status == 200, let obj = try JSONSerialization.jsonObject(with:data) as? [String:Any], let state = obj["state"] as? String, let raw = obj["url"] as? String, let url = URL(string:raw), url.scheme == "https", url.host == origin.host, url.path == "/auth/browser" else { throw URLError(.badServerResponse) }
                guard NSWorkspace.shared.open(url) else { throw URLError(.cannotOpenFile) }
                message = "Complete Steam sign-in in your browser."
                for _ in 0..<28 {
                    try await Task.sleep(nanoseconds:10_000_000_000)
                    let (code,result) = try await request("auth/exchange",method:"POST",body:["state":state,"verifier":verifier])
                    if code == 202 || code == 429 { continue }
                    guard code == 200, let obj = try JSONSerialization.jsonObject(with:result) as? [String:Any], let session = obj["token"] as? String else { throw URLError(.userAuthenticationRequired) }
                    let (verified,profileData) = try await request("me",bearer:session)
                    guard verified == 200 else { throw URLError(.userAuthenticationRequired) }
                    if let profile = try? JSONSerialization.jsonObject(with: profileData) as? [String:Any] {
                        username = profile["username"] as? String
                        if let raw = profile["avatar"] as? String, let url = URL(string:raw), url.scheme == "https" { avatarURL = url }
                    }
                    token = session; signedIn = true; message = ""; return
                }
                message = "Login expired. Please try again."
            } catch is CancellationError { message = "" }
            catch { message = "Steam sign-in could not be completed. Please try again." }
        }
    }
    func cancel() { loginTask?.cancel() }
    func signOut() {
        guard let token else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let (status,_) = try await request("auth/logout",method:"POST",bearer:token)
                guard status == 204 else { throw URLError(.badServerResponse) }
                self.token = nil; username = nil; avatarURL = nil; signedIn = false; message = ""
            } catch { message = "Sign-out failed. Please retry." }
        }
    }
}
