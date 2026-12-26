import XCTest
@testable import ProtonVault

final class CommunityConfigurationTests: XCTestCase {
    func testCaptureOnlyKnownSettings() throws {
        let p = Preset(appid: "123", game_name: "Game", name: "Preset",
                       launch_options: "CX_GRAPHICS_BACKEND=dxmt CX_X86_EMULATOR=fex WINEMSYNC=1 SECRET=private CUSTOM=/Users/name %command% -arg",
                       compat_tool: "notproton-test", executable_name: "game.exe")
        let config = CommunityConfiguration.capture(p)
        XCTAssertEqual(config.settings, ["CX_GRAPHICS_BACKEND":"dxmt","CX_X86_EMULATOR":"fex","WINEMSYNC":"1"])
        XCTAssertEqual(config.compatTool, "notproton-test")
        let imported = try config.makePreset(appid: p.appid, game: p.game_name, title: p.name, installedTools: ["notproton-test"])
        XCTAssertNotEqual(imported.id,p.id)
        XCTAssertEqual(imported.compat_tool,"notproton-test")
        XCTAssertEqual(imported.launch_options,"CX_GRAPHICS_BACKEND=dxmt CX_X86_EMULATOR=fex WINEMSYNC=1 %command%")
        XCTAssertEqual(imported.executable_name,"")
        XCTAssertNil(imported.default_snapshot)
    }

    func testUnsupportedCommandsAndToolsRejected() throws {
        for settings in [["PATH":"/tmp"], ["WINEMSYNC":"1; open /tmp"], ["CX_GRAPHICS_BACKEND":"evil"]] {
            let config = CommunityConfiguration(compatTool:"",settings:settings)
            XCTAssertFalse(config.isValid)
            XCTAssertThrowsError(try config.makePreset(appid:"123",game:"Game",title:"Preset",installedTools:[]))
            XCTAssertEqual(config.launchOptions,"")
        }
        XCTAssertFalse(CommunityConfiguration(compatTool:"../../bad",settings:[:]).isValid)
        XCTAssertFalse(CommunityConfiguration(compatTool:"notproton-test\n",settings:[:]).isValid)
        let config = CommunityConfiguration(compatTool:"notproton-not-installed",settings:[:])
        XCTAssertEqual(try config.makePreset(appid:"123",game:"Game",title:"Preset",installedTools:[]).compat_tool,"")
    }

    func testLegacyAndNewPostDecodeAndLocalPersistence() throws {
        let json = """
        {"id":"legacy","appid":"123","game":"Game","title":"Test","author":"Test","chip":"M4","memory":"16 GB","backend":"DXMT · FEX","resolution":"1080p","fps":"60","note":"Test","likes":0,"downloads":0}
        """
        let data = Data(json.utf8)
        let legacy = try JSONDecoder().decode(CommunityDemoPost.self,from:data)
        XCTAssertNil(legacy.configuration)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        object["configuration"] = ["compatTool":"notproton-test","settings":["WINEMSYNC":"1"]]
        let post = try JSONDecoder().decode(CommunityDemoPost.self,from:JSONSerialization.data(withJSONObject:object))
        let config = try XCTUnwrap(post.configuration)
        let preset = try config.makePreset(appid:post.appid,game:post.game,title:post.title,installedTools:["notproton-test"])
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        let url = folder.appendingPathComponent("presets.json")
        try Vault.save([preset],to:url)
        let restored = try Vault.decodePresets(Data(contentsOf:url))
        XCTAssertEqual(restored.first?.id,preset.id)
        XCTAssertEqual(restored.first?.launch_options,"WINEMSYNC=1 %command%")
    }

    func testLegacyFallbackIsPartialAndSafe() throws {
        let config = CommunityConfiguration.reported("DXMT · FEX")
        XCTAssertEqual(config.launchOptions,"CX_GRAPHICS_BACKEND=dxmt CX_X86_EMULATOR=fex %command%")
        XCTAssertEqual(config.compatTool,"")
        XCTAssertEqual(CommunityConfiguration.reported("Other · Rosetta").settings,[:])
        XCTAssertThrowsError(try config.makePreset(appid:"bad",game:"Game",title:"Preset",installedTools:[]))
        let encoded = try JSONEncoder().encode(config)
        XCTAssertEqual(try JSONDecoder().decode(CommunityConfiguration.self,from:encoded),config)
    }
}
