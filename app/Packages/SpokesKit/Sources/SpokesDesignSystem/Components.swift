import SwiftUI

/// A title and a secondary line, the header of every screen in flows and settings.
public struct ScreenHeader: View {
    private let title: LocalizedStringKey
    private let subtitle: LocalizedStringKey?

    public init(_ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(spacing: Spacing.xSmall) {
            Text(title)
                .font(.largeTitle.weight(.semibold))
                .multilineTextAlignment(.center)
            if let subtitle {
                Text(subtitle)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: 460)
    }
}

/// A selectable option card, e.g. the trigger choice in onboarding.
public struct OptionCard<Accessory: View>: View {
    @Environment(\.isEnabled) private var isEnabled
    private let symbol: String
    private let title: LocalizedStringKey
    private let detail: LocalizedStringKey
    private let isSelected: Bool
    private let action: () -> Void
    private let accessory: Accessory

    public init(
        symbol: String,
        title: LocalizedStringKey,
        detail: LocalizedStringKey,
        isSelected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.isSelected = isSelected
        self.action = action
        self.accessory = accessory()
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.medium) {
                Image(systemName: symbol)
                    .font(.title2)
                    .frame(width: 36)
                    .foregroundStyle(isSelected ? Brand.ember : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: Spacing.small)
                accessory
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Brand.ember : Color.secondary.opacity(0.5))
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(Spacing.medium)
            .contentShape(.rect(cornerRadius: Radius.medium))
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.55)
        .glassEffect(
            isSelected ? .regular.tint(Brand.ember.opacity(0.12)).interactive() : .regular.interactive(),
            in: .rect(cornerRadius: Radius.medium)
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A keyboard key, e.g. for shortcuts and number keys.
public struct KeyCap: View {
    private let label: String

    public init(_ label: String) {
        self.label = label
    }

    public var body: some View {
        Text(label)
            .font(.system(.callout, design: .rounded).weight(.medium))
            .padding(.horizontal, Spacing.xSmall)
            .padding(.vertical, 3)
            .glassEffect(.regular, in: .rect(cornerRadius: 6))
    }
}

/// Status of something the user must grant or set up.
public struct StatusBadge: View {
    private let isDone: Bool
    private let doneLabel: LocalizedStringKey
    private let pendingLabel: LocalizedStringKey

    public init(isDone: Bool, doneLabel: LocalizedStringKey, pendingLabel: LocalizedStringKey) {
        self.isDone = isDone
        self.doneLabel = doneLabel
        self.pendingLabel = pendingLabel
    }

    public var body: some View {
        Label(isDone ? doneLabel : pendingLabel, systemImage: isDone ? "checkmark.circle.fill" : "circle.dashed")
            .font(.callout.weight(.medium))
            .foregroundStyle(isDone ? .green : .secondary)
            .contentTransition(.symbolEffect(.replace))
    }
}
