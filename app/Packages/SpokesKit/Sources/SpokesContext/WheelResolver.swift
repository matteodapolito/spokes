import SpokesCore

/// Picks the profile and the spokes for a context. Pure, unit-tested.
public enum WheelResolver {
    public struct Resolution: Equatable, Sendable {
        public let profile: Profile
        public let actions: [Action]
    }

    public static func resolve(_ configuration: SpokesConfiguration, for context: AppContext) -> Resolution {
        let profile = profile(in: configuration, for: context.bundleIdentifier)
        let ids = profile.actionIDs.isEmpty ? configuration.wheel : profile.actionIDs
        let actions = ids.compactMap(configuration.action(id:)).prefix(SpokesConfiguration.maxSpokes)
        return Resolution(profile: profile, actions: Array(actions))
    }

    public static func profile(in configuration: SpokesConfiguration, for bundleIdentifier: String?) -> Profile {
        if let bundleIdentifier,
            let match = configuration.profiles.first(where: { $0.bundleIdentifiers.contains(bundleIdentifier) })
        {
            return match
        }
        return configuration.defaultProfile
    }
}
