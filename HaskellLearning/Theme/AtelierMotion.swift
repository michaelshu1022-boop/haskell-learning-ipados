import AudioToolbox
import SwiftUI
import UIKit

// MARK: - Atelier Motion Tokens

/// Shared spring language for the λ Atelier redesign:
/// toy-like press compression, silky navigation, and damped physical detents.
public enum AtelierMotion {
    public static let press = Animation.spring(response: 0.28, dampingFraction: 0.58)
    public static let snap = Animation.spring(response: 0.38, dampingFraction: 0.72)
    public static let toy = Animation.spring(response: 0.52, dampingFraction: 0.56)
    public static let silk = Animation.spring(response: 0.42, dampingFraction: 0.86)
    public static let page = Animation.spring(response: 0.46, dampingFraction: 0.84)

    public static func resolved(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }
}

// MARK: - Sensory Feedback (Haptics + Quiet System Clicks)

@MainActor
public enum AtelierFeedback {
    public static func tick() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        AudioServicesPlaySystemSound(1104)
    }

    public static func detent() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        AudioServicesPlaySystemSound(1519)
    }

    public static func confirm() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        AudioServicesPlaySystemSound(1057)
    }

    public static func select() {
        UISelectionFeedbackGenerator().selectionChanged()
    }
}

// MARK: - Press Compression Button Style

public struct AtelierPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public var scale: CGFloat

    public init(scale: CGFloat = 0.96) {
        self.scale = scale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect((configuration.isPressed && !reduceMotion) ? scale : 1)
            .animation(AtelierMotion.resolved(AtelierMotion.press, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
