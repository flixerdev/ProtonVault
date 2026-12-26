import XCTest
import AppKit
@testable import ProtonVault

final class AppLifecycleTests: XCTestCase {
    @MainActor func testClosingLastWindowDoesNotTerminate() {
        XCTAssertFalse(VaultAppDelegate().applicationShouldTerminateAfterLastWindowClosed(NSApplication.shared))
    }
}
