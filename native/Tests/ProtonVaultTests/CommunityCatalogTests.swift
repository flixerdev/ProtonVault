import XCTest
@testable import ProtonVault

final class CommunityCatalogTests: XCTestCase {
    func testSavedCountIncludesExternalBookmarks() {
        XCTAssertEqual(CommunityDemoView.configurationLabel(posts: 0, external: 1), "1 configuration")
        XCTAssertEqual(CommunityDemoView.configurationLabel(posts: 2, external: 1), "3 configurations")
        XCTAssertEqual(CommunityDemoView.configurationLabel(posts: 0, external: 0), "0 configurations")
    }

    func testAppIDAndStoreURL() {
        for input in ["220"," 220 ","https://store.steampowered.com/app/220/HalfLife_2/?l=english"] {
            XCTAssertEqual(SteamStore.catalogAppID(input),"220")
        }
        for input in ["0","-1","4294967296","https://example.com/app/220","https://store.steampowered.com.evil.test/app/220","http://store.steampowered.com/app/220","https://user@store.steampowered.com/app/220","https://store.steampowered.com:8080/app/220","https://store.steampowered.com/sub/220"] {
            XCTAssertNil(SteamStore.catalogAppID(input),input)
        }
    }
    func testSearchResultDecoding() throws {
        let json = """
        {"items":[{"type":"app","id":220,"name":"Half-Life 2"},{"type":"app","id":220,"name":"Duplicate"},{"type":"bundle","id":42,"name":"Bundle"},{"type":"app","id":0,"name":"Invalid"},{"type":"app","id":10,"name":"  "},{"type":"app","id":730,"name":"Counter-Strike 2"}]}
        """
        XCTAssertEqual(try SteamStore.decodeCatalogSearch(Data(json.utf8)),[Game(id:"220",name:"Half-Life 2"),Game(id:"730",name:"Counter-Strike 2")])
    }
    func testResolutionChoices() {
        let choices = CommunityResolution.options
        XCTAssertTrue(choices.contains(CommunityResolution.defaultValue))
        XCTAssertEqual(choices.count,Set(choices).count)
        XCTAssertTrue(choices.contains("1920 × 1080 (1080p)"))
        XCTAssertTrue(choices.contains("3840 × 2160 (4K)"))
        XCTAssertTrue(choices.contains("3440 × 1440 (Ultrawide)"))
    }
    func testLiveCatalog() async throws {
        guard ProcessInfo.processInfo.environment["PROTONVAULT_CATALOG_TEST"] == "1" else { throw XCTSkip("Opt-in public Steam catalog network test") }
        let title = try await SteamStore.searchCatalog("Half-Life 2")
        XCTAssertTrue(title.contains(where:{$0.id == "220"}))
        let exact = try await SteamStore.searchCatalog("https://store.steampowered.com/app/220/HalfLife_2/")
        XCTAssertEqual(exact.first?.id,"220")
        XCTAssertEqual(exact.first?.name,"Half-Life 2")
    }
}
