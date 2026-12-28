import XCTest
@testable import ProtonVault

final class CommunitySessionStoreTests: XCTestCase {
    func testPersistenceAndRemoval() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = CommunitySessionStore(directory: dir)
        XCTAssertNil(try store.load())
        try store.save("fixture-token")
        XCTAssertEqual(try CommunitySessionStore(directory: dir).load(), "fixture-token")
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: dir.path)[.posixPermissions] as? Int, 0o700)
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: dir.appendingPathComponent("session").path)[.posixPermissions] as? Int, 0o600)
        try store.save("replacement")
        XCTAssertEqual(try store.load(), "replacement")
        try store.remove()
        XCTAssertNil(try store.load())
    }
    func testRejectsSymlink() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = CommunitySessionStore(directory: dir)
        try store.save("fixture")
        try store.remove()
        let target = dir.appendingPathComponent("target")
        try Data("untouched".utf8).write(to: target)
        try FileManager.default.createSymbolicLink(at: dir.appendingPathComponent("session"), withDestinationURL: target)
        XCTAssertThrowsError(try store.load())
        try store.save("replacement")
        XCTAssertEqual(try String(contentsOf: target, encoding: .utf8), "untouched")
    }
}
