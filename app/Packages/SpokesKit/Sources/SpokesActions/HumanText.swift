import Foundation

/// A last pass over AI output for the tells the prompt asks the model to avoid, so they never
/// reach the user's message even when the model slips. Pure, unit-tested.
public enum HumanText {
    public static func clean(_ text: String) -> String {
        text
            // A dash used as a bullet becomes a hyphen bullet.
            .replacingOccurrences(of: #"(?m)^([ \t]*)[—–][ \t]+"#, with: "$1- ", options: .regularExpression)
            // Em dashes, and spaced en dashes, used as punctuation become commas. An en dash in
            // a range ("10–12") stays.
            .replacingOccurrences(of: #"[ \t]*—[ \t]*"#, with: ", ", options: .regularExpression)
            .replacingOccurrences(of: #"[ \t]+–[ \t]+"#, with: ", ", options: .regularExpression)
            // Tidy what the swap can leave behind: ", ." or ", ," or a comma ending a line.
            .replacingOccurrences(of: #", ([.,;:!?])"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"(?m), $"#, with: ",", options: .regularExpression)
    }
}
