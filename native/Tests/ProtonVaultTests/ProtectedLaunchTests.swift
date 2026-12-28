import XCTest
@testable import ProtonVault

final class ProtectedLaunchTests: XCTestCase {
    func testCompatibilityOnly() throws {
        let config = try VDF("""
        "InstallConfigStore" { "Software" { "Valve" { "Steam" { "CompatToolMapping" { "123" { "name" "old" } } } } } }
        """)
        let p = Preset(appid:"123",game_name:"Game",name:"Test",launch_options:"CUSTOM=1 %command%",compat_tool:"new",executable_name:"")
        let result = try Vault.compatibilityOnly(p, config: config)
        XCTAssertEqual(try VDF(result).value(Vault.toolRoot + ["123","name"]), "new")
        XCTAssertFalse(result.contains("CUSTOM=1"))
    }
    func testUnchangedToolIsNoOp() throws {
        let config = try VDF("""
        "InstallConfigStore" { "Software" { "Valve" { "Steam" { "CompatToolMapping" { "123" { "name" "old" } } } } } }
        """)
        let p = Preset(appid:"123",game_name:"Game",name:"Test",launch_options:"CUSTOM=1 %command%",compat_tool:"old",executable_name:"")
        XCTAssertEqual(try Vault.compatibilityOnly(p,config:config), config.source)
    }
}

extension ProtectedLaunchTests {
    func testFixtureRestoreAndRecovery() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let local = root.appendingPathComponent("localconfig.vdf")
        let config = root.appendingPathComponent("config.vdf")
        let options = "CUSTOM=1 %command% -example"
        let launch = """
        "UserLocalConfigStore" { "Software" { "Valve" { "Steam" { "apps" { "123" { "LaunchOptions" "CUSTOM=1 %command% -example" } } } } } }
        """
        let original = """
        "InstallConfigStore" { "Software" { "Valve" { "Steam" { "CompatToolMapping" { "123" { "name" "old" } "456" { "name" "unrelated" } } } } } }
        """
        try Data(launch.utf8).write(to: local)
        try Data(original.utf8).write(to: config)
        let before = Preset(appid:"123",game_name:"Game",name:"Original",launch_options:options,compat_tool:"old",executable_name:"")
        var target = before
        target.compat_tool = "new"
        target.launch_options = "DIFFERENT=1 %command%"
        let next = try Vault.prepareToolRestore(target,expected:before,local:Vault.read(local),config:Vault.read(config))
        try Vault.commitChanges([(config,original,next)])
        XCTAssertEqual(try Data(contentsOf:local),Data(launch.utf8))
        XCTAssertEqual(try Vault.read(config).value(Vault.toolRoot + ["123","name"]),"new")
        XCTAssertEqual(try Vault.read(config).value(Vault.toolRoot + ["456","name"]),"unrelated")
        XCTAssertThrowsError(try Vault.prepareToolRestore(target,expected:before,local:Vault.read(local),config:Vault.read(config)))
        try Vault.commitChanges([(config,next,original)])
        XCTAssertEqual(try Data(contentsOf:config),Data(original.utf8))
        XCTAssertEqual(try Data(contentsOf:local),Data(launch.utf8))
    }
}

extension ProtectedLaunchTests {
    func testMissingMappingCreatesCompleteOverride() throws {
        let config = try VDF(#""InstallConfigStore" { "Software" { "Valve" { "Steam" { "CompatToolMapping" { "0" { "name" "default" "priority" "75" } } } } } }"#)
        let p = Preset(appid:"15100",game_name:"Game",name:"Test",launch_options:"",compat_tool:"new",executable_name:"")
        let result = try VDF(Vault.compatibilityOnly(p, config: config))
        let path = Vault.toolRoot + ["15100"]
        XCTAssertEqual(result.value(path + ["name"]), "new")
        XCTAssertEqual(result.value(path + ["config"]), "")
        XCTAssertEqual(result.value(path + ["priority"]), "250")
        XCTAssertEqual(result.value(Vault.toolRoot + ["0","name"]), "default")
    }
    func testEmptyToolRejected() throws {
        let config = try VDF(#""InstallConfigStore" { "Software" { "Valve" { "Steam" {} } } }"#)
        let p = Preset(appid:"15100",game_name:"Game",name:"Test",launch_options:"",compat_tool:"",executable_name:"")
        XCTAssertThrowsError(try Vault.compatibilityOnly(p, config: config))
    }
}

extension ProtectedLaunchTests {
    func testFullPresetRestore() throws {
        let local = try VDF(#""UserLocalConfigStore" { "Software" { "Valve" { "Steam" { "apps" { "123" { "LaunchOptions" "OLD=1 %command%" } "456" { "LaunchOptions" "KEEP=1" } } } } } }"#)
        let config = try VDF(#""InstallConfigStore" { "Software" { "Valve" { "Steam" { "CompatToolMapping" { "123" { "name" "old" } "456" { "name" "keep" } } } } } }"#)
        let before = Preset(appid:"123",game_name:"Game",name:"Original",launch_options:"OLD=1 %command%",compat_tool:"old",executable_name:"")
        var target = before
        target.compat_tool = "new"
        target.launch_options = "NEW=1 %command%"
        let next = try Vault.preparePresetRestore(target, expected: before, local: local, config: config)
        XCTAssertEqual(try VDF(next.local).value(Vault.appRoot + ["123","LaunchOptions"]), target.launch_options)
        XCTAssertEqual(try VDF(next.local).value(Vault.appRoot + ["456","LaunchOptions"]), "KEEP=1")
        XCTAssertEqual(try VDF(next.config).value(Vault.toolRoot + ["123","name"]), "new")
        XCTAssertEqual(try VDF(next.config).value(Vault.toolRoot + ["456","name"]), "keep")
        XCTAssertThrowsError(try Vault.preparePresetRestore(target, expected: before, local: VDF(next.local), config: config))
        target.launch_options = ""
        let cleared = try Vault.preparePresetRestore(target, expected: before, local: local, config: config)
        XCTAssertEqual(try VDF(cleared.local).value(Vault.appRoot + ["123","LaunchOptions"]), "")
    }
}
