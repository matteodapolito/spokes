import Foundation
import SpokesContext
import SpokesCore
import Testing

@Suite struct WheelResolverTests {
    private func context(_ bundleIdentifier: String?) -> AppContext {
        AppContext(appName: nil, bundleIdentifier: bundleIdentifier, processIdentifier: nil, windowTitle: nil)
    }

    @Test func unknownAppUsesTheDefaultProfileAndWheel() {
        let configuration = BuiltIns.configuration
        let resolution = WheelResolver.resolve(configuration, for: context("com.example.unknown"))
        #expect(resolution.profile == BuiltIns.defaultProfile)
        #expect(resolution.actions.map(\.id) == configuration.wheel)
    }

    @Test func appProfileWithItsOwnSpokesWins() {
        var configuration = BuiltIns.configuration
        let slack = Profile(
            name: "Slack", bundleIdentifiers: ["com.tinyspeck.slackmacgap"], tone: "casual",
            targetLanguage: "English", actionIDs: [BuiltIns.reply.id, BuiltIns.polish.id]
        )
        configuration.profiles.append(slack)
        let resolution = WheelResolver.resolve(configuration, for: context("com.tinyspeck.slackmacgap"))
        #expect(resolution.profile.id == slack.id)
        #expect(resolution.actions.map(\.id) == [BuiltIns.reply.id, BuiltIns.polish.id])
    }

    @Test func appProfileWithoutSpokesKeepsTheDefaultWheel() {
        var configuration = BuiltIns.configuration
        configuration.profiles.append(
            Profile(name: "Mail", bundleIdentifiers: ["com.apple.mail"], tone: "formal", targetLanguage: "English")
        )
        let resolution = WheelResolver.resolve(configuration, for: context("com.apple.mail"))
        #expect(resolution.profile.name == "Mail")
        #expect(resolution.actions.map(\.id) == configuration.wheel)
    }

    @Test func missingActionsAreSkipped() {
        var configuration = BuiltIns.configuration
        configuration.wheel.insert(UUID(), at: 0)
        #expect(WheelResolver.resolve(configuration, for: context(nil)).actions.count == BuiltIns.all.count)
    }
}
