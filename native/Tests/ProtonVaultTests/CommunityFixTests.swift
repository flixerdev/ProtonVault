import XCTest
@testable import ProtonVault

final class CommunityFixTests: XCTestCase {
    func testResourceURLValidation() {
        for value in ["https://www.youtube.com/watch?v=example", "https://github.com/example/project", "https://youtu.be/example"] {
            XCTAssertNotNil(CommunityResource.validated(value))
        }
        for value in ["http://example.com", "file:///tmp/test", "javascript:alert(1)", "https://user:pass@example.com", "https://example.com:8080", "https://example.com/a b", "https://localhost"] {
            XCTAssertNil(CommunityResource.validated(value))
        }
    }
    func testNoSyntheticFixFallback() {
        XCTAssertTrue(CommunityDemoPost.samples.allSatisfy { $0.fix == nil })
    }
    func testFixLinkRoundTrip() throws {
        let url = try XCTUnwrap(CommunityResource.validated("https://github.com/example/project"))
        let fix = CommunityFix(kind:.included,instructions:"Follow the guide",resources:[CommunityResource(title:"Guide",url:url)])
        let decoded = try JSONDecoder().decode(CommunityFix.self,from:JSONEncoder().encode(fix))
        XCTAssertEqual(decoded.kind,.included)
        XCTAssertEqual(decoded.instructions,"Follow the guide")
        XCTAssertEqual(decoded.resources.first?.url,url)
        XCTAssertEqual(decoded.resources.first?.title,"Guide")
    }
}
