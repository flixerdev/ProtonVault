import XCTest
@testable import ProtonVault

final class GameCatalogTests: XCTestCase {
    func testExactIdentityAndRenderer() throws {
        let data = Data(#"{"appid":"123","recognition":"steam-appid","profile":{"appid":"123","title":"Game","source":"highball","status":"community","sourceUrl":"https://gethighball.com/data/steam/123.json","provenance":"External report","rendererHint":"dxmt","recipeAvailable":false}}"#.utf8)
        let result = try GameCatalogResult.decode(data, expectedAppID: "123")
        XCTAssertEqual(result.profile?.safeRenderer, "dxmt")
        XCTAssertThrowsError(try GameCatalogResult.decode(data, expectedAppID: "456"))
    }
    func testUnknownIsRecognized() throws {
        let result = try GameCatalogResult.decode(Data(#"{"appid":"123","recognition":"steam-appid","profile":null}"#.utf8), expectedAppID: "123")
        XCTAssertNil(result.profile)
    }
    func testUnsafeAndBlockedHints() throws {
        for (status, renderer) in [("blocked-anticheat","dxmt"),("community","evil"),("unknown","dxmt")] {
            let profile = GameCatalogProfile(appid:"123",title:"Game",source:"highball",status:status,sourceUrl:"https://gethighball.com/data/steam/123.json",provenance:"test",rendererHint:renderer,recipeAvailable:false)
            XCTAssertNil(profile.safeRenderer)
        }
    }
}
