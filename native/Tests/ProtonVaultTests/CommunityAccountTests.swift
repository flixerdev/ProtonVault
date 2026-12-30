import XCTest
@testable import ProtonVault

@MainActor
final class CommunityAccountTests: XCTestCase {
    private func fixture() throws -> CommunitySessionStore {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        return CommunitySessionStore(directory: directory)
    }

    private func settle(_ account: CommunityAccount) async {
        for _ in 0..<100 where account.busy {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertFalse(account.busy)
    }

    func testBookmarkRemovalDistinguishesRejectedWriteFromFailedRefresh() async throws {
        let store = try fixture()
        try store.save("fixture")
        var status = 500
        var requests: [String] = []
        let account = CommunityAccount(store: store) { request in
            let path = request.url!.path
            requests.append(path)
            if path == "/me" { return (200, Data(#"{"username":"fixture"}"#.utf8)) }
            if path == "/community/activity" {
                let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
                XCTAssertEqual(body["enabled"] as? Bool, false)
                return (status, Data())
            }
            return (503, Data())
        }
        await settle(account)
        do {
            try await account.communityActivity(id:"fixture",kind:"bookmark",enabled:false)
            XCTFail("Expected a rejected write")
        } catch {
            XCTAssertEqual(error as? CommunityAccount.ActivityError, .rejected(500))
        }
        XCTAssertEqual(requests, ["/me", "/community/activity"])
        status = 200
        try await account.communityActivity(id:"fixture",kind:"bookmark",enabled:false)
        do {
            _ = try await account.communityPosts()
            XCTFail("Expected a failed refresh")
        } catch {
            XCTAssertTrue(account.signedIn)
        }
        XCTAssertEqual(requests.last, "/community/presets")
    }

    func testRestoreRetryAndExpiration() async throws {
        let store = try fixture()
        try store.save("fixture")
        var status = 503
        let account = CommunityAccount(store: store, transport: { _ in (status, Data()) })
        XCTAssertEqual(account.phase, .restoring)
        await settle(account)
        XCTAssertEqual(account.phase, .restoreUnavailable)
        XCTAssertNotNil(try store.load())
        status = 401
        account.retryRestore()
        await settle(account)
        XCTAssertEqual(account.phase, .expired)
        XCTAssertNil(try store.load())
        XCTAssertFalse(account.rememberMe)
    }

    func testSignInPersistenceAndSignOut() async throws {
        for keep in [false, true] {
            let store = try fixture()
            let account = CommunityAccount(store: store, openBrowser: { _ in true }, pollDelay: 0) { request in
                switch request.url?.path {
                case "/auth/start":
                    return (200, Data(#"{"state":"fixture","url":"https://protonvault-api.duckdns.org/auth/browser"}"#.utf8))
                case "/auth/exchange": return (200, Data(#"{"token":"fixture"}"#.utf8))
                case "/me": return (200, Data(#"{"username":"fixture"}"#.utf8))
                case "/auth/logout": return (204, Data())
                default: return (500, Data())
                }
            }
            XCTAssertFalse(account.rememberMe)
            account.rememberMe = keep
            account.signIn()
            XCTAssertEqual(account.phase, .opening)
            account.rememberMe = !keep
            await settle(account)
            XCTAssertTrue(account.signedIn)
            XCTAssertEqual(try store.load() != nil, keep)
            account.signOut()
            XCTAssertEqual(account.phase, .signingOut)
            await settle(account)
            XCTAssertEqual(account.phase, .signedOut)
            XCTAssertNil(try store.load())
            XCTAssertFalse(account.rememberMe)
        }
    }

    func testCancelWhileWaiting() async throws {
        let store = try fixture()
        let account = CommunityAccount(store: store, openBrowser: { _ in true }) { _ in
            (200, Data(#"{"state":"fixture","url":"https://protonvault-api.duckdns.org/auth/browser"}"#.utf8))
        }
        account.rememberMe = true
        account.signIn()
        for _ in 0..<100 where account.phase == .opening {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertEqual(account.phase, .waiting)
        account.cancel()
        await settle(account)
        XCTAssertEqual(account.phase, .cancelled)
        XCTAssertFalse(account.rememberMe)
        XCTAssertNil(try store.load())
    }

    func testExpiredFeedClearsRestoredSession() async throws {
        let store = try fixture()
        try store.save("fixture")
        let account = CommunityAccount(store: store, transport: { request in
            if request.url?.path == "/me" { return (200, Data(#"{"username":"fixture"}"#.utf8)) }
            return (401, Data())
        })
        await settle(account)
        XCTAssertTrue(account.persistent)
        do {
            _ = try await account.communityPosts()
            XCTFail("Expired credentials should fail")
        } catch {
            XCTAssertEqual(account.phase, .expired)
            XCTAssertNil(try store.load())
            XCTAssertNil(account.username)
        }
    }

    func testInvalidLocalSessionRequiresCleanupBeforeSignIn() throws {
        let store = try fixture()
        try store.save("fixture")
        let file = store.directory.appendingPathComponent("session")
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
        let account = CommunityAccount(store: store, transport: { _ in
            XCTFail("Invalid stored session must never reach the network")
            return (500, Data())
        })
        account.signIn()
        XCTAssertEqual(account.phase, .storageError)
        account.retryRemoval()
        XCTAssertEqual(account.phase, .signedOut)
        XCTAssertNil(try store.load())
    }

    func testUnavailableAndFailedSignInResetOptIn() async throws {
        for status in [503, 403] {
            let account = CommunityAccount(store: try fixture(), transport: { _ in (status, Data()) })
            account.rememberMe = true
            account.signIn()
            await settle(account)
            XCTAssertEqual(account.phase, status == 503 ? .unavailable : .failed)
            XCTAssertFalse(account.rememberMe)
        }
    }
}
