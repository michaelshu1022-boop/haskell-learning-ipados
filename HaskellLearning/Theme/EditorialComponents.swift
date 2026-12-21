import SwiftUI
import UIKit

// MARK: - Static Editorial Monogram (Zero-Animation Scholarly Seal)

public struct EditorialLambdaMonogram: View {
    @Environment(\.editorialPalette) private var palette

    public let size: CGFloat

    public init(size: CGFloat = 34) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [palette.accent, palette.accentDeep],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .strokeBorder(palette.folio.opacity(0.35), lineWidth: max(1.5, size * 0.06))
                .padding(size * 0.12)

            Text("λ")
                .font(.system(size: size * 0.52, weight: .bold, design: .rounded))
                .foregroundStyle(palette.isDark ? palette.canvas : palette.folio)
        }
        .frame(width: size, height: size)
        .shadow(color: palette.accent.opacity(0.35), radius: size * 0.18, y: size * 0.06)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("λ Haskell")
    }
}

// MARK: - Unified Editorial Directory Layout

public struct EditorialDirectoryLayout<Directory: View, Detail: View>: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(AppStateStore.self) private var store: AppStateStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let directoryTitle: String
    public let directoryWidth: CGFloat
    private let directory: Directory
    private let detail: Detail

    @State private var localShowCompactDrawer: Bool = false
    @State private var isOnScreen: Bool = false

    public init(
        directoryTitle: String,
        directoryWidth: CGFloat = EditorialMetrics.directoryWidth,
        @ViewBuilder directory: () -> Directory,
        @ViewBuilder detail: () -> Detail
    ) {
        self.directoryTitle = directoryTitle
        self.directoryWidth = directoryWidth
        self.directory = directory()
        self.detail = detail()
    }

    private var compactSheetBinding: Binding<Bool> {
        if let store {
            return Binding(
                get: { isOnScreen && store.showDirectoryInCompact },
                set: { newValue in
                    if isOnScreen || !newValue {
                        store.showDirectoryInCompact = newValue
                    }
                }
            )
        }
        return $localShowCompactDrawer
    }

    private var directoryDrawerOpen: Bool {
        if let store {
            return isOnScreen && store.showDirectoryDrawer
        }
        return localShowCompactDrawer
    }

    private func setDirectoryDrawer(_ open: Bool) {
        if let store {
            store.showDirectoryDrawer = open
        } else {
            localShowCompactDrawer = open
        }
    }

    public var body: some View {
        if horizontalSizeClass == .regular {
            ZStack(alignment: .trailing) {
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.clear)

                if directoryDrawerOpen {
                    Color.black.opacity(palette.isDark ? 0.46 : 0.22)
                        .onTapGesture { setDirectoryDrawer(false) }
                        .accessibilityLabel("关闭\(directoryTitle)")
                        .transition(.opacity)

                    VStack(spacing: 0) {
                        HStack {
                            Spacer()
                            Button("收起目录") {
                                setDirectoryDrawer(false)
                            }
                            .font(EditorialFonts.captionProse.weight(.semibold))
                            .foregroundStyle(palette.accent)
                            .frame(minHeight: EditorialMetrics.minTapTarget)
                            .accessibilityLabel("收起目录")
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 4)

                        directory
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(width: max(directoryWidth, 340))
                    .frame(maxHeight: .infinity)
                    .background(palette.folio.opacity(palette.isDark ? 0.92 : 0.94))
                    .atelierGlass(cornerRadius: 32, interactive: false)
                    .padding(.vertical, 8)
                    .padding(.trailing, 8)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .accessibilityAddTraits(.isModal)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(reduceMotion ? nil : AtelierMotion.toy, value: directoryDrawerOpen)
            .onAppear { isOnScreen = true }
            .onDisappear { isOnScreen = false }
        } else {
            ZStack(alignment: .bottomLeading) {
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.clear)

                Button {
                    compactSheetBinding.wrappedValue = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sidebar.left")
                            .font(.subheadline.weight(.medium))
                        Text("目录")
                            .font(EditorialFonts.captionProse)
                            .fontWeight(.semibold)
                    }
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(minHeight: EditorialMetrics.minTapTarget)
                    .atelierGlassCapsule()
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .padding(.leading, 16)
                .padding(.bottom, 16)
                .accessibilityLabel("打开\(directoryTitle)目录")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                isOnScreen = true
            }
            .onDisappear {
                isOnScreen = false
            }
            .sheet(isPresented: compactSheetBinding) {
                NavigationStack {
                    directory
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(palette.folio.ignoresSafeArea())
                        .navigationTitle(directoryTitle)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("完成") {
                                    compactSheetBinding.wrappedValue = false
                                }
                                .fontWeight(.semibold)
                                .foregroundStyle(palette.accent)
                            }
                        }
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
    }
}

// MARK: - Unified Editorial Directory Header

public struct EditorialDirectoryHeader: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let kicker: String
    public let title: String
    public let countText: String?
    private let searchText: Binding<String>?
    public let searchPlaceholder: String

    public init(
        kicker: String,
        title: String,
        countText: String? = nil,
        searchText: Binding<String>? = nil,
        searchPlaceholder: String = "搜索目录…"
    ) {
        self.kicker = kicker
        self.title = title
        self.countText = countText
        self.searchText = searchText
        self.searchPlaceholder = searchPlaceholder
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 8) {
                    Text(kicker)
                        .font(EditorialFonts.monoBadge)
                        .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .medium, bold: .bold))
                        .foregroundStyle(palette.accent)
                        .tracking(0.6)
                        .textCase(.uppercase)
                        .lineLimit(1)

                    Spacer(minLength: 6)

                    if let countText, !countText.isEmpty {
                        Text(countText)
                            .font(EditorialFonts.monoBadge)
                            .foregroundStyle(palette.secondaryInk)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(palette.linen)
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(palette.hairline, lineWidth: 0.75)
                            )
                    }
                }

                Text(title)
                    .font(EditorialFonts.subheading)
                    .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
            }

            if let searchBinding = searchText {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(palette.mutedInk)
                        .accessibilityHidden(true)

                    TextField(searchPlaceholder, text: searchBinding)
                        .font(EditorialFonts.captionProse)
                        .foregroundStyle(palette.ink)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .submitLabel(.search)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    if !searchBinding.wrappedValue.isEmpty {
                        Button {
                            searchBinding.wrappedValue = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.footnote)
                                .foregroundStyle(palette.mutedInk)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("清空搜索")
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(palette.linen.opacity(0.86))
                        )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.25 : 0.75)
                )
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .overlay(alignment: .bottom) {
            HairlineDivider()
        }
    }
}

// MARK: - Unified Editorial Directory Row

public struct EditorialDirectoryRow<Trailing: View>: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let indexBadge: String?
    public let title: String
    public let subtitle: String?
    public let isSelected: Bool
    public let action: () -> Void
    private let trailing: Trailing

    public init(
        indexBadge: String? = nil,
        title: String,
        subtitle: String? = nil,
        isSelected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.indexBadge = indexBadge
        self.title = title
        self.subtitle = subtitle
        self.isSelected = isSelected
        self.action = action
        self.trailing = trailing()
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                // 3pt Botanical Pine active accent bar
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(isSelected ? palette.accent : Color.clear)
                    .frame(width: 3, height: subtitle == nil ? 22 : 30)
                    .accessibilityHidden(true)

                if let indexBadge, !indexBadge.isEmpty {
                    Text(indexBadge)
                        .font(EditorialFonts.monoNumeral)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundStyle(isSelected ? palette.accent : palette.mutedInk)
                        .frame(minWidth: 24, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(EditorialFonts.captionProse)
                        .fontWeight(
                            EditorialFonts.weight(
                                for: legibilityWeight,
                                regular: isSelected ? .semibold : .medium,
                                bold: .bold
                            )
                        )
                        .foregroundStyle(isSelected ? palette.ink : palette.ink.opacity(0.92))
                        .lineLimit(1)

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(EditorialFonts.footnote)
                            .foregroundStyle(isSelected ? palette.secondaryInk : palette.mutedInk)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 6)

                trailing
            }
            .padding(.leading, 4)
            .padding(.trailing, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: EditorialMetrics.directoryRowMinHeight, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? palette.accentTint : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        isSelected
                            ? palette.accent.opacity(palette.isHighContrast ? 0.65 : 0.24)
                            : Color.clear,
                        lineWidth: palette.isHighContrast ? 1.25 : 0.75
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    private var accessibilityDescription: String {
        var parts: [String] = []
        if let indexBadge, !indexBadge.isEmpty {
            parts.append(indexBadge)
        }
        parts.append(title)
        if let subtitle, !subtitle.isEmpty {
            parts.append(subtitle)
        }
        return parts.joined(separator: "，")
    }
}

public extension EditorialDirectoryRow where Trailing == EmptyView {
    init(
        indexBadge: String? = nil,
        title: String,
        subtitle: String? = nil,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.init(
            indexBadge: indexBadge,
            title: title,
            subtitle: subtitle,
            isSelected: isSelected,
            action: action
        ) {
            EmptyView()
        }
    }
}

// MARK: - Unified Editorial Filter Chip Bar

public struct EditorialFilterChipItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let label: String
    public let count: Int?

    public init(id: String, label: String, count: Int? = nil) {
        self.id = id
        self.label = label
        self.count = count
    }
}

public struct EditorialFilterChipBar: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let items: [EditorialFilterChipItem]
    @Binding public var selection: String
    public var horizontalPadding: CGFloat

    public init(
        items: [EditorialFilterChipItem],
        selection: Binding<String>,
        horizontalPadding: CGFloat = 14
    ) {
        self.items = items
        self._selection = selection
        self.horizontalPadding = horizontalPadding
    }

    public init(
        options: [String],
        selection: Binding<String>,
        horizontalPadding: CGFloat = 14
    ) {
        self.items = options.map { EditorialFilterChipItem(id: $0, label: $0) }
        self._selection = selection
        self.horizontalPadding = horizontalPadding
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(items) { item in
                    let isActive = selection == item.id
                    Button {
                        if reduceMotion {
                            selection = item.id
                        } else {
                            withAnimation(.easeOut(duration: 0.14)) {
                                selection = item.id
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(item.label)
                                .font(EditorialFonts.codeCaption)
                                .fontWeight(
                                    EditorialFonts.weight(
                                        for: legibilityWeight,
                                        regular: isActive ? .semibold : .medium,
                                        bold: .bold
                                    )
                                )

                            if let count = item.count {
                                Text("\(count)")
                                    .font(EditorialFonts.monoBadge)
                                    .opacity(isActive ? 0.85 : 0.72)
                            }
                        }
                        .foregroundStyle(
                            isActive
                                ? (palette.isDark ? Color(hex: "#0F1115") : Color(hex: "#FCFBF8"))
                                : palette.secondaryInk
                        )
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .frame(minHeight: 32)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isActive ? palette.accent : palette.linen)
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(
                                    isActive ? Color.clear : palette.hairline,
                                    lineWidth: palette.isHighContrast ? 1.25 : 0.75
                                )
                        )
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .hoverEffect(.highlight)
                    .accessibilityLabel(item.count.map { "\(item.label)，\($0) 项" } ?? item.label)
                    .accessibilityAddTraits(isActive ? [.isButton, .isSelected] : [.isButton])
                }
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, 8)
        }
    }
}

// MARK: - Editorial Badge

public enum EditorialBadgeTone: Sendable {
    case neutral
    case accent
    case warn
    case fault
    case verified
}

public struct EditorialBadge: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let text: String
    public var tone: EditorialBadgeTone
    public var systemImage: String?

    public init(_ text: String, tone: EditorialBadgeTone = .neutral, systemImage: String? = nil) {
        self.text = text
        self.tone = tone
        self.systemImage = systemImage
    }

    public var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption2)
            }
            Text(text)
                .font(EditorialFonts.monoBadge)
                .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .medium, bold: .bold))
        }
        .foregroundStyle(foregroundColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                .fill(backgroundColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                .strokeBorder(borderColor, lineWidth: palette.isHighContrast ? 1.25 : 0.75)
        )
    }

    private var foregroundColor: Color {
        switch tone {
        case .neutral: return palette.secondaryInk
        case .accent: return palette.accent
        case .warn: return palette.warn
        case .fault: return palette.fault
        case .verified: return palette.verified
        }
    }

    private var backgroundColor: Color {
        switch tone {
        case .neutral: return palette.linen
        case .accent: return palette.accentTint
        case .warn: return palette.warnTint
        case .fault: return palette.faultTint
        case .verified: return palette.verifiedTint
        }
    }

    private var borderColor: Color {
        switch tone {
        case .neutral: return palette.hairline
        case .accent: return palette.accent.opacity(palette.isHighContrast ? 0.65 : 0.30)
        case .warn: return palette.warn.opacity(palette.isHighContrast ? 0.65 : 0.32)
        case .fault: return palette.fault.opacity(palette.isHighContrast ? 0.65 : 0.32)
        case .verified: return palette.verified.opacity(palette.isHighContrast ? 0.65 : 0.32)
        }
    }
}

// MARK: - Hairline Divider

public struct HairlineDivider: View {
    @Environment(\.editorialPalette) private var palette

    public var structural: Bool

    public init(structural: Bool = false) {
        self.structural = structural
    }

    public var body: some View {
        Rectangle()
            .fill(structural ? palette.structuralRule : palette.hairline)
            .frame(height: palette.isHighContrast ? 1.5 : 1.0)
            .accessibilityHidden(true)
    }
}

// MARK: - Editorial Section Header

public struct EditorialSectionHeader<Accessory: View>: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let eyebrow: String?
    public let title: String
    public let subtitle: String?
    private let accessory: Accessory

    public init(
        eyebrow: String? = nil,
        title: String,
        subtitle: String? = nil,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.eyebrow = eyebrow
        self.title = title
        self.subtitle = subtitle
        self.accessory = accessory()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    if let eyebrow, !eyebrow.isEmpty {
                        Text(eyebrow)
                            .font(EditorialFonts.monoNumeral)
                            .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .medium, bold: .bold))
                            .foregroundStyle(palette.accent)
                            .textCase(.uppercase)
                    }

                    Text(title)
                        .font(EditorialFonts.sectionHeading)
                        .foregroundStyle(palette.ink)
                }

                Spacer(minLength: 8)

                accessory
            }

            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(EditorialFonts.captionProse)
                    .foregroundStyle(palette.secondaryInk)
            }

            HairlineDivider()
                .padding(.top, 2)
        }
    }
}

public extension EditorialSectionHeader where Accessory == EmptyView {
    init(eyebrow: String? = nil, title: String, subtitle: String? = nil) {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle) {
            EmptyView()
        }
    }
}

// MARK: - Fast Cached Haskell Syntax Highlighter

@MainActor
public enum HaskellSyntaxHighlighter {
    private final class HighlightCacheBox: NSObject {
        let attributed: AttributedString
        init(_ attributed: AttributedString) {
            self.attributed = attributed
        }
    }

    private static let cache: NSCache<NSString, HighlightCacheBox> = {
        let c = NSCache<NSString, HighlightCacheBox>()
        c.countLimit = 256
        return c
    }()

    private static let keywords: Set<String> = [
        "let", "in", "where", "do", "case", "of",
        "data", "newtype", "type", "class", "instance", "deriving",
        "import", "module", "if", "then", "else", "forall",
        "qualified", "as", "hiding", "infix", "infixl", "infixr",
        "default", "family", "pattern", "via"
    ]

    private static let operatorScalars: Set<UnicodeScalar> = Set(":!#$%&*+./<=>?@\\^|-~".unicodeScalars)

    public static func highlight(_ code: String, highContrast: Bool = false) -> AttributedString {
        let cacheKey = "\(highContrast ? "1" : "0")|\(code)" as NSString
        if let cached = cache.object(forKey: cacheKey) {
            return cached.attributed
        }

        let colors = EditorialSyntaxColors.resolved(highContrast: highContrast)
        var result = AttributedString()

        let chars = Array(code)
        let n = chars.count
        var i = 0

        func appendToken(_ slice: ArraySlice<Character>, color: Color, isBold: Bool = false) {
            var part = AttributedString(String(slice))
            part.swiftUI.foregroundColor = color
            if isBold {
                part.inlinePresentationIntent = .stronglyEmphasized
            }
            result.append(part)
        }

        while i < n {
            let ch = chars[i]

            // 1. GHC Pragma {-# ... #-} or Block comment {- ... -}
            if ch == "{", i + 1 < n, chars[i + 1] == "-" {
                let isPragma = (i + 2 < n && chars[i + 2] == "#")
                let start = i
                i += 2
                var depth = 1
                while i < n && depth > 0 {
                    if chars[i] == "{", i + 1 < n, chars[i + 1] == "-" {
                        depth += 1
                        i += 2
                    } else if chars[i] == "-", i + 1 < n, chars[i + 1] == "}" {
                        depth -= 1
                        i += 2
                    } else {
                        i += 1
                    }
                }
                appendToken(chars[start..<i], color: isPragma ? colors.pragma : colors.comment)
                continue
            }

            // 2. Line comment: `--` (when not part of a longer operator like `-->`)
            if ch == "-", i + 1 < n, chars[i + 1] == "-" {
                var dashEnd = i + 2
                while dashEnd < n && chars[dashEnd] == "-" {
                    dashEnd += 1
                }
                let nextIsOperatorSymbol = dashEnd < n && isOperatorChar(chars[dashEnd])
                if !nextIsOperatorSymbol {
                    let start = i
                    while i < n && chars[i] != "\n" {
                        i += 1
                    }
                    appendToken(chars[start..<i], color: colors.comment)
                    continue
                }
            }

            // 3. String literal "..."
            if ch == "\"" {
                let start = i
                i += 1
                while i < n {
                    if chars[i] == "\\" && i + 1 < n {
                        i += 2
                    } else if chars[i] == "\"" {
                        i += 1
                        break
                    } else if chars[i] == "\n" {
                        break
                    } else {
                        i += 1
                    }
                }
                appendToken(chars[start..<i], color: colors.stringLiteral)
                continue
            }

            // 4. Char literal 'a' or '\n' (safe because identifiers with trailing primes are consumed in branch 6)
            if ch == "'" {
                let start = i
                if i + 2 < n && chars[i + 1] == "\\" && i + 3 < n && chars[i + 3] == "'" {
                    i += 4
                    appendToken(chars[start..<i], color: colors.stringLiteral)
                    continue
                } else if i + 2 < n && chars[i + 1] != "'" && chars[i + 1] != "\n" && chars[i + 2] == "'" {
                    i += 3
                    appendToken(chars[start..<i], color: colors.stringLiteral)
                    continue
                }
            }

            // 5. Numeric literal
            if ch.isNumber {
                let start = i
                i += 1
                if ch == "0", i < n, (chars[i] == "x" || chars[i] == "X") {
                    i += 1
                    while i < n && chars[i].isHexDigit {
                        i += 1
                    }
                } else {
                    while i < n && (chars[i].isNumber || chars[i] == "_") {
                        i += 1
                    }
                    if i + 1 < n && chars[i] == "." && chars[i + 1].isNumber {
                        i += 1
                        while i < n && chars[i].isNumber {
                            i += 1
                        }
                    }
                }
                appendToken(chars[start..<i], color: colors.numberLiteral)
                continue
            }

            // 6. Identifiers, Keywords, Capitalized Types / Constructors, and `ghci>` prompt
            if ch.isLetter || ch == "_" {
                let start = i
                i += 1
                while i < n && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_" || chars[i] == "'") {
                    i += 1
                }
                let word = String(chars[start..<i])

                if word == "ghci", i < n, chars[i] == ">" {
                    i += 1
                    appendToken(chars[start..<i], color: colors.comment)
                } else if keywords.contains(word) {
                    appendToken(chars[start..<i], color: colors.keyword, isBold: true)
                } else if let first = word.first, first.isUppercase {
                    appendToken(chars[start..<i], color: colors.typeName)
                } else {
                    appendToken(chars[start..<i], color: colors.plain)
                }
                continue
            }

            // 7. Haskell Operators & Type Punctuation (::, ->, =>, >>=, <$>, <*>, ., $, \, etc.)
            if isOperatorChar(ch) {
                let start = i
                i += 1
                while i < n && isOperatorChar(chars[i]) {
                    i += 1
                }
                appendToken(chars[start..<i], color: colors.operatorToken)
                continue
            }

            // 8. Plain whitespace, delimiters, and other characters (batched for speed)
            let start = i
            i += 1
            while i < n {
                let c = chars[i]
                if c == "{" || c == "-" || c == "\"" || c == "'" || c.isNumber || c.isLetter || c == "_" || isOperatorChar(c) {
                    break
                }
                i += 1
            }
            appendToken(chars[start..<i], color: colors.plain)
        }

        cache.setObject(HighlightCacheBox(result), forKey: cacheKey)
        return result
    }

    private static func isOperatorChar(_ ch: Character) -> Bool {
        guard ch.unicodeScalars.count == 1, let scalar = ch.unicodeScalars.first else {
            return false
        }
        return operatorScalars.contains(scalar)
    }
}

// MARK: - Code Plate View (GHCi-Free, Syntax Highlighted, Inline Type & Output Reveal)

public struct CodePlateView: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let title: String?
    public let code: String
    public let displayCode: String?
    public let typeSignature: String?
    public let expectedOutput: String?
    public let description: String?
    public let showLineNumbers: Bool
    public let languageLabel: String

    @State private var didCopy: Bool = false
    @State private var revealTypeSignature: Bool = false
    @State private var revealExpectedOutput: Bool = false

    public init(
        title: String? = nil,
        code: String,
        displayCode: String? = nil,
        typeSignature: String? = nil,
        expectedOutput: String? = nil,
        description: String? = nil,
        showLineNumbers: Bool = false,
        languageLabel: String = "Haskell"
    ) {
        self.title = title
        self.code = code
        self.displayCode = displayCode
        self.typeSignature = typeSignature
        self.expectedOutput = expectedOutput
        self.description = description
        self.showLineNumbers = showLineNumbers
        self.languageLabel = languageLabel
    }

    public init(
        snippet: CodeSnippet,
        showLineNumbers: Bool = false
    ) {
        self.init(
            title: snippet.title,
            code: snippet.code,
            displayCode: snippet.displayCode,
            typeSignature: snippet.typeQuery,
            expectedOutput: snippet.expectedOutput,
            description: snippet.description,
            showLineNumbers: showLineNumbers,
            languageLabel: "Haskell"
        )
    }

    private var visibleCode: String {
        if let displayCode, !displayCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return displayCode
        }
        return code
    }

    private var trimmedTypeSignature: String? {
        guard let value = typeSignature?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else { return nil }
        return value
    }

    private var trimmedExpectedOutput: String? {
        guard let value = expectedOutput?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else { return nil }
        return value
    }

    private var shouldHighlightHaskell: Bool {
        let lower = languageLabel.lowercased()
        return lower.contains("haskell") || lower == "ghci"
    }

    private var lineCount: Int {
        max(1, visibleCode.components(separatedBy: "\n").count)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Plate Header Bar
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Text(languageLabel)
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(palette.codeAccent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(palette.codeAccent.opacity(0.16))
                        )

                    if let title, !title.isEmpty {
                        Text(title)
                            .font(EditorialFonts.captionProse)
                            .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .medium, bold: .bold))
                            .foregroundStyle(palette.codeInk)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                // Inline Type Signature Reveal Toggle
                if trimmedTypeSignature != nil {
                    Button {
                        toggleReveal($revealTypeSignature)
                    } label: {
                        HStack(spacing: 4) {
                            Text("::")
                                .fontWeight(.bold)
                            Text("类型签名")
                        }
                        .font(EditorialFonts.codeCaption)
                        .foregroundStyle(revealTypeSignature ? Color(hex: "#0F1115") : palette.codeInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(revealTypeSignature ? palette.syntaxColors.typeName : Color.white.opacity(0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(
                                    revealTypeSignature ? Color.clear : Color.white.opacity(0.16),
                                    lineWidth: 0.75
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .hoverEffect(.highlight)
                    .accessibilityLabel(revealTypeSignature ? "隐藏类型签名" : "显示类型签名")
                }

                // Inline Expected Output Reveal Toggle
                if trimmedExpectedOutput != nil {
                    Button {
                        toggleReveal($revealExpectedOutput)
                    } label: {
                        Label("运行输出", systemImage: revealExpectedOutput ? "eye.fill" : "eye")
                            .font(EditorialFonts.codeCaption)
                            .fontWeight(.medium)
                            .foregroundStyle(revealExpectedOutput ? Color(hex: "#0F1115") : palette.codeAccent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(revealExpectedOutput ? palette.codeAccent : palette.codeAccent.opacity(0.14))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(
                                        revealExpectedOutput ? Color.clear : palette.codeAccent.opacity(0.35),
                                        lineWidth: 0.75
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .hoverEffect(.highlight)
                    .accessibilityLabel(revealExpectedOutput ? "隐藏运行输出" : "显示运行输出")
                }

                // Copy Action
                Button(action: copyCode) {
                    Label(didCopy ? "已复制" : "复制", systemImage: didCopy ? "checkmark" : "doc.on.doc")
                        .font(EditorialFonts.codeCaption)
                        .foregroundStyle(didCopy ? palette.codeAccent : palette.codeMuted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.white.opacity(0.06))
                        )
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel(didCopy ? "已复制 Haskell 代码" : "复制 Haskell 代码")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.035))

            Rectangle()
                .fill(Color.white.opacity(palette.isHighContrast ? 0.24 : 0.10))
                .frame(height: 1)

            // Horizontally Scrollable Syntax-Highlighted Code Well
            ScrollView(.horizontal, showsIndicators: true) {
                HStack(alignment: .top, spacing: 14) {
                    if showLineNumbers {
                        VStack(alignment: .trailing, spacing: 0) {
                            ForEach(1...lineCount, id: \.self) { lineNum in
                                Text("\(lineNum)")
                                    .font(EditorialFonts.codeBody)
                                    .monospacedDigit()
                                    .foregroundStyle(palette.codeMuted.opacity(0.55))
                                    .lineSpacing(4)
                            }
                        }
                        .padding(.trailing, 8)
                        .overlay(alignment: .trailing) {
                            Rectangle()
                                .fill(Color.white.opacity(0.10))
                                .frame(width: 1)
                        }
                        .accessibilityHidden(true)
                    }

                    codeTextView
                        .font(EditorialFonts.codeBody)
                        .lineSpacing(4)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Scholarly Reveal Strip: Type Signature
            if revealTypeSignature, let sig = trimmedTypeSignature {
                Rectangle()
                    .fill(Color.white.opacity(palette.isHighContrast ? 0.20 : 0.08))
                    .frame(height: 1)

                HStack(alignment: .top, spacing: 10) {
                    Text(":: 类型")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(palette.syntaxColors.typeName)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(palette.syntaxColors.typeName.opacity(0.15))
                        )

                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(HaskellSyntaxHighlighter.highlight(sig, highContrast: palette.isHighContrast))
                            .font(EditorialFonts.codeInline)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(palette.syntaxColors.typeName.opacity(0.05))
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }

            // Scholarly Reveal Strip: Expected Output
            if revealExpectedOutput, let output = trimmedExpectedOutput {
                Rectangle()
                    .fill(Color.white.opacity(palette.isHighContrast ? 0.20 : 0.08))
                    .frame(height: 1)

                HStack(alignment: .top, spacing: 10) {
                    Text("⇒ 输出")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(palette.codeAccent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(palette.codeAccent.opacity(0.16))
                        )

                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(output)
                            .font(EditorialFonts.codeCaption)
                            .foregroundStyle(palette.codeInk.opacity(0.95))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(palette.codeAccent.opacity(0.06))
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }

            // Optional Explanatory Caption Footer
            if let description, !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Rectangle()
                    .fill(Color.white.opacity(palette.isHighContrast ? 0.20 : 0.08))
                    .frame(height: 1)

                Text(description)
                    .font(EditorialFonts.footnote)
                    .foregroundStyle(palette.codeMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.02))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                .fill(palette.codeWell)
        )
        .clipShape(RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                .strokeBorder(
                    palette.isDark
                        ? palette.structuralRule
                        : Color(hex: "#1A1B1E").opacity(palette.isHighContrast ? 0.45 : 0.18),
                    lineWidth: palette.isHighContrast ? 1.5 : 1
                )
        )
        .draggable(code)
        .contextMenu {
            Button("复制代码", systemImage: "doc.on.doc") {
                copyCode()
            }
            if trimmedTypeSignature != nil {
                Button(
                    revealTypeSignature ? "隐藏类型签名" : "显示类型签名",
                    systemImage: "function"
                ) {
                    toggleReveal($revealTypeSignature)
                }
            }
            if trimmedExpectedOutput != nil {
                Button(
                    revealExpectedOutput ? "隐藏运行输出" : "显示运行输出",
                    systemImage: revealExpectedOutput ? "eye.slash" : "eye"
                ) {
                    toggleReveal($revealExpectedOutput)
                }
            }
        }
    }

    @ViewBuilder
    private var codeTextView: some View {
        if shouldHighlightHaskell {
            Text(HaskellSyntaxHighlighter.highlight(visibleCode, highContrast: palette.isHighContrast))
        } else {
            Text(visibleCode)
                .foregroundStyle(palette.codeInk)
        }
    }

    private func toggleReveal(_ flag: Binding<Bool>) {
        if reduceMotion {
            flag.wrappedValue.toggle()
        } else {
            withAnimation(.easeOut(duration: 0.18)) {
                flag.wrappedValue.toggle()
            }
        }
    }

    private func copyCode() {
        UIPasteboard.general.string = code
        if reduceMotion {
            didCopy = true
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                didCopy = true
            }
        }
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            await MainActor.run {
                if reduceMotion {
                    didCopy = false
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        didCopy = false
                    }
                }
            }
        }
    }
}

// MARK: - Pitfall Callout View

public struct PitfallCalloutView: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let title: String
    public let bodyText: String
    public let wrongCode: String?
    public let rightCode: String?

    @State private var copiedRightCode: Bool = false

    public init(
        title: String,
        body: String,
        wrongCode: String? = nil,
        rightCode: String? = nil
    ) {
        self.title = title
        self.bodyText = body
        self.wrongCode = wrongCode
        self.rightCode = rightCode
    }

    public init(pitfall: PitfallCallout) {
        self.init(
            title: pitfall.title,
            body: pitfall.body,
            wrongCode: pitfall.wrongCode,
            rightCode: pitfall.rightCode
        )
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 0) {
            // 3pt Terracotta editorial left bar
            Rectangle()
                .fill(palette.warn)
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(palette.warn)
                        .accessibilityHidden(true)

                    Text("易错点 · \(title)")
                        .font(EditorialFonts.cardTitle)
                        .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                        .foregroundStyle(palette.ink)
                }

                Text(bodyText)
                    .font(EditorialFonts.bodyProse)
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(5)

                if hasContrastCode {
                    contrastCodeSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.folio)
        .clipShape(RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.5 : 1)
        )
    }

    private var hasContrastCode: Bool {
        let hasWrong = !(wrongCode?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        let hasRight = !(rightCode?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        return hasWrong || hasRight
    }

    @ViewBuilder
    private var contrastCodeSection: some View {
        if horizontalSizeClass == .regular,
           let wrongCode, !wrongCode.isEmpty,
           let rightCode, !rightCode.isEmpty {
            HStack(alignment: .top, spacing: 12) {
                contrastBlock(label: "常见误写", code: wrongCode, isWrong: true)
                contrastBlock(label: "地道写法", code: rightCode, isWrong: false)
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if let wrongCode, !wrongCode.isEmpty {
                    contrastBlock(label: "常见误写", code: wrongCode, isWrong: true)
                }
                if let rightCode, !rightCode.isEmpty {
                    contrastBlock(label: "地道写法", code: rightCode, isWrong: false)
                }
            }
        }
    }

    private func contrastBlock(label: String, code: String, isWrong: Bool) -> some View {
        let accent = isWrong ? palette.fault : palette.verified
        let tint = isWrong ? palette.faultTint : palette.verifiedTint

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(label, systemImage: isWrong ? "xmark.circle" : "checkmark.circle")
                    .font(EditorialFonts.codeCaption)
                    .fontWeight(.semibold)
                    .foregroundStyle(accent)

                Spacer(minLength: 6)

                if !isWrong {
                    Button {
                        UIPasteboard.general.string = code
                        copiedRightCode = true
                        Task {
                            try? await Task.sleep(nanoseconds: 1_500_000_000)
                            await MainActor.run { copiedRightCode = false }
                        }
                    } label: {
                        Label(copiedRightCode ? "已复制" : "复制", systemImage: copiedRightCode ? "checkmark" : "doc.on.doc")
                            .font(EditorialFonts.monoBadge)
                            .foregroundStyle(palette.accent)
                    }
                    .buttonStyle(.plain)
                    .hoverEffect(.highlight)
                    .accessibilityLabel("复制地道写法代码")
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(EditorialFonts.codeInline)
                    .foregroundStyle(palette.ink)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                .fill(tint)
        )
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                .strokeBorder(accent.opacity(palette.isHighContrast ? 0.65 : 0.28), lineWidth: palette.isHighContrast ? 1.25 : 1)
        )
        .draggable(code)
    }
}

// MARK: - Celebration Toast Banner

public struct CelebrationToastBanner: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let message: String
    public let onDismiss: () -> Void

    public init(message: String, onDismiss: @escaping () -> Void) {
        self.message = message
        self.onDismiss = onDismiss
    }

    public var body: some View {
        HStack(spacing: 12) {
            LottieAnimationView(
                name: "chapter_complete_seal",
                loopMode: .playOnce,
                isPlaying: true,
                isDarkTheme: palette.isDark
            )
            .frame(width: 40, height: 40)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("验证达成")
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(palette.verified)

                Text(message)
                    .font(EditorialFonts.captionProse)
                    .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .medium, bold: .bold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(2)
            }

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.mutedInk)
                    .frame(width: 28, height: 28)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel("关闭提示")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .atelierGlass(cornerRadius: 18)
        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("验证达成：\(message)")
    }
}
