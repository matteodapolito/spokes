import Foundation
import SpokesCore
import SpokesNetworking

/// Everything needed to call one provider with the user's key.
public struct ProviderConnection: Sendable, Equatable {
    public let provider: AIProvider
    public let baseURL: URL
    /// Nil for a local server that needs no key.
    public let apiKey: String?
    public let model: String

    public init(provider: AIProvider, baseURL: URL, apiKey: String?, model: String) {
        self.provider = provider
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.model = model
    }

    /// A request to `path` under the API root, authenticated the way the provider expects.
    func request(
        _ path: String, query: [URLQueryItem] = [], method: String = "GET", timeout: TimeInterval = 60
    ) -> URLRequest {
        var url = baseURL.appending(path: path)
        if !query.isEmpty { url.append(queryItems: query) }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        switch provider.wireFormat {
        case .anthropic:
            if let apiKey { request.setValue(apiKey, forHTTPHeaderField: "x-api-key") }
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        case .openAICompatible:
            if let apiKey { request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "authorization") }
        }
        return request
    }
}

/// Turns provider HTTP failures into errors the user can act on. Never logs bodies: they may
/// echo the user's text.
enum ProviderFailure {
    static func error(status: Int, body: Data, provider: AIProvider) -> SpokesError {
        switch status {
        case 401, 403:
            return .aiKeyRejected(provider: provider.displayName)
        case 402, 429, 529:
            return .aiRateLimited(provider: provider.displayName)
        default:
            let message =
                Self.message(in: body)
                ?? String(localized: "\(provider.displayName) returned an error (\(status)).")
            return .server(code: "provider_\(status)", message: message)
        }
    }

    /// The `error.message` of an Anthropic, OpenAI or Gemini error body.
    static func message(in body: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: body) else { return nil }
        let object = (json as? [Any])?.first ?? json
        guard let dictionary = object as? [String: Any] else { return nil }
        if let error = dictionary["error"] as? [String: Any], let message = error["message"] as? String {
            return message
        }
        return dictionary["error"] as? String ?? dictionary["message"] as? String
    }

    static func error(_ error: Error, connection: ProviderConnection) -> Error {
        guard let urlError = error as? URLError else { return error }
        if urlError.code == .cancelled { return CancellationError() }
        if connection.provider == .custom, [.cannotConnectToHost, .cannotFindHost].contains(urlError.code) {
            let host = connection.baseURL.host() ?? ""
            return SpokesError.server(
                code: "unreachable",
                message: String(localized: "Nothing is answering at \(host). Is your AI server running?")
            )
        }
        return SpokesError.network
    }
}

extension URLSession {
    /// Sends `request` and returns the byte stream, or throws the provider's error.
    func providerBytes(for request: URLRequest, connection: ProviderConnection) async throws -> AsyncBytes {
        let bytes: AsyncBytes
        let response: URLResponse
        do {
            (bytes, response) = try await self.bytes(for: request)
        } catch {
            throw ProviderFailure.error(error, connection: connection)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            var body = Data()
            for try await byte in bytes {
                body.append(byte)
                if body.count > 65_536 { break }
            }
            Log.network.error(
                "\(connection.provider.rawValue, privacy: .public) answered \(status, privacy: .public)")
            throw ProviderFailure.error(status: status, body: body, provider: connection.provider)
        }
        return bytes
    }

    /// Sends `request` and returns the whole body, or throws the provider's error.
    func providerData(for request: URLRequest, connection: ProviderConnection) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await self.data(for: request)
        } catch {
            throw ProviderFailure.error(error, connection: connection)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            Log.network.error(
                "\(connection.provider.rawValue, privacy: .public) answered \(status, privacy: .public)")
            throw ProviderFailure.error(status: status, body: data, provider: connection.provider)
        }
        return data
    }
}

/// One piece of a provider's stream.
enum StreamPiece: Equatable {
    case text(String)
    case done
    case ignore
}

/// Streams a provider's answer as `IntelligenceEvent`s, whatever its wire format.
struct StreamingRun {
    let session: URLSession
    let connection: ProviderConnection
    let request: URLRequest
    let parse: @Sendable (ServerSentEvent) throws -> StreamPiece

    func events() -> AsyncThrowingStream<IntelligenceEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                let started = ContinuousClock.now
                do {
                    let bytes = try await session.providerBytes(for: request, connection: connection)
                    var finished = false
                    for try await event in bytes.serverSentEvents() {
                        switch try parse(event) {
                        case .text(let text): continuation.yield(.delta(text))
                        case .done: finished = true
                        case .ignore: continue
                        }
                        if finished { break }
                    }
                    continuation.yield(.finished)
                    let milliseconds = Int((ContinuousClock.now - started) / .milliseconds(1))
                    Log.actions.info(
                        "AI run on \(connection.provider.rawValue, privacy: .public) took \(milliseconds, privacy: .public) ms"
                    )
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: ProviderFailure.error(error, connection: connection))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
