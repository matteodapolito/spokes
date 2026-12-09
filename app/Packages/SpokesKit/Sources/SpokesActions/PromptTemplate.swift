import Foundation
import SpokesCore

/// Fills `{{name}}` placeholders. Unknown placeholders render as empty, and the result is
/// tidied so a missing value never leaves "Tone: ." behind. Pure, unit-tested.
public enum PromptTemplate {
    public static func render(_ template: String, values: [String: String]) -> String {
        var output = ""
        var rest = Substring(template)
        while let open = rest.range(of: "{{") {
            output += rest[..<open.lowerBound]
            guard let close = rest[open.upperBound...].range(of: "}}") else {
                output += rest[open.lowerBound...]
                rest = ""
                break
            }
            let key = rest[open.upperBound..<close.lowerBound].trimmingCharacters(in: .whitespaces)
            output += values[key]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            rest = rest[close.upperBound...]
        }
        output += rest
        return tidy(output)
    }

    /// Drop sentences left without a value ("Tone: ."), collapse spaces.
    private static func tidy(_ text: String) -> String {
        text
            .replacingOccurrences(of: #"\s*\b[A-Z][a-z]+:\s*\."#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #" {2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The full instruction for an AI action: its template filled from the profile and the
    /// action's own values, then one line per setup answer the template does not already use.
    public static func instruction(for ai: AITextAction, profile: Profile) -> String {
        let fallback = profile.templateValues
        var values = fallback
        for (key, value) in ai.parameters {
            switch value {
            case SetupOption.followProfile, "": continue
            case SetupOption.sameAsInput: values[key] = "the same language as the text"
            case SetupOption.noSignoff: values[key] = "none"
            default: values[key] = value
            }
        }
        let used = Set(placeholders(in: ai.template))
        let lines = ai.setup.compactMap { question -> String? in
            guard !used.contains(question.rawValue), let answer = ai.parameters[question.rawValue] else { return nil }
            return question.instructionLine(answer: answer, fallback: fallback[question.rawValue])
        }
        return ([render(ai.template, values: values)] + lines).joined(separator: "\n")
    }

    /// The placeholders a template uses, for the action editor.
    public static func placeholders(in template: String) -> [String] {
        let pattern = /\{\{\s*([a-zA-Z_]+)\s*\}\}/
        return template.matches(of: pattern).map { String($0.output.1) }
    }
}
