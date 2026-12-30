import Foundation

struct GameCatalogClient: Sendable {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, Int)
    let baseURL: URL
    private let transport: Transport

    init(baseURL: URL, transport: @escaping Transport = { request in
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 10
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        let session = URLSession(configuration: config, delegate: CatalogRedirectGuard(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw CatalogClientError.invalidResponse }
        return (data, http.statusCode)
    }) {
        self.baseURL = baseURL
        self.transport = transport
    }

    func lookup(_ appid: String) async throws -> GameCatalogResult {
        guard GameCatalogResult.validAppID(appid) else { throw GameCatalogError.invalidIdentity }
        guard let c = URLComponents(url: baseURL, resolvingAgainstBaseURL: false),
              c.user == nil, c.password == nil, c.query == nil, c.fragment == nil,
              c.path.isEmpty || c.path == "/",
              c.host != nil,
              c.scheme == "https" || (c.scheme == "http" && c.host == "127.0.0.1")
        else { throw CatalogClientError.invalidResponse }
        let url = baseURL.appendingPathComponent("catalog").appendingPathComponent("games").appendingPathComponent(appid)
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, status) = try await transport(request)
        try Task.checkCancellation()
        guard status == 200 else { throw CatalogClientError.httpStatus(status) }
        guard data.count <= 262144 else { throw CatalogClientError.invalidResponse }
        return try GameCatalogResult.decode(data, expectedAppID: appid)
    }
}

enum CatalogClientError: Error {
    case invalidResponse
    case httpStatus(Int)
}

private final class CatalogRedirectGuard: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
