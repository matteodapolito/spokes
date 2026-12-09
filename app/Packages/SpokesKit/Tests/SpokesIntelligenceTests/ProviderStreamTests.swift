import Foundation
import SpokesCore
import SpokesNetworking
import Testing

@testable import SpokesIntelligence

@Suite struct ProviderStreamTests {
    @Test func openAIChunksBecomeText() throws {
        let event = ServerSentEvent(event: "message", data: #"{"choices":[{"delta":{"content":"Ciao"}}]}"#)
        #expect(try OpenAIStream.piece(from: event, provider: .openAI) == .text("Ciao"))
    }

    @Test func openAIDoneAndEmptyChunks() throws {
        #expect(try OpenAIStream.piece(from: .init(event: "message", data: "[DONE]"), provider: .openAI) == .done)
        let roleOnly = ServerSentEvent(event: "message", data: #"{"choices":[{"delta":{"role":"assistant"}}]}"#)
        #expect(try OpenAIStream.piece(from: roleOnly, provider: .openAI) == .ignore)
        let usage = ServerSentEvent(event: "message", data: #"{"choices":[],"usage":{"total_tokens":3}}"#)
        #expect(try OpenAIStream.piece(from: usage, provider: .openRouter) == .ignore)
    }

    @Test func openAIStreamErrorsThrowTheProviderMessage() {
        let event = ServerSentEvent(event: "message", data: #"{"error":{"message":"Model is busy"}}"#)
        #expect(throws: SpokesError.server(code: "provider_stream", message: "Model is busy")) {
            try OpenAIStream.piece(from: event, provider: .openRouter)
        }
    }

    @Test func anthropicEvents() throws {
        let delta = ServerSentEvent(
            event: "content_block_delta",
            data: #"{"type":"content_block_delta","delta":{"type":"text_delta","text":"Hi"}}"#)
        #expect(try AnthropicStream.piece(from: delta, provider: .anthropic) == .text("Hi"))
        #expect(
            try AnthropicStream.piece(from: .init(event: "message_stop", data: "{}"), provider: .anthropic) == .done)
        #expect(try AnthropicStream.piece(from: .init(event: "ping", data: "{}"), provider: .anthropic) == .ignore)
        let overloaded = ServerSentEvent(
            event: "error", data: #"{"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#)
        #expect(throws: SpokesError.aiRateLimited(provider: "Anthropic")) {
            try AnthropicStream.piece(from: overloaded, provider: .anthropic)
        }
    }

    @Test func httpFailuresMapToActionableErrors() {
        #expect(
            ProviderFailure.error(status: 401, body: Data(), provider: .openAI) == .aiKeyRejected(provider: "OpenAI"))
        #expect(
            ProviderFailure.error(status: 429, body: Data(), provider: .gemini)
                == .aiRateLimited(provider: "Google Gemini"))
        let gemini = Data(#"[{"error":{"code":400,"message":"Model not found"}}]"#.utf8)
        #expect(
            ProviderFailure.error(status: 400, body: gemini, provider: .gemini)
                == .server(code: "provider_400", message: "Model not found"))
    }

    @Test func requestsAuthenticateTheProviderWay() throws {
        let anthropic = ProviderConnection(
            provider: .anthropic, baseURL: try #require(AIProvider.anthropic.defaultBaseURL), apiKey: "sk-ant-x",
            model: "m")
        let request = anthropic.request("messages", method: "POST")
        #expect(request.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(request.value(forHTTPHeaderField: "x-api-key") == "sk-ant-x")
        #expect(request.value(forHTTPHeaderField: "authorization") == nil)

        let local = ProviderConnection(
            provider: .custom, baseURL: try #require(URL(string: "http://localhost:11434/v1")), apiKey: nil, model: "m")
        let localRequest = local.request("chat/completions", method: "POST")
        #expect(localRequest.url?.absoluteString == "http://localhost:11434/v1/chat/completions")
        #expect(localRequest.value(forHTTPHeaderField: "authorization") == nil)
    }
}
