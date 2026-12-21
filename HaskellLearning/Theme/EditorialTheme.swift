import SwiftUI

// MARK: - Reader Theme

public enum ReaderTheme: String, CaseIterable, Codable, Sendable, Identifiable {
    case paper
    case ink
    case circadian

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .paper: return "暖纸 Paper"
        case .ink: return "深墨 Ink"
        case .circadian: return "昼夜 Circadian"
        }
    }

    public var shortName: String {
        switch self {
        case .paper: return "暖纸"
        case .ink: return "深墨"
        case .circadian: return "昼夜"
        }
    }

    public var iconName: String {
        switch self {
        case .paper: return "sun.max"
        case .ink: return "moon.stars"
        case .circadian: return "circle.lefthalf.filled"
        }
    }

    public func resolved(at date: Date = Date()) -> ReaderTheme {
        guard self == .circadian else { return self }
        return CircadianSky.isNight(at: date) ? .ink : .paper
    }

    public func preferredColorScheme(at date: Date = Date()) -> ColorScheme {
        resolved(at: date) == .ink ? .dark : .light
    }

    public var preferredColorScheme: ColorScheme {
        preferredColorScheme()
    }

    public var isDark: Bool {
        resolved() == .ink
    }

    public mutating func toggle() {
        cycle()
    }

    public mutating func cycle() {
        switch self {
        case .paper: self = .ink
        case .ink: self = .circadian
        case .circadian: self = .paper
        }
    }
}

// MARK: - Circadian Sky (Moonlitt-style day/night palette evolution)

public enum CircadianSky {
    public struct Keyframe: Sendable {
        public let hour: Double
        public let canvas: String
        public let folio: String
        public let linen: String
        public let ink: String
        public let accent: String
        public let skyWash: String
        public let skyGlow: String
        public let isDark: Bool
    }

    public static let keyframes: [Keyframe] = [
        Keyframe(hour: 0.0, canvas: "#10141C", folio: "#171C27", linen: "#222938", ink: "#ECEAE4", accent: "#7ED0C2", skyWash: "#1B2740", skyGlow: "#31486E", isDark: true),
        Keyframe(hour: 5.5, canvas: "#F4E6D8", folio: "#FBF4EC", linen: "#EBD8C6", ink: "#2A221C", accent: "#C56A3A", skyWash: "#F3C7A4", skyGlow: "#E89A72", isDark: false),
        Keyframe(hour: 8.0, canvas: "#F4F0E6", folio: "#FCFBF7", linen: "#E8E1D2", ink: "#1A1B1E", accent: "#1E5A50", skyWash: "#D7E7F2", skyGlow: "#F2D7A4", isDark: false),
        Keyframe(hour: 12.5, canvas: "#F6F3EC", folio: "#FCFBF8", linen: "#EDE8DD", ink: "#1A1B1E", accent: "#1E5A50", skyWash: "#D4E6F4", skyGlow: "#F6E7C2", isDark: false),
        Keyframe(hour: 17.2, canvas: "#F3E4D4", folio: "#FBF1E6", linen: "#E8D3BE", ink: "#241C18", accent: "#B85A32", skyWash: "#F0B48A", skyGlow: "#C9788A", isDark: false),
        Keyframe(hour: 19.6, canvas: "#1A1730", folio: "#221E3A", linen: "#2C2748", ink: "#F0EAF4", accent: "#C9A0E0", skyWash: "#3A2A58", skyGlow: "#C46B7A", isDark: true),
        Keyframe(hour: 22.0, canvas: "#12151E", folio: "#191D28", linen: "#242A38", ink: "#ECEAE4", accent: "#7ED0C2", skyWash: "#1C2740", skyGlow: "#3A4E78", isDark: true)
    ]

    public static func hourValue(at date: Date, calendar: Calendar = .current) -> Double {
        let hour = Double(calendar.component(.hour, from: date))
        let minute = Double(calendar.component(.minute, from: date))
        return hour + minute / 60.0
    }

    public static func isNight(at date: Date) -> Bool {
        let hour = hourValue(at: date)
        return hour < 6.2 || hour >= 19.15
    }

    public static func interpolated(at date: Date) -> Keyframe {
        let hour = hourValue(at: date)
        let frames = keyframes
        var previous = frames[frames.count - 1]
        var next = frames[0]
        var spanStart = previous.hour
        var spanEnd = next.hour + 24

        for index in 0..<frames.count {
            let current = frames[index]
            let upcoming = frames[(index + 1) % frames.count]
            let start = current.hour
            let end = upcoming.hour > current.hour ? upcoming.hour : upcoming.hour + 24
            let probe = hour >= start ? hour : hour + 24
            if probe >= start && probe < end {
                previous = current
                next = upcoming
                spanStart = start
                spanEnd = end
                break
            }
        }

        let probe = hour >= spanStart ? hour : hour + 24
        let t = spanEnd == spanStart ? 0 : (probe - spanStart) / (spanEnd - spanStart)
        return Keyframe(
            hour: hour,
            canvas: mixHex(previous.canvas, next.canvas, t: t),
            folio: mixHex(previous.folio, next.folio, t: t),
            linen: mixHex(previous.linen, next.linen, t: t),
            ink: mixHex(previous.ink, next.ink, t: t),
            accent: mixHex(previous.accent, next.accent, t: t),
            skyWash: mixHex(previous.skyWash, next.skyWash, t: t),
            skyGlow: mixHex(previous.skyGlow, next.skyGlow, t: t),
            isDark: t < 0.5 ? previous.isDark : next.isDark
        )
    }

    public static func mixHex(_ lhs: String, _ rhs: String, t: Double) -> String {
        let a = rgb(lhs)
        let b = rgb(rhs)
        let clamped = min(1, max(0, t))
        let r = Int((a.0 + (b.0 - a.0) * clamped).rounded())
        let g = Int((a.1 + (b.1 - a.1) * clamped).rounded())
        let bl = Int((a.2 + (b.2 - a.2) * clamped).rounded())
        return String(format: "#%02X%02X%02X", r, g, bl)
    }

    private static func rgb(_ hex: String) -> (Double, Double, Double) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        return (
            Double((value >> 16) & 0xFF),
            Double((value >> 8) & 0xFF),
            Double(value & 0xFF)
        )
    }
}

// MARK: - Editorial Syntax Palette (Obsidian Code Well)

public struct EditorialSyntaxColors: Sendable, Equatable {
    public let plain: Color
    public let keyword: Color
    public let typeName: Color
    public let operatorToken: Color
    public let stringLiteral: Color
    public let numberLiteral: Color
    public let comment: Color
    public let pragma: Color

    public static func resolved(highContrast: Bool = false) -> EditorialSyntaxColors {
        EditorialSyntaxColors(
            plain: highContrast ? Color(hex: "#F4F6FA") : Color(hex: "#E8ECF2"),
            keyword: highContrast ? Color(hex: "#8CE0D1") : Color(hex: "#74BFB2"),
            typeName: highContrast ? Color(hex: "#F6CA92") : Color(hex: "#E8B87D"),
            operatorToken: highContrast ? Color(hex: "#BDCBF0") : Color(hex: "#A6B5D9"),
            stringLiteral: highContrast ? Color(hex: "#B1E0A8") : Color(hex: "#98C98F"),
            numberLiteral: highContrast ? Color(hex: "#F2AD8E") : Color(hex: "#E09675"),
            comment: highContrast ? Color(hex: "#A8B2C2") : Color(hex: "#8891A0"),
            pragma: highContrast ? Color(hex: "#D5B8F5") : Color(hex: "#C0A3E0")
        )
    }
}

// MARK: - Editorial Palette

public struct EditorialPalette: Sendable, Equatable {
    public let theme: ReaderTheme
    public let isHighContrast: Bool

    // Surfaces
    public let canvas: Color
    public let folio: Color
    public let linen: Color

    // Typography inks
    public let ink: Color
    public let secondaryInk: Color
    public let mutedInk: Color

    // Singular primary editorial accent
    public let accent: Color
    public let accentDeep: Color
    public let accentTint: Color

    // Code well & syntax plate
    public let codeWell: Color
    public let codeInk: Color
    public let codeMuted: Color
    public let codeAccent: Color

    // Semantic pedagogical signals
    public let warn: Color
    public let warnTint: Color
    public let fault: Color
    public let faultTint: Color
    public let verified: Color
    public let verifiedTint: Color

    // Hairlines & structural rules
    public let hairline: Color
    public let structuralRule: Color

    // Atmosphere wash used by the living canvas background
    public let skyWash: Color
    public let skyGlow: Color

    public var isDark: Bool {
        theme.resolved() == .ink || (theme == .circadian && CircadianSky.isNight(at: Date()))
    }

    public var syntaxColors: EditorialSyntaxColors {
        EditorialSyntaxColors.resolved(highContrast: isHighContrast)
    }

    public static let paper = EditorialPalette.forTheme(.paper, highContrast: false)
    public static let ink = EditorialPalette.forTheme(.ink, highContrast: false)

    public static func forTheme(
        _ theme: ReaderTheme,
        highContrast: Bool = false,
        date: Date = Date()
    ) -> EditorialPalette {
        switch theme {
        case .paper:
            return paperPalette(highContrast: highContrast)
        case .ink:
            return inkPalette(highContrast: highContrast)
        case .circadian:
            return circadianPalette(highContrast: highContrast, date: date)
        }
    }

    private static func paperPalette(highContrast: Bool) -> EditorialPalette {
        EditorialPalette(
            theme: .paper,
            isHighContrast: highContrast,
            canvas: Color(hex: "#F4F0E6"),
            folio: Color(hex: "#FCFBF7"),
            linen: Color(hex: "#E8E1D2"),
            ink: Color(hex: "#1A1B1E"),
            secondaryInk: highContrast ? Color(hex: "#31353E") : Color(hex: "#4E535E"),
            mutedInk: highContrast ? Color(hex: "#4E535E") : Color(hex: "#767B86"),
            accent: highContrast ? Color(hex: "#15433B") : Color(hex: "#1E5A50"),
            accentDeep: Color(hex: "#15433B"),
            accentTint: Color(hex: "#1E5A50").opacity(highContrast ? 0.16 : 0.10),
            codeWell: Color(hex: "#181B20"),
            codeInk: Color(hex: "#E8ECF2"),
            codeMuted: highContrast ? Color(hex: "#B5BCC8") : Color(hex: "#939BA8"),
            codeAccent: Color(hex: "#74BFB2"),
            warn: highContrast ? Color(hex: "#8A3E18") : Color(hex: "#A85328"),
            warnTint: Color(hex: "#A85328").opacity(highContrast ? 0.14 : 0.08),
            fault: highContrast ? Color(hex: "#8A2222") : Color(hex: "#A63434"),
            faultTint: Color(hex: "#A63434").opacity(highContrast ? 0.14 : 0.08),
            verified: highContrast ? Color(hex: "#1B5237") : Color(hex: "#266A4A"),
            verifiedTint: Color(hex: "#266A4A").opacity(highContrast ? 0.14 : 0.09),
            hairline: Color(hex: "#1A1B1E").opacity(highContrast ? 0.28 : 0.10),
            structuralRule: Color(hex: "#1A1B1E").opacity(highContrast ? 0.48 : 0.22),
            skyWash: Color(hex: "#D7E7F2"),
            skyGlow: Color(hex: "#F2D7A4")
        )
    }

    private static func inkPalette(highContrast: Bool) -> EditorialPalette {
        EditorialPalette(
            theme: .ink,
            isHighContrast: highContrast,
            canvas: Color(hex: "#10141C"),
            folio: Color(hex: "#181C26"),
            linen: Color(hex: "#232938"),
            ink: Color(hex: "#ECEAE4"),
            secondaryInk: highContrast ? Color(hex: "#C7CCD6") : Color(hex: "#A9AEB8"),
            mutedInk: highContrast ? Color(hex: "#A2A8B4") : Color(hex: "#7C828E"),
            accent: highContrast ? Color(hex: "#74BFB2") : Color(hex: "#5CA99C"),
            accentDeep: Color(hex: "#74BFB2"),
            accentTint: Color(hex: "#5CA99C").opacity(highContrast ? 0.22 : 0.14),
            codeWell: Color(hex: "#0C0F14"),
            codeInk: Color(hex: "#E8ECF2"),
            codeMuted: highContrast ? Color(hex: "#B5BCC8") : Color(hex: "#8D95A3"),
            codeAccent: Color(hex: "#74BFB2"),
            warn: highContrast ? Color(hex: "#F0A277") : Color(hex: "#DF8A5D"),
            warnTint: Color(hex: "#DF8A5D").opacity(highContrast ? 0.18 : 0.12),
            fault: highContrast ? Color(hex: "#F19595") : Color(hex: "#E27C7C"),
            faultTint: Color(hex: "#E27C7C").opacity(highContrast ? 0.18 : 0.12),
            verified: highContrast ? Color(hex: "#81D1A7") : Color(hex: "#65B98E"),
            verifiedTint: Color(hex: "#65B98E").opacity(highContrast ? 0.18 : 0.12),
            hairline: Color(hex: "#ECEAE4").opacity(highContrast ? 0.30 : 0.11),
            structuralRule: Color(hex: "#ECEAE4").opacity(highContrast ? 0.50 : 0.24),
            skyWash: Color(hex: "#1C2740"),
            skyGlow: Color(hex: "#3A4E78")
        )
    }

    private static func circadianPalette(highContrast: Bool, date: Date) -> EditorialPalette {
        let frame = CircadianSky.interpolated(at: date)
        let base = frame.isDark ? inkPalette(highContrast: highContrast) : paperPalette(highContrast: highContrast)
        return EditorialPalette(
            theme: .circadian,
            isHighContrast: highContrast,
            canvas: Color(hex: frame.canvas),
            folio: Color(hex: frame.folio),
            linen: Color(hex: frame.linen),
            ink: Color(hex: frame.ink),
            secondaryInk: base.secondaryInk,
            mutedInk: base.mutedInk,
            accent: highContrast ? base.accent : Color(hex: frame.accent),
            accentDeep: Color(hex: frame.accent),
            accentTint: Color(hex: frame.accent).opacity(frame.isDark ? 0.18 : 0.11),
            codeWell: base.codeWell,
            codeInk: base.codeInk,
            codeMuted: base.codeMuted,
            codeAccent: base.codeAccent,
            warn: base.warn,
            warnTint: base.warnTint,
            fault: base.fault,
            faultTint: base.faultTint,
            verified: base.verified,
            verifiedTint: base.verifiedTint,
            hairline: Color(hex: frame.ink).opacity(highContrast ? 0.30 : 0.12),
            structuralRule: Color(hex: frame.ink).opacity(highContrast ? 0.50 : 0.24),
            skyWash: Color(hex: frame.skyWash),
            skyGlow: Color(hex: frame.skyGlow)
        )
    }
}

// MARK: - Color Hex Helper

public extension Color {
    /// Initializes a `Color` from a hex string such as `#F6F3EC`, `1E5A50`, or `#1E5A50CC`.
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)

        let r, g, b, a: Double
        switch cleaned.count {
        case 6:
            r = Double((value >> 16) & 0xFF) / 255.0
            g = Double((value >> 8) & 0xFF) / 255.0
            b = Double(value & 0xFF) / 255.0
            a = 1.0
        case 8:
            r = Double((value >> 24) & 0xFF) / 255.0
            g = Double((value >> 16) & 0xFF) / 255.0
            b = Double((value >> 8) & 0xFF) / 255.0
            a = Double(value & 0xFF) / 255.0
        case 3:
            r = Double(((value >> 8) & 0xF) * 17) / 255.0
            g = Double(((value >> 4) & 0xF) * 17) / 255.0
            b = Double((value & 0xF) * 17) / 255.0
            a = 1.0
        default:
            r = 0.5
            g = 0.5
            b = 0.5
            a = 1.0
        }

        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - EnvironmentKey (iPadOS 17.0 Compatible)

private struct EditorialPaletteKey: EnvironmentKey {
    static let defaultValue: EditorialPalette = .paper
}

public extension EnvironmentValues {
    var editorialPalette: EditorialPalette {
        get { self[EditorialPaletteKey.self] }
        set { self[EditorialPaletteKey.self] = newValue }
    }
}

public extension View {
    func editorialPalette(_ palette: EditorialPalette) -> some View {
        environment(\.editorialPalette, palette)
    }
}

// MARK: - Dynamic Type Semantic Fonts

public enum EditorialFonts {
    /// Chapter opener display title — scales with Dynamic Type `.largeTitle`.
    public static var displayTitle: Font {
        .system(.largeTitle, design: .serif).weight(.semibold)
    }

    /// Primary page title — scales with Dynamic Type `.title`.
    public static var chapterTitle: Font {
        .system(.title, design: .serif).weight(.semibold)
    }

    /// Section heading — scales with Dynamic Type `.title2`.
    public static var sectionHeading: Font {
        .system(.title2, design: .serif).weight(.semibold)
    }

    /// Secondary heading / breakout plate title — scales with Dynamic Type `.title3`.
    public static var subheading: Font {
        .system(.title3, design: .serif).weight(.medium)
    }

    /// Editorial card or callout title — scales with Dynamic Type `.headline`.
    public static var cardTitle: Font {
        .system(.headline, design: .serif)
    }

    /// Lead paragraph / epigraph — scales with Dynamic Type `.title3`.
    public static var leadProse: Font {
        .system(.title3, design: .default)
    }

    /// Primary body prose — scales with Dynamic Type `.body`.
    public static var bodyProse: Font {
        .system(.body, design: .default)
    }

    /// Supporting annotations and captions — scales with Dynamic Type `.subheadline`.
    public static var captionProse: Font {
        .system(.subheadline, design: .default)
    }

    /// Metadata and footnotes — scales with Dynamic Type `.footnote`.
    public static var footnote: Font {
        .system(.footnote, design: .default)
    }

    /// Code plates — scales with Dynamic Type `.callout`.
    public static var codeBody: Font {
        .system(.callout, design: .monospaced)
    }

    /// Inline signatures and derivation expressions — scales with Dynamic Type `.subheadline`.
    public static var codeInline: Font {
        .system(.subheadline, design: .monospaced)
    }

    /// Small monospace labels and tags — scales with Dynamic Type `.caption`.
    public static var codeCaption: Font {
        .system(.caption, design: .monospaced)
    }

    /// Tabular monospace numerals for chapter numbers and step indices.
    public static var monoNumeral: Font {
        .system(.caption, design: .monospaced).monospacedDigit()
    }

    /// Compact monospace pill badge.
    public static var monoBadge: Font {
        .system(.caption2, design: .monospaced).weight(.medium)
    }

    /// Resolves weight respecting iPadOS Bold Text accessibility preference.
    public static func weight(
        for legibilityWeight: LegibilityWeight?,
        regular: Font.Weight = .regular,
        bold: Font.Weight = .semibold
    ) -> Font.Weight {
        legibilityWeight == .bold ? bold : regular
    }
}

// MARK: - Editorial Layout Metrics

public enum EditorialMetrics {
    /// Unified left directory column width on Regular-width iPad layouts.
    public static let directoryWidth: CGFloat = 304

    /// Minimum row height inside unified editorial directories.
    public static let directoryRowMinHeight: CGFloat = 48

    /// Comfortable reading prose measure (~72ch).
    public static let proseMaxWidth: CGFloat = 720

    /// Breakout plate maximum width for reduction steppers, code contrasts, and motion plates.
    public static let breakoutMaxWidth: CGFloat = 940

    /// Corner radius for folio plates and code wells.
    public static let plateCornerRadius: CGFloat = 16

    /// Corner radius for badges and tactile chips.
    public static let chipCornerRadius: CGFloat = 10

    /// Minimum HIG touch target size.
    public static let minTapTarget: CGFloat = 44
}

// MARK: - Editorial Tactile Button Styles

public struct EditorialPrimaryButtonStyle: ButtonStyle {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    public var compact: Bool

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? EditorialFonts.captionProse : EditorialFonts.bodyProse)
            .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .medium, bold: .bold))
            .foregroundStyle(palette.isDark ? Color(hex: "#0F1115") : Color(hex: "#FCFBF8"))
            .padding(.horizontal, compact ? 12 : 16)
            .padding(.vertical, compact ? 8 : 10)
            .frame(minHeight: compact ? 36 : EditorialMetrics.minTapTarget)
            .background(
                RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                    .fill(configuration.isPressed ? palette.accentDeep : palette.accent)
            )
            .scaleEffect((configuration.isPressed && !reduceMotion) ? 0.96 : 1)
            .contentShape(RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous))
            .hoverEffect(.highlight)
            .animation(reduceMotion ? nil : AtelierMotion.press, value: configuration.isPressed)
    }
}

public struct EditorialOutlineButtonStyle: ButtonStyle {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    public var compact: Bool
    public var tint: Color?

    public init(compact: Bool = false, tint: Color? = nil) {
        self.compact = compact
        self.tint = tint
    }

    public func makeBody(configuration: Configuration) -> some View {
        let fg = tint ?? palette.ink
        let borderColor = tint ?? palette.structuralRule

        return configuration.label
            .font(compact ? EditorialFonts.captionProse : EditorialFonts.bodyProse)
            .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .medium, bold: .bold))
            .foregroundStyle(fg)
            .padding(.horizontal, compact ? 10 : 14)
            .padding(.vertical, compact ? 7 : 9)
            .frame(minHeight: compact ? 34 : EditorialMetrics.minTapTarget)
            .background(
                RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                    .fill(configuration.isPressed ? palette.linen : palette.folio)
            )
            .overlay(
                RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: palette.isHighContrast ? 1.5 : 1)
            )
            .scaleEffect((configuration.isPressed && !reduceMotion) ? 0.97 : 1)
            .contentShape(RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous))
            .hoverEffect(.highlight)
            .animation(reduceMotion ? nil : AtelierMotion.press, value: configuration.isPressed)
    }
}

public struct EditorialGhostButtonStyle: ButtonStyle {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.legibilityWeight) private var legibilityWeight

    public var tint: Color?

    public init(tint: Color? = nil) {
        self.tint = tint
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(EditorialFonts.captionProse)
            .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .medium, bold: .bold))
            .foregroundStyle(tint ?? palette.secondaryInk)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 34)
            .background(
                RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                    .fill(configuration.isPressed ? palette.linen : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous))
            .hoverEffect(.highlight)
    }
}
