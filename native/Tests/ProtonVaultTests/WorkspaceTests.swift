import XCTest
@testable import ProtonVault
final class WorkspaceTests: XCTestCase {
    func testNavigationDestinations() {
        XCTAssertEqual(WorkspaceDestination.workspace.map(\.rawValue), ["home", "all-presets", "community", "plugin", "activity"])
        XCTAssertEqual(WorkspaceDestination.settings.rawValue, "settings")
        XCTAssertEqual(Set(WorkspaceDestination.allCases.map(\.rawValue)).count, WorkspaceDestination.allCases.count)
    }
    func testPaletteSearchMultipleTermsAndAccents() {
        let commands = [
            WorkspaceCommand(id:"a",title:"Edit Balanced",subtitle:"Assassin’s Creed",icon:"slider",keywords:"preset configuration",perform:{}),
            WorkspaceCommand(id:"b",title:"Open Café",subtitle:"Game",icon:"gamecontroller",keywords:"library",perform:{}),
            WorkspaceCommand(id:"c",title:"Copy Balanced",subtitle:"RDR2",icon:"copy",keywords:"launch options",perform:{})
        ]
        XCTAssertEqual(WorkspaceCommand.search(commands,query:"  BALANCED   configuration ").map(\.id),["a"])
        XCTAssertEqual(WorkspaceCommand.search(commands,query:"cafe").map(\.id),["b"])
        XCTAssertEqual(WorkspaceCommand.search(commands,query:"balanced").map(\.id),["a","c"])
        XCTAssertEqual(WorkspaceCommand.search(commands,query:" ").count,3)
        XCTAssertTrue(WorkspaceCommand.search(commands,query:"missing").isEmpty)
    }
}

extension WorkspaceTests {
    func testApplyToolLifecycle() {
        func state(_ running: Bool, _ loading: Bool, _ current: String?) -> ApplyToolState {
            ApplyToolState.resolve(account: true, runner: "new", running: running, loading: loading, failed: false, current: current)
        }
        XCTAssertEqual(state(true, false, "old"), .steamOpen)
        XCTAssertEqual(state(false, true, nil), .checking)
        XCTAssertEqual(state(false, false, "old"), .ready)
        XCTAssertEqual(state(false, false, "new"), .applied)
        XCTAssertEqual(state(false, false, nil), .unavailable)
    }
    func testConfigurationDrift() {
        XCTAssertEqual(ApplyToolState.resolve(account: true, runner: "same", running: false, loading: false, failed: false, current: "same", optionsMatch: false), .optionsChanged)
        XCTAssertEqual(ApplyToolState.resolve(account: true, runner: "same", running: false, loading: false, failed: false, current: "same", defaultsMatch: false), .defaultsChanged)
        XCTAssertEqual(ApplyToolState.resolve(account: true, runner: "same", running: false, loading: false, failed: true, current: "same"), .unavailable)
    }
    func testLiveConfigurationRoundTrip() {
        for running in [true, false] {
            for matches in [true, false, true] {
                XCTAssertEqual(ApplyToolState.resolve(account: true, runner: "same", running: running, loading: false, failed: false, current: "same", optionsMatch: matches), matches ? .applied : .optionsChanged)
            }
        }
        XCTAssertEqual(ApplyToolState.resolve(account: true, runner: "same", running: true, loading: false, failed: false, current: "other"), .steamOpen)
    }
    func testLiveConfigurationStatus() {
        func state(_ optionsMatch: Bool) -> ApplyToolState {
            ApplyToolState.resolve(account: true, runner: "same", running: true, loading: false, failed: false, current: "same", optionsMatch: optionsMatch)
        }
        XCTAssertEqual(state(true), .applied)
        XCTAssertEqual(state(false), .optionsChanged)
        XCTAssertEqual(state(true), .applied)
    }
}
