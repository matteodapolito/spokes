import Foundation

/// The language Spokes' own interface is in, chosen in the welcome screen and in Settings.
/// Saved as the app's `AppleLanguages`, which macOS reads at launch, so a change applies
/// after a relaunch.
public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system
    case english = "en"
    case italian = "it"

    public var id: String { rawValue }

    private static let key = "SpokesAppLanguage"

    /// What the user picked (system when they never did).
    public static var selected: AppLanguage {
        UserDefaults.standard.string(forKey: key).flatMap(AppLanguage.init(rawValue:)) ?? .system
    }

    /// The language the interface is showing right now.
    public static var displayed: AppLanguage {
        let code = Bundle.main.preferredLocalizations.first.map {
            Locale(identifier: $0).language.languageCode?.identifier
        }
        return AppLanguage.allCases.first { $0.rawValue == code ?? nil } ?? .english
    }

    /// Save the choice; it takes effect at the next launch.
    public static func select(_ language: AppLanguage) {
        let defaults = UserDefaults.standard
        defaults.set(language.rawValue, forKey: key)
        if language == .system {
            defaults.removeObject(forKey: "AppleLanguages")
        } else {
            defaults.set([language.rawValue], forKey: "AppleLanguages")
        }
    }

    /// The language as it calls itself, so anyone can find theirs.
    public var title: String {
        switch self {
        case .system: String(localized: "Same as the Mac")
        case .english: "English"
        case .italian: "Italiano"
        }
    }

    /// The resolved language: the Mac's for `.system`.
    public var resolved: AppLanguage {
        guard self == .system else { return self }
        let code = Locale.preferredLanguages.first.flatMap { Locale(identifier: $0).language.languageCode?.identifier }
        return AppLanguage(rawValue: code ?? "") ?? .english
    }

    /// The language's English name, as the AI instructions say it ("Italian").
    public var englishName: String {
        Locale(identifier: "en").localizedString(forLanguageCode: resolved.rawValue) ?? "English"
    }
}
