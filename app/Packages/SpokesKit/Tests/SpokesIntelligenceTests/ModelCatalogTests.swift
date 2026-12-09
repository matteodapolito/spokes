import Foundation
import SpokesCore
import Testing

@testable import SpokesIntelligence

@Suite struct ModelCatalogTests {
    @Test func openAIKeepsChatModelsNewestFirst() throws {
        let json = """
            {"data":[
              {"id":"gpt-old","created":1},
              {"id":"text-embedding-3-large","created":9},
              {"id":"whisper-1","created":8},
              {"id":"gpt-new","created":5}
            ]}
            """
        let models = try ModelCatalog.parse(Data(json.utf8), provider: .openAI)
        #expect(models.map(\.id) == ["gpt-new", "gpt-old"])
    }

    @Test func geminiDropsTheModelsPrefix() throws {
        let json = #"{"object":"list","data":[{"id":"models/gemini-pro"},{"id":"models/text-embedding-004"}]}"#
        let models = try ModelCatalog.parse(Data(json.utf8), provider: .gemini)
        #expect(models.map(\.id) == ["gemini-pro"])
    }

    @Test func anthropicUsesDisplayNames() throws {
        let json = #"{"data":[{"id":"claude-a","display_name":"Claude A","type":"model"}],"has_more":false}"#
        let models = try ModelCatalog.parse(Data(json.utf8), provider: .anthropic)
        #expect(models == [AIModel(id: "claude-a", name: "Claude A")])
    }

    @Test func openRouterSortsByName() throws {
        let json = #"{"data":[{"id":"z/b","name":"Zeta"},{"id":"a/a","name":"Alpha"},{"id":"a/a","name":"Alpha"}]}"#
        let models = try ModelCatalog.parse(Data(json.utf8), provider: .openRouter)
        #expect(models.map(\.name) == ["Alpha", "Zeta"])
    }
}
