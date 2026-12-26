import XCTest
import AppKit
@testable import ProtonVault

final class LogoLayoutTests: XCTestCase {
    func testTransparentPaddingCroppedWithoutResampling() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: url) }
        let context = try XCTUnwrap(CGContext(data: nil, width: 640, height: 360,
            bitsPerComponent: 8, bytesPerRow: 640 * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.clear(CGRect(x: 0, y: 0, width: 640, height: 360))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 40, y: 20, width: 400, height: 160))
        let rep = NSBitmapImageRep(cgImage: try XCTUnwrap(context.makeImage()))
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: url)
        let logo = try XCTUnwrap(SteamArtwork.decodedLogo(url))
        XCTAssertEqual(logo.size.width, 406)
        XCTAssertEqual(logo.size.height, 166)
        let cropped = try XCTUnwrap(logo.representations.first as? NSBitmapImageRep)
        XCTAssertGreaterThan(cropped.colorAt(x: 200, y: 80)?.alphaComponent ?? 0, 0.9)
        XCTAssertLessThan(cropped.colorAt(x: 0, y: 0)?.alphaComponent ?? 1, 0.1)
        let size = SteamArtwork.logoDisplaySize(logo, maxWidth: 250)
        XCTAssertLessThanOrEqual(size.width, 250)
        XCTAssertLessThanOrEqual(size.height, 88)
        XCTAssertEqual(size.width / size.height, 406.0 / 166.0, accuracy: 0.001)
    }
}
