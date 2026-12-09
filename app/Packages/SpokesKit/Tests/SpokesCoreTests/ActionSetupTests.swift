import Foundation
import Testing

@testable import SpokesCore

@Suite struct ActionSetupTests {
    @Test func voiceActionsAlsoAskTheSpokenLanguage() {
        #expect(BuiltIns.dictate.setupQuestions == [.format, .tone, .speechLanguage])
        #expect(BuiltIns.email.setupQuestions == [.tone, .length, .signoff, .speechLanguage])
        #expect(BuiltIns.polish.setupQuestions.isEmpty)
    }

    @Test func answeringEveryQuestionClearsThePendingSetup() {
        var action = BuiltIns.dictate
        #expect(action.pendingSetup.count == 3)
        action.applySetup(["format": "a bulleted list", "tone": SetupOption.followProfile])
        #expect(action.pendingSetup == [.speechLanguage])
        action.applySetup(["speechLanguage": "it-IT"])
        #expect(action.pendingSetup.isEmpty)
    }

    @Test func inputDecidesWhetherTheActionListens() {
        #expect(BuiltIns.dictate.listens(hasSelection: true))
        #expect(BuiltIns.email.listens(hasSelection: false))
        #expect(!BuiltIns.email.listens(hasSelection: true))
        #expect(!BuiltIns.polish.listens(hasSelection: false))
        #expect(!BuiltIns.email.requiresSelection)
        #expect(BuiltIns.polish.requiresSelection)
    }

    @Test func signoffOptionsUseTheFirstName() {
        let options = SetupQuestion.signoffOptions(fullName: "Ada Lovelace")
        #expect(options.count == 4)
        #expect(options[0].value.hasSuffix("my name: Ada"))
        #expect(options[2].value.hasSuffix("my full name: Ada Lovelace"))
        #expect(options[3].value == SetupOption.noSignoff)
    }

    @Test func aChosenSignoffFollowsTheEmailsLanguage() {
        let line = SetupQuestion.signoff.instructionLine(
            answer: SetupQuestion.signoff.options[0].value, fallback: nil)
        #expect(line?.hasSuffix("written in the same language as the email.") == true)
        let typed = SetupQuestion.signoff.instructionLine(answer: "Ciao, M.", fallback: nil)
        #expect(typed == "End with this sign-off, on its own lines: Ciao, M.")
    }

    @Test func speechLanguagesAreOnePerLanguage() {
        let options = SetupQuestion.speechLanguageOptions(preferred: ["it-IT", "it-CH", "en-GB"])
        #expect(options.map(\.value) == ["it-IT", "en-GB"])
    }

    @Test func actionsSavedBeforeSetupStillLoad() throws {
        let json = #"{"template": "x", "tier": "standard", "output": "replace", "parameters": {}}"#
        let ai = try JSONDecoder().decode(AITextAction.self, from: Data(json.utf8))
        #expect(ai.input == .selection)
        #expect(ai.setup.isEmpty)
    }

    @Test func newBuiltInsJoinTheLibraryNotTheWheel() {
        var old = BuiltIns.configuration
        old.actions.removeAll { $0.id == BuiltIns.email.id || $0.id == BuiltIns.dictate.id }
        old.wheel = Array(old.wheel.prefix(5))
        let migrated = ConfigurationStore.migrate(old)
        #expect(migrated.action(id: BuiltIns.email.id) != nil)
        #expect(migrated.action(id: BuiltIns.dictate.id) != nil)
        #expect(!migrated.wheel.contains(BuiltIns.dictate.id))
    }
}

@Suite struct BuiltInUpdateTests {
    @Test func untouchedBuiltInsGetTheNewInstruction() throws {
        var old = BuiltIns.configuration
        old.version = 2
        let oldEmail = try #require(BuiltIns.previousTemplates[BuiltIns.email.id]?.first)
        let index = try #require(old.actions.firstIndex { $0.id == BuiltIns.email.id })
        guard case .aiText(var ai) = old.actions[index].kind else { return }
        ai.template = oldEmail
        ai.parameters["signoff"] = "Thanks,\nMatteo"
        old.actions[index].kind = .aiText(ai)

        let migrated = ConfigurationStore.migrate(old)
        guard case .aiText(let new) = migrated.action(id: BuiltIns.email.id)?.kind else { return }
        #expect(!new.template.contains("Subject"))
        #expect(new.parameters["signoff"] == "a short thank-you, then my name: Matteo")
    }

    @Test func rewrittenBuiltInsAreLeftAlone() throws {
        var old = BuiltIns.configuration
        let index = try #require(old.actions.firstIndex { $0.id == BuiltIns.polish.id })
        old.actions[index].kind = .aiText(AITextAction(template: "My own words."))
        guard case .aiText(let kept) = ConfigurationStore.migrate(old).action(id: BuiltIns.polish.id)?.kind else {
            return
        }
        #expect(kept.template == "My own words.")
    }
}
