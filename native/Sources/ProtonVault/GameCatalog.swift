import Foundation

struct GameCatalogProfile: Decodable, Equatable, Sendable {
    let appid: String
    let title: String
    let source: String
    let status: String
    let sourceUrl: String
    let provenance: String
    let rendererHint: String?
    let recipeAvailable: Bool

    var safeRenderer: String? {
        guard source == "highball",
              ["verified-local", "reported-upstream", "community"].contains(status),
              let rendererHint, ["dxmt", "d3dmetal", "dxvk", "wined3d"].contains(rendererHint)
        else { return nil }
        return rendererHint
    }
}

enum GameCatalogError: Error {
    case invalidIdentity
    case invalidProfile
}

struct GameCatalogResult: Decodable, Equatable, Sendable {
    let appid: String
    let recognition: String
    let profile: GameCatalogProfile?

    static func validAppID(_ id: String) -> Bool {
        guard let value = UInt32(id), value > 0 else { return false }
        return String(value) == id
    }

    static func decode(_ data: Data, expectedAppID: String) throws -> Self {
        let result = try JSONDecoder().decode(Self.self, from: data)
        guard validAppID(expectedAppID), result.appid == expectedAppID,
              result.recognition == "steam-appid" else { throw GameCatalogError.invalidIdentity }
        if let p = result.profile {
            guard p.appid == expectedAppID, p.source == "highball",
                  p.sourceUrl == "https://gethighball.com/data/steam/\(expectedAppID).json",
                  !p.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  ["verified-local", "reported-upstream", "community", "blocked-anticheat", "blocked-publisher"].contains(p.status)
            else { throw GameCatalogError.invalidProfile }
        }
        return result
    }
}
