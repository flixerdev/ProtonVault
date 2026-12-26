import XCTest
@testable import ProtonVault
final class SetupPolicyTests: XCTestCase {
    func testFreshInstall() { XCTAssertTrue(SetupPolicy.shouldPresent(completed:false,existingLibrary:false,existingPlugin:false)) }
    func testExistingUsersAndCompletedSetup() {
        XCTAssertFalse(SetupPolicy.shouldPresent(completed:true,existingLibrary:false,existingPlugin:false))
        XCTAssertFalse(SetupPolicy.shouldPresent(completed:false,existingLibrary:true,existingPlugin:false))
        XCTAssertFalse(SetupPolicy.shouldPresent(completed:false,existingLibrary:false,existingPlugin:true))
    }
}
