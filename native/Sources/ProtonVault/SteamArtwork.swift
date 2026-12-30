import AppKit
import Foundation
import ImageIO
import SwiftUI

enum SteamArtwork {
    enum Kind { case icon, hero, largeIcon, logo }
    private static let imageCache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 128
        cache.totalCostLimit = 48 * 1024 * 1024
        return cache
    }()
    static func invalidate() { imageCache.removeAllObjects() }

    static func candidates(appid: String, kind: Kind, cache: URL) -> [URL] {
        guard !appid.isEmpty, appid.allSatisfy({ $0.isASCII && $0.isNumber }) else { return [] }
        let fm = FileManager.default
        let folder = cache.appendingPathComponent(appid, isDirectory: true)
        let children = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
        // Steam's newer cache uses one content-hash subdirectory per asset.
        let nested = children.filter {
            $0.lastPathComponent.range(of: #"^[a-fA-F0-9]{40,64}$"#, options: .regularExpression) != nil &&
            (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        }.sorted {
            let a = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let b = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return a == b ? $0.path < $1.path : a > b
        }
        let names: [String]
        switch kind {
        case .logo: names = ["logo.png", "library_logo.png"]
        case .hero: names = ["library_hero.jpg", "library_hero.png", "header.jpg", "header.png", "library_capsule.jpg", "library_600x900.jpg"]
        case .icon: names = ["icon.jpg", "icon.png", "library_capsule.jpg", "library_600x900.jpg", "library_capsule.png", "header.jpg"]
        case .largeIcon: names = ["icon.png", "icon.jpg", "library_600x900.jpg", "library_capsule.jpg", "library_capsule.png", "header.jpg", "header.png", "library_hero.jpg"]
        }
        var result: [URL] = []
        if kind == .icon {
            // Steam often stores the small client icon as a hash-named JPG.
            result += children.filter {
                $0.lastPathComponent.range(of: #"^[a-fA-F0-9]{40,64}\.(jpg|png)$"#, options: .regularExpression) != nil
            }.sorted { $0.path < $1.path }
        }
        for name in names {
            result.append(folder.appendingPathComponent(name))
            result += nested.map { $0.appendingPathComponent(name) }
            result.append(cache.appendingPathComponent(appid + "_" + name))
        }
        return result
    }

    static func squareThumbnail(_ url: URL, pixels: Int = 160) -> NSImage? {
        guard pixels > 0, pixels <= 512,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = properties[kCGImagePropertyPixelWidth] as? Int,
              let h = properties[kCGImagePropertyPixelHeight] as? Int,
              min(w,h) >= 128, max(w,h) <= 16384 else { return nil }
        let maxPixel = min(2048, Int(ceil(Double(max(w,h)) / Double(min(w,h)) * Double(pixels))))
        guard let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ] as CFDictionary) else { return nil }
        let side = min(decoded.width, decoded.height)
        guard side >= 1, let cropped = decoded.cropping(to: CGRect(x:(decoded.width-side)/2,y:(decoded.height-side)/2,width:side,height:side)),
              let context = CGContext(data:nil,width:pixels,height:pixels,bitsPerComponent:8,bytesPerRow:pixels*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(cropped,in:CGRect(x:0,y:0,width:pixels,height:pixels))
        guard let output = context.makeImage() else { return nil }
        let rep = NSBitmapImageRep(cgImage: output)
        rep.size = NSSize(width: pixels, height: pixels)
        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        return image
    }
    static func decodedHero(_ url: URL) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1920,
                kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else { return nil }
        let rep = NSBitmapImageRep(cgImage: image)
        let result = NSImage(size: rep.size)
        result.addRepresentation(rep)
        return result
    }
    // Preserve original pixel dimensions and transparency. Never use the
    // square thumbnail pipeline for a publisher's wordmark.
    static func decodedLogo(_ url: URL) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = properties[kCGImagePropertyPixelWidth] as? Int,
              let h = properties[kCGImagePropertyPixelHeight] as? Int,
              w >= 128, h >= 40, max(w, h) <= 4096,
              w * h <= 8_388_608,
              let cg = CGImageSourceCreateImageAtIndex(source, 0, [
                kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary),
              cg.alphaInfo == .premultipliedLast || cg.alphaInfo == .premultipliedFirst ||
                cg.alphaInfo == .last || cg.alphaInfo == .first else { return nil }
        // Find the nontransparent bounding box at original resolution.
        // Crop only empty canvas, keeping faint antialiasing and shadows.
        guard let context = CGContext(data: nil, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                CGBitmapInfo.byteOrder32Big.rawValue) else { return nil }
        context.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        var left = w, right = -1, top = h, bottom = -1
        for y in 0..<h {
            for x in 0..<w where pixels[(y * w + x) * 4 + 3] > 4 {
                left = min(left, x); right = max(right, x)
                top = min(top, y); bottom = max(bottom, y)
            }
        }
        guard right >= left, bottom >= top else { return nil }
        let padding = 3
        left = max(0, left - padding); right = min(w - 1, right + padding)
        top = max(0, top - padding); bottom = min(h - 1, bottom + padding)
        // Crop the decoded bitmap, so scan and crop use identical row order.
        guard let bitmap = context.makeImage(),
              let cropped = bitmap.cropping(to: CGRect(x: left, y: top,
                  width: right - left + 1, height: bottom - top + 1)),
              cropped.width >= 64, cropped.height >= 20 else { return nil }
        let rep = NSBitmapImageRep(cgImage: cropped)
        rep.size = NSSize(width: cropped.width, height: cropped.height)
        let result = NSImage(size: rep.size)
        result.addRepresentation(rep)
        return result
    }

    /// Fit visible artwork, never the original transparent canvas.
    static func logoDisplaySize(_ image: NSImage, maxWidth: CGFloat, maxHeight: CGFloat = 88) -> CGSize {
        let w = image.size.width, h = image.size.height
        guard w > 0, h > 0, maxWidth > 0, maxHeight > 0 else { return .zero }
        // Prefer native Retina resolution; allow at most 1.25x physical-pixel
        // enlargement for short publisher assets rather than tiny wordmarks.
        let scale = min(0.625, maxWidth / w, maxHeight / h)
        return CGSize(width: w * scale, height: h * scale)
    }

    // Public Steam metadata resolves modern hash-based artwork paths.
    // No account credentials or local Steam data are sent.
    static func remoteImage(appid: String, kind: Kind) async -> NSImage? {
        guard let id = UInt32(appid), id > 0, String(id) == appid else { return nil }
        if let cached = cached(appid: appid, kind: kind) { return cached }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 15
        config.httpShouldSetCookies = false
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }
        let input: [String: Any] = ["ids": [["appid": id]], "context": ["language": "english"], "data_request": ["include_assets": true]]
        var urls: [URL] = []
        if let json = try? JSONSerialization.data(withJSONObject: input),
           let query = String(data: json, encoding: .utf8) {
            var endpoint = URLComponents(string: "https://api.steampowered.com/IStoreBrowseService/GetItems/v1/")!
            endpoint.queryItems = [URLQueryItem(name: "input_json", value: query)]
            if let url = endpoint.url, let (data, response) = try? await session.data(from: url),
               (response as? HTTPURLResponse)?.statusCode == 200,
               let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
               let payload = root["response"] as? [String: Any],
               let items = payload["store_items"] as? [[String: Any]],
               let assets = items.first?["assets"] as? [String: Any] {
                let keys = kind == .logo ? ["library_logo", "logo"] : kind == .hero ? ["library_hero", "main_capsule", "header"] : ["library_capsule", "header", "main_capsule"]
                for key in keys {
                    guard let path = assets[key] as? String,
                          path.range(of: #"^([a-fA-F0-9]{40,64}/)?[a-zA-Z0-9_]+[.](jpg|png)$"#, options: .regularExpression) != nil,
                          let url = URL(string: "https://shared.steamstatic.com/store_item_assets/steam/apps/\(appid)/\(path)") else { continue }
                    urls.append(url)
                }
            }
        }
        let names = kind == .logo ? ["logo.png", "library_logo.png"] : kind == .hero ? ["library_hero.jpg", "header.jpg"] : ["library_600x900.jpg", "header.jpg"]
        for name in names {
            if let url = URL(string: "https://shared.steamstatic.com/store_item_assets/steam/apps/\(appid)/\(name)"), !urls.contains(url) { urls.append(url) }
        }
        for url in urls {
            guard !Task.isCancelled else { return nil }
            guard let (data, response) = try? await session.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  response.mimeType?.hasPrefix("image/") == true, data.count <= 12 * 1024 * 1024,
                  let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: kind == .logo ? 1024 : kind == .hero ? 1920 : 320
                  ] as CFDictionary) else { continue }
            if kind == .logo {
                let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
                defer { try? FileManager.default.removeItem(at: temporary) }
                if (try? data.write(to: temporary)) != nil, let logo = decodedLogo(temporary) {
                    return logo
                }
                continue
            }
            let rep = NSBitmapImageRep(cgImage: cg)
            let image = NSImage(size: rep.size)
            image.addRepresentation(rep)
            imageCache.setObject(image, forKey: (appid + ":" + String(describing: kind)) as NSString, cost: cg.width * cg.height * 4)
            return image
        }
        return nil
    }

    static func cached(appid: String, kind: Kind) -> NSImage? {
        imageCache.object(forKey: (appid + ":" + String(describing: kind)) as NSString)
    }
    static func image(appid: String, kind: Kind) -> NSImage? {
        let cache = Vault.steam.appendingPathComponent("appcache/librarycache")
        let key = (appid + ":" + String(describing: kind)) as NSString
        if let image = imageCache.object(forKey: key) { return image }
        let image = candidates(appid: appid, kind: kind, cache: cache).lazy.compactMap { url in
            kind == .logo ? decodedLogo(url) : (kind == .largeIcon ? squareThumbnail(url) : (kind == .hero ? decodedHero(url) : NSImage(contentsOf: url)))
        }.first { $0.isValid }
        if let image {
            let cost = image.representations.map { $0.pixelsWide * $0.pixelsHigh * 4 }.max() ?? 102400
            imageCache.setObject(image, forKey: key, cost: cost)
        }
        return image
    }
}

/// Decoding and filesystem traversal run on a serial utility queue, never during layout.
private let artworkWorker = DispatchQueue(label: "ProtonVault.artwork", qos: .userInitiated)
struct AsyncSteamArt<Placeholder: View>: View {
    let appid: String
    let kind: SteamArtwork.Kind
    @ViewBuilder let placeholder: () -> Placeholder
    @State private var loaded: NSImage?
    @State private var loadedKey: String?
    private var artKey: String { appid + ":" + String(describing: kind) }
    var body: some View {
        GeometryReader { proxy in
            if let image = (loadedKey == artKey ? loaded : nil) ?? SteamArtwork.cached(appid: appid, kind: kind) {
                Image(nsImage: image).resizable().interpolation(.high).scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height).clipped()
            } else {
                placeholder().frame(width: proxy.size.width, height: proxy.size.height)
            }
        }.task(id: appid + ":" + String(describing: kind)) {
            if let cached = SteamArtwork.cached(appid: appid, kind: kind) { loaded = cached; loadedKey = artKey; return }
            let image = await withCheckedContinuation { continuation in
                artworkWorker.async { continuation.resume(returning: SteamArtwork.image(appid: appid, kind: kind)) }
            }
            guard !Task.isCancelled else { return }
            if let image { loaded = image } else { loaded = await SteamArtwork.remoteImage(appid: appid, kind: kind) }
            guard !Task.isCancelled else { return }
            loadedKey = artKey
        }
    }
}

/// A title-sized original Steam logo, constrained independently of hero art.
struct SteamGameTitle: View {
    let game: Game
    var height: CGFloat = 88
    var maxWidth: CGFloat = 360
    var fallbackFont: Font = .system(size: 32, weight: .bold)
    var alignment: Alignment = .bottomLeading
    @State private var loaded: NSImage?
    @State private var loadedID: String?
    var body: some View {
        let image = (loadedID == game.id ? loaded : nil) ?? SteamArtwork.cached(appid: game.id, kind: .logo)
        GeometryReader { proxy in
            if let image {
                let size = SteamArtwork.logoDisplaySize(image, maxWidth: min(maxWidth, proxy.size.width), maxHeight: height)
                Image(nsImage: image)
                    .resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                    .frame(width: size.width, height: size.height)
                    .shadow(color: .white.opacity(0.20), radius: 1.5)
                    .shadow(color: .black.opacity(0.65), radius: 3, y: 1)
                    .accessibilityLabel(game.name)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            } else {
                Text(game.name).font(fallbackFont).lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            }
        }
        .frame(height: height)
        .task(id: game.id) {
            let id = game.id
            if let cached = SteamArtwork.cached(appid: id, kind: .logo) {
                loaded = cached; loadedID = id; return
            }
            let image = await withCheckedContinuation { continuation in
                artworkWorker.async { continuation.resume(returning: SteamArtwork.image(appid: id, kind: .logo)) }
            }
            guard !Task.isCancelled else { return }
            let resolved = if let image { image } else { await SteamArtwork.remoteImage(appid: id, kind: .logo) }
            guard !Task.isCancelled else { return }
            loaded = resolved
            loadedID = id
        }
    }
}
