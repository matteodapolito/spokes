import SpokesCore
import SpokesDesignSystem
import SpokesIntelligence
import SpokesPermissions
import SwiftUI

/// The first-run flow (docs/product/README.md, "Onboarding"): welcome, gesture, permission,
/// tone, AI, practice.
public struct OnboardingView: View {
    @Environment(ConfigurationStore.self) private var store
    @Environment(PermissionsCenter.self) private var permissions
    @Environment(AISetupStore.self) private var ai

    private let isMultitouchAvailable: Bool
    private let onFinish: () -> Void
    @State private var step = Step.welcome

    enum Step: Int, CaseIterable {
        case welcome, gesture, permission, tone, ai, practice
    }

    public init(isMultitouchAvailable: Bool, onFinish: @escaping () -> Void) {
        self.isMultitouchAvailable = isMultitouchAvailable
        self.onFinish = onFinish
    }

    public var body: some View {
        VStack(spacing: 0) {
            ZStack {
                content
                    .id(step)
                    .transition(
                        .asymmetric(
                            insertion: .move(edge: .trailing).combined(with: .opacity),
                            removal: .move(edge: .leading).combined(with: .opacity)
                        ))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, Spacing.xxLarge)
            .padding(.top, Spacing.xxLarge)

            footer
                .padding(Spacing.large)
        }
        .frame(width: 640, height: 600)
        .animation(Motion.step, value: step)
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome: WelcomeStep()
        case .gesture: GestureStep(isMultitouchAvailable: isMultitouchAvailable)
        case .permission: PermissionStep()
        case .tone: ToneStep()
        case .ai: AIStep()
        case .practice: PracticeStep()
        }
    }

    private var footer: some View {
        HStack {
            if step != .welcome {
                Button("Back") { move(by: -1) }
                    .buttonStyle(.glass)
                    .controlSize(.large)
            }
            Spacer()
            StepDots(count: Step.allCases.count, current: step.rawValue)
            Spacer()
            Button(primaryTitle) {
                if step == .practice {
                    store.update { $0.hasCompletedOnboarding = true }
                    onFinish()
                } else {
                    move(by: 1)
                }
            }
            .buttonStyle(.glassProminent)
            .tint(Brand.ember)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(!canContinue)
        }
    }

    private var primaryTitle: LocalizedStringKey {
        switch step {
        case .welcome: "Get started"
        case .ai where !ai.isReady: "Later"
        case .practice: "Done"
        default: "Continue"
        }
    }

    private var canContinue: Bool {
        switch step {
        case .gesture: !store.configuration.triggers.enabled.isEmpty
        case .permission: permissions.isAccessibilityGranted
        default: true
        }
    }

    private func move(by offset: Int) {
        if let next = Step(rawValue: step.rawValue + offset) { step = next }
    }
}

private struct StepDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? Brand.ember : Color.secondary.opacity(0.3))
                    .frame(width: index == current ? 18 : 6, height: 6)
            }
        }
        .animation(Motion.step, value: current)
        .accessibilityElement()
        .accessibilityLabel("Step \(current + 1) of \(count)")
    }
}
