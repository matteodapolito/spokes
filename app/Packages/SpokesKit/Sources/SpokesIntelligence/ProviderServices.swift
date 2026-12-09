import Foundation
import SpokesCore
import SpokesNetworking

/// The Anthropic Messages API, called from the Mac with the user's key.
public struct AnthropicService: IntelligenceServing {
    private let connection: ProviderConnection
    private let session: URLSession

    public init(connection: ProviderConnection, session: URLSession = .shared) {
        self.connection = connection
        self.session = session
    }

    public func run(_ request: IntelligenceRequest) -> AsyncThrowingStream<IntelligenceEvent, Error> {
        var urlRequest = connection.request("messages", method: "POST")
        let body: [String: Any] = [
            "model": connection.model,
            "max_tokens": 4096,
            "stream": true,
            "system": Prompt.system,
            "messages": [["role": "user", "content": Prompt.user(for: request)]],
        ]
        do {
            urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            return AsyncThrowingStream { $0.finish(throwing: error) }
        }
        let provider = connection.provider
        return StreamingRun(session: session, connection: connection, request: urlRequest) {
            try AnthropicStream.piece(from: $0, provider: provider)
        }.events()
    }
}

enum AnthropicStream {
    private struct Delta: Decodable {
        struct Inner: Decodable { let text: String? }
        let delta: Inner
    }

    static func piece(from event: ServerSentEvent, provider: AIProvider) throws -> StreamPiece {
        switch event.event {
        case "content_block_delta":
            let delta = try JSONDecoder().decode(Delta.self, from: Data(event.data.utf8))
            return delta.delta.text.map(StreamPiece.text) ?? .ignore
        case "message_stop":
            return .done
        case "error":
            let body = Data(event.data.utf8)
            if event.data.contains("overloaded") { throw SpokesError.aiRateLimited(provider: provider.displayName) }
            throw SpokesError.server(
                code: "provider_stream",
                message: ProviderFailure.message(in: body)
                    ?? String(localized: "\(provider.displayName) stopped with an error."))
        default:
            return .ignore
        }
    }
}

/// The OpenAI Chat Completions API: OpenAI, Gemini's OpenAI-compatible endpoint, OpenRouter,
/// and local servers such as Ollama or LM Studio.
public struct OpenAICompatibleService: IntelligenceServing {
    private let connection: ProviderConnection
    private let session: URLSession

    public init(connection: ProviderConnection, session: URLSession = .shared) {
        self.connection = connection
        self.session = session
    }

    public func run(_ request: IntelligenceRequest) -> AsyncThrowingStream<IntelligenceEvent, Error> {
        var urlRequest = connection.request("chat/completions", method: "POST")
        // No token limit: newer OpenAI models reject `max_tokens`, and the answer is short anyway.
        let body: [String: Any] = [
            "model": connection.model,
            "stream": true,
            "messages": [
                ["role": "system", "content": Prompt.system],
                ["role": "user", "content": Prompt.user(for: request)],
            ],
        ]
        do {
            urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            return AsyncThrowingStream { $0.finish(throwing: error) }
        }
        let provider = connection.provider
        return StreamingRun(session: session, connection: connection, request: urlRequest) {
            try OpenAIStream.piece(from: $0, provider: provider)
        }.events()
    }
}

enum OpenAIStream {
    private struct Chunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable { let content: String? }
            let delta: Delta?
        }
        let choices: [Choice]?
    }

    static func piece(from event: ServerSentEvent, provider: AIProvider) throws -> StreamPiece {
        let data = event.data.trimmingCharacters(in: .whitespaces)
        if data == "[DONE]" { return .done }
        guard !data.isEmpty else { return .ignore }
        let body = Data(data.utf8)
        if data.contains("\"error\""), let message = ProviderFailure.message(in: body) {
            throw SpokesError.server(code: "provider_stream", message: message)
        }
        let chunk = try JSONDecoder().decode(Chunk.self, from: body)
        let text = chunk.choices?.compactMap { $0.delta?.content }.joined() ?? ""
        return text.isEmpty ? .ignore : .text(text)
    }
}

/// Used when no provider is connected: every AI action asks the user to set one up.
public struct UnavailableIntelligenceService: IntelligenceServing {
    public init() {}

    public func run(_ request: IntelligenceRequest) -> AsyncThrowingStream<IntelligenceEvent, Error> {
        AsyncThrowingStream { $0.finish(throwing: SpokesError.aiNotSetUp) }
    }
}

extension ProviderConnection {
    /// The service that speaks this provider's API.
    public func makeService(session: URLSession = .shared) -> IntelligenceServing {
        switch provider.wireFormat {
        case .anthropic: AnthropicService(connection: self, session: session)
        case .openAICompatible: OpenAICompatibleService(connection: self, session: session)
        }
    }
}
