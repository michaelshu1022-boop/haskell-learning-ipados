import SwiftUI

// MARK: - Liquid Glass / Frosted Fallback

/// Chrome-only glass treatment. Reading surfaces stay paper; navigation, docks,
/// toasts, and tool disks recede into fluid glass.
public extension View {
    @ViewBuilder
    func atelierGlass(
        cornerRadius: CGFloat = 22,
        interactive: Bool = true
    ) -> some View {
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: .rect(cornerRadius: cornerRadius))
            } else {
                self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
            }
        } else {
            self
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8)
                )
        }
    }

    @ViewBuilder
    func atelierGlassCapsule(interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: Capsule(style: .continuous))
            } else {
                self.glassEffect(.regular, in: Capsule(style: .continuous))
            }
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule(style: .continuous))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8)
                )
        }
    }
}

// MARK: - Atmosphere Canvas

public struct AtelierAtmosphereBackground: View {
    @Environment(\.editorialPalette) private var palette

    public init() {}

    public var body: some View {
        ZStack {
            palette.canvas

            LinearGradient(
                colors: [
                    palette.skyWash.opacity(palette.isDark ? 0.55 : 0.62),
                    palette.canvas.opacity(0.2),
                    palette.skyGlow.opacity(palette.isDark ? 0.28 : 0.18)
                ],
                startPoint: .top,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    palette.accent.opacity(palette.isDark ? 0.28 : 0.16),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 640
            )

            instrumentRings
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var instrumentRings: some View {
        ZStack {
            Circle()
                .stroke(palette.accent.opacity(palette.isDark ? 0.16 : 0.12), lineWidth: 1)
                .frame(width: 520, height: 520)
            Circle()
                .stroke(palette.ink.opacity(palette.isDark ? 0.08 : 0.06), lineWidth: 1)
                .frame(width: 760, height: 760)
            Circle()
                .stroke(palette.skyGlow.opacity(palette.isDark ? 0.22 : 0.16), lineWidth: 18)
                .frame(width: 280, height: 280)
                .blur(radius: 18)
        }
        .offset(x: 280, y: -220)
        .allowsHitTesting(false)
    }
}

// MARK: - Magazine Folio Plate

public struct AtelierFolioPlate: ViewModifier {
    @Environment(\.editorialPalette) private var palette

    public var cornerRadius: CGFloat
    public var emphasized: Bool

    public init(cornerRadius: CGFloat = 20, emphasized: Bool = false) {
        self.cornerRadius = cornerRadius
        self.emphasized = emphasized
    }

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.folio)
                    .shadow(
                        color: Color.black.opacity(palette.isDark ? 0.34 : 0.08),
                        radius:                         emphasized ? 28 : 18,
                        y: emphasized ? 14 : 8
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        emphasized
                            ? palette.accent.opacity(palette.isHighContrast ? 0.7 : 0.28)
                            : palette.hairline,
                        lineWidth: palette.isHighContrast ? 1.5 : 1
                    )
            )
    }
}

public extension View {
    func atelierFolioPlate(cornerRadius: CGFloat = 20, emphasized: Bool = false) -> some View {
        modifier(AtelierFolioPlate(cornerRadius: cornerRadius, emphasized: emphasized))
    }

    func atelierCanvas() -> some View {
        background(AtelierAtmosphereBackground())
    }
}
