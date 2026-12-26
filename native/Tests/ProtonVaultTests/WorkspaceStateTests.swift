import XCTest
@testable import ProtonVault

final class WorkspaceStateTests: XCTestCase {
    private func preset() -> Preset {
        Preset(appid: "123", game_name: "Game", name: "Balanced", launch_options: "", compat_tool: "", executable_name: "")
    }
    func testFavoritesToggle() {
        let added = WorkspaceState.toggle("123", in: "456")
        XCTAssertEqual(WorkspaceState.favorites(added), Set(["123", "456"]))
        XCTAssertEqual(WorkspaceState.toggle("123", in: added), "456")
    }
    func testActivityRecoveryAndLimit() {
        var storage = "invalid"
        for i in 0..<105 { storage = WorkspaceState.record("Event \(i)", in: storage) }
        let events = WorkspaceState.events(storage)
        XCTAssertEqual(events.count, 100)
        XCTAssertEqual(events.first?.title, "Event 104")
        XCTAssertEqual(events.last?.title, "Event 5")
    }
    func testImportAndMergePreserveOriginal() throws {
        let original = preset()
        let encoder = JSONEncoder()
        let single = try WorkspaceState.decodeImport(encoder.encode(original))
        let backup = try WorkspaceState.decodeImport(encoder.encode([original]))
        XCTAssertEqual(single.first?.id, original.id)
        let merged = WorkspaceState.merge([original], incoming: backup)
        XCTAssertEqual(merged.count, 2)
        XCTAssertEqual(merged.first?.id, original.id)
        XCTAssertNotEqual(merged.last?.id, original.id)
        XCTAssertThrowsError(try WorkspaceState.decodeImport(encoder.encode([original, original])))
        XCTAssertThrowsError(try WorkspaceState.decodeImport(encoder.encode([Preset]())))
        var invalid = original
        invalid.appid = "../bad"
        XCTAssertThrowsError(try WorkspaceState.decodeImport(encoder.encode(invalid)))
    }
}
