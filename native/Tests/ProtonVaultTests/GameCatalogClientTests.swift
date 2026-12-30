import XCTest
@testable import ProtonVault

final class GameCatalogClientTests: XCTestCase {
    func testReadOnlyRequestAndUnknownResult() async throws {
        let client = GameCatalogClient(baseURL: URL(string:"http://127.0.0.1:5018")!) { request in
            XCTAssertEqual(request.url?.absoluteString,"http://127.0.0.1:5018/catalog/games/123")
            XCTAssertEqual(request.httpMethod,"GET")
            XCTAssertNil(request.value(forHTTPHeaderField:"Authorization"))
            return (Data(#"{"appid":"123","recognition":"steam-appid","profile":null}"#.utf8),200)
        }
        let result = try await client.lookup("123")
        XCTAssertNil(result.profile)
    }
    func testRejectsInvalidIDBeforeNetwork() async {
        let client = GameCatalogClient(baseURL: URL(string:"http://127.0.0.1:5018")!) { _ in
            XCTFail("Invalid ID reached network"); return (Data(),200)
        }
        do { _ = try await client.lookup("../123"); XCTFail("Accepted invalid ID") } catch {}
    }
    func testOutageDoesNotBecomeUnknown() async {
        let client = GameCatalogClient(baseURL: URL(string:"http://127.0.0.1:5018")!) { _ in (Data(),503) }
        do { _ = try await client.lookup("123"); XCTFail("Accepted outage") } catch {}
    }
}
