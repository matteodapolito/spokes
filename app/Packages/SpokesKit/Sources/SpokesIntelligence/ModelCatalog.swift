import Foundation
import SpokesCore

/// The models a provider offers, read from its own `/models` endpoint: Spokes ships no model
/// id. Loading the list also proves the key works.
public enum ModelCatalog {
    public static func models(for connection: ProviderConnection, session: URLSession = .shared) async throws
        -> [AIModel]
    {
        let query = connection.provider == .anthropic ? [URLQueryItem(name: "limit", value: "1000")] : []
        let request = connection.request("models", query: query, timeout: 20)
        let data = try await session.providerData(for: request, connection: connection)
        return try parse(data, provider: connection.provider)
    }

    private struct Listing: Decodable {
        struct Entry: Decodable {
            let id: String
            let name: String?
            let displayName: String?
            let created: Int?

            enum CodingKeys: String, CodingKey {
                case id, name, created
                case displayName = "display_name"
            }
        }
        let data: [Entry]
    }

    /// Parts of model ids that are not chat models: embeddings, speech, images, moderation.
    static let nonChatFragments = [
        "embed", "whisper", "tts", "dall-e", "davinci", "babbage", "moderation", "image", "imagen", "audio",
        "realtime", "transcribe", "search", "aqa", "veo", "sora", "computer-use", "codex",
    ]

    static func parse(_ data: Data, provider: AIProvider) throws -> [AIModel] {
        let entries = try JSONDecoder().decode(Listing.self, from: data).data
        var models: [(model: AIModel, created: Int)] = entries.compactMap { entry in
            let id = entry.id.hasPrefix("models/") ? String(entry.id.dropFirst("models/".count)) : entry.id
            if provider == .openAI || provider == .gemini {
                let lowered = id.lowercased()
                if nonChatFragments.contains(where: lowered.contains) { return nil }
            }
            return (AIModel(id: id, name: entry.displayName ?? entry.name), entry.created ?? 0)
        }
        switch provider {
        case .anthropic, .gemini:
            break  // Already newest first, as the provider lists them.
        case .openAI:
            models.sort { $0.created > $1.created }
        case .openRouter, .custom:
            models.sort { $0.model.name.localizedStandardCompare($1.model.name) == .orderedAscending }
        }
        var seen = Set<String>()
        return models.map(\.model).filter { seen.insert($0.id).inserted }
    }
}
