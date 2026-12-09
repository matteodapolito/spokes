import SpokesActions
import SpokesCore
import Testing

@Suite struct PromptTemplateTests {
    @Test func fillsPlaceholders() {
        let output = PromptTemplate.render(
            "Translate into {{language}}. Tone: {{ tone }}.",
            values: [
                "language": "Italian", "tone": "friendly",
            ])
        #expect(output == "Translate into Italian. Tone: friendly.")
    }

    @Test func missingValueDropsItsSentence() {
        #expect(PromptTemplate.render("Rewrite this. Tone: {{tone}}.", values: [:]) == "Rewrite this.")
    }

    @Test func unclosedPlaceholderIsKeptVerbatim() {
        #expect(PromptTemplate.render("Hello {{name", values: ["name": "x"]) == "Hello {{name")
    }

    @Test func listsPlaceholders() {
        #expect(PromptTemplate.placeholders(in: "{{tone}} and {{ language }}") == ["tone", "language"])
    }
}

@Suite struct SetupInstructionTests {
    private let profile = Profile(name: "Slack", tone: "casual", targetLanguage: "Italian")

    @Test func appendsOneLinePerAnswer() {
        let ai = AITextAction(
            template: "Write an email.", setup: [.tone, .length],
            parameters: ["tone": "direct and concise", "length": "short, a few sentences"]
        )
        #expect(
            PromptTemplate.instruction(for: ai, profile: profile)
                == "Write an email.\nTone: direct and concise.\nLength: short, a few sentences.")
    }

    @Test func matchTheAppUsesTheProfileTone() {
        let ai = AITextAction(
            template: "Write an email.", setup: [.tone], parameters: ["tone": SetupOption.followProfile])
        #expect(PromptTemplate.instruction(for: ai, profile: profile) == "Write an email.\nTone: casual.")
    }

    @Test func answersFillPlaceholdersInsteadOfAddingLines() {
        let ai = AITextAction(template: "Rewrite. Tone: {{tone}}.", setup: [.tone], parameters: ["tone": "warm"])
        #expect(PromptTemplate.instruction(for: ai, profile: profile) == "Rewrite. Tone: warm.")
    }

    @Test func unansweredAndVoiceOnlyQuestionsAddNothing() {
        let ai = AITextAction(
            template: "Clean this up.", input: .voice, setup: [.format], parameters: ["speechLanguage": "it-IT"]
        )
        #expect(PromptTemplate.instruction(for: ai, profile: profile) == "Clean this up.")
    }

    @Test func noSignoffSaysSo() {
        let ai = AITextAction(template: "Email.", setup: [.signoff], parameters: ["signoff": SetupOption.noSignoff])
        #expect(PromptTemplate.instruction(for: ai, profile: profile) == "Email.\nDo not add a sign-off.")
    }
}

@Suite struct HumanTextTests {
    @Test func emDashesBecomeCommas() {
        #expect(HumanText.clean("It works — mostly.") == "It works, mostly.")
        #expect(HumanText.clean("It works—mostly.") == "It works, mostly.")
        #expect(HumanText.clean("Fine – thanks") == "Fine, thanks")
    }

    @Test func rangesAndHyphensStay() {
        #expect(HumanText.clean("Open 10–12, a well-known place.") == "Open 10–12, a well-known place.")
    }

    @Test func dashBulletsBecomeHyphens() {
        #expect(HumanText.clean("Notes:\n— one\n  – two") == "Notes:\n- one\n  - two")
    }

    @Test func noStrayPunctuation() {
        #expect(HumanText.clean("Done —.") == "Done.")
        #expect(HumanText.clean("Done —\nNext") == "Done,\nNext")
    }
}
