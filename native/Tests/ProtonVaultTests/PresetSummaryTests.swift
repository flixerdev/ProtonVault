import XCTest
@testable import ProtonVault

final class PresetSummaryTests: XCTestCase {
    func testExplicitSettingsAndMissingDefaults() {
        let summary = PresetSummary("CX_X86_EMULATOR=crossarch CX_GRAPHICS_BACKEND=dxmt WINEMSYNC=1 NOTPROTON_GAME_MODE=0 %command%")
        XCTAssertEqual(summary.cpu.first?.value, "CrossArch")
        XCTAssertEqual(summary.graphics.first?.value, "DXMT")
        XCTAssertEqual(summary.graphics.first { $0.label == "MSync" }?.value, "Enabled")
        XCTAssertEqual(summary.other.first { $0.label == "Disable macOS Game Mode" }?.value, "Enabled")
        XCTAssertEqual(summary.graphics.first { $0.label == "Metal HUD" }?.value, "Unknown")
    }
    func testQuotedAndRepeatedAssignments() {
        let summary = PresetSummary("CX_GRAPHICS_BACKEND=dxmt CX_GRAPHICS_BACKEND=\"d3dmetal\" %command% WINEMSYNC=1")
        XCTAssertEqual(summary.graphics.first?.value, "D3DMetal")
        XCTAssertNil(summary.values["WINEMSYNC"])
    }
    func testSavedDefaultsAndOverridePrecedence() {
        let summary = PresetSummary("WINEMSYNC=0 %command%", defaults: ["WINEMSYNC":"1", "MTL_HUD_ENABLED":"1"])
        XCTAssertEqual(summary.graphics.first { $0.label == "MSync" }?.value, "Disabled")
        XCTAssertEqual(summary.graphics.first { $0.label == "Metal HUD" }?.value, "Enabled")
        XCTAssertEqual(summary.graphics.first { $0.label == "Metal HUD" }?.explicit, false)
    }
    func testDPIInversion() {
        XCTAssertEqual(PresetSummary("NOTPROTON_RETINA_DPI=0 %command%").graphics.last?.value, "Enabled")
    }
    func testX87NotApplicableUnderRosetta() {
        let rosetta = PresetSummary("WINEMSYNC=1 %command%", defaults: ["CX_X86_EMULATOR": "rosetta"])
        XCTAssertEqual(rosetta.cpu.first { $0.label == "Reduced x87 precision" }?.value, "Not applicable")
        let fex = PresetSummary("WINEMSYNC=1 %command%", defaults: ["CX_X86_EMULATOR": "fex"])
        XCTAssertEqual(fex.cpu.first { $0.label == "Reduced x87 precision" }?.value, "Unknown")
        let auto = PresetSummary("%command%", defaults: ["CX_GRAPHICS_BACKEND": "auto"])
        XCTAssertEqual(auto.graphics.first { $0.label == "Backend" }?.value, "Automatic")
    }

    private let installed = ["notproton-fex-41531": [
        "CX_X86_EMULATOR": "auto", "CX_GRAPHICS_BACKEND": "dxmt",
        "D3DM_ENABLE_METALFX": "0", "WINEMSYNC": "1",
        "MTL_HUD_ENABLED": "0", "NOTPROTON_RETINA": "0"
    ]]

    private func origins() -> Preset {
        Preset(appid: "582160", game_name: "Origins", name: "Balanced",
               launch_options: "NOTPROTON_PROTONVAULT=1 %command%",
               compat_tool: "notproton-fex-41428", executable_name: "")
    }

    func testMissingRunnerUsesLabeledReferenceForAllSixTiles() {
        let preset = origins()
        let summary = PresetSummary(preset, installed: installed)
        XCTAssertEqual(summary.referenceTool, "notproton-fex-41531")
        XCTAssertEqual(summary.cardSettings.map(\.value),
                       ["Automatic", "DXMT", "Disabled", "Enabled", "Disabled", "Disabled"])
        XCTAssertTrue(summary.cardSettings.allSatisfy { $0.reference })
        XCTAssertNil(preset.default_snapshot)
        XCTAssertEqual(preset.compat_tool, "notproton-fex-41428")
        XCTAssertTrue(CommunityConfiguration.capture(preset).settings.isEmpty)
    }

    func testExplicitAndCapturedValuesWinOverReference() {
        var preset = origins()
        preset.launch_options = "CX_GRAPHICS_BACKEND=d3dmetal %command%"
        preset.default_snapshot = ["WINEMSYNC": "0"]
        let summary = PresetSummary(preset, installed: installed)
        XCTAssertEqual(summary.graphics[0].value, "D3DMetal")
        XCTAssertFalse(summary.graphics[0].reference)
        XCTAssertEqual(summary.graphics[3].value, "Disabled")
        XCTAssertFalse(summary.graphics[3].reference)
        XCTAssertTrue(summary.graphics[1].reference)
    }

    func testAmbiguousAndDifferentRunnerFamiliesDoNotSupplyDefaults() {
        var runners = installed
        runners["notproton-fex-41532"] = installed.values.first
        XCTAssertNil(PresetSummary(origins(), installed: runners).referenceTool)
        var preset = origins()
        preset.compat_tool = "notproton-fex-rosetta-41428"
        XCTAssertNil(PresetSummary(preset, installed: installed).referenceTool)
        preset.compat_tool = ""
        XCTAssertNil(PresetSummary(preset, installed: installed).referenceTool)
    }

    func testEmptySnapshotRecoversExactInstalledDefaults() {
        var preset = origins()
        preset.compat_tool = "notproton-fex-41531"
        preset.default_snapshot = [:]
        let summary = PresetSummary(preset, installed: installed)
        XCTAssertNil(summary.referenceTool)
        XCTAssertEqual(summary.graphics[0].value, "DXMT")
        XCTAssertFalse(summary.graphics[0].reference)
        var current = preset
        current.default_snapshot = installed[preset.compat_tool]
        XCTAssertTrue(preset.matchesDefaults(of: current))
    }
}
