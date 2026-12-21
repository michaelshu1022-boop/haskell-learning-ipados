import SwiftUI

// MARK: - Mastery Ring

public struct AtelierMasteryRing: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let progress: Double
    public let label: String

    public init(progress: Double, label: String) {
        self.progress = min(1, max(0, progress))
        self.label = label
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(palette.linen, lineWidth: 8)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [palette.accent, palette.verified, palette.accent],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(AtelierMotion.resolved(AtelierMotion.silk, reduceMotion: reduceMotion), value: progress)

            VStack(spacing: 2) {
                Text("\(Int((progress * 100).rounded()))%")
                    .font(EditorialFonts.cardTitle)
                    .foregroundStyle(palette.ink)
                Text(label)
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(palette.mutedInk)
            }
        }
        .frame(width: 92, height: 92)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) \(Int((progress * 100).rounded()))%")
    }
}

// MARK: - Damped Detent Wheel (Flashcard Ratings)

public struct AtelierDetentWheel: View {
    public struct Detent: Identifiable, Hashable {
        public let id: Int
        public let title: String
        public let shortcut: String

        public init(id: Int, title: String, shortcut: String) {
            self.id = id
            self.title = title
            self.shortcut = shortcut
        }
    }

    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let detents: [Detent]
    public let tintForIndex: (Int) -> Color
    public let onCommit: (Int) -> Void

    @State private var dragOffset: CGFloat = 0
    @State private var highlightedIndex: Int = 0

    public init(
        detents: [Detent],
        tintForIndex: @escaping (Int) -> Color,
        onCommit: @escaping (Int) -> Void
    ) {
        self.detents = detents
        self.tintForIndex = tintForIndex
        self.onCommit = onCommit
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("转动阻尼滚轮自评，或按 1 / 2 / 3")
                .font(EditorialFonts.footnote)
                .foregroundStyle(palette.secondaryInk)

            GeometryReader { geo in
                let slot = max(geo.size.width / CGFloat(max(detents.count, 1)), 1)

                ZStack {
                    Capsule(style: .continuous)
                        .fill(palette.linen)
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(palette.hairline, lineWidth: 1)
                        )

                    HStack(spacing: 0) {
                        ForEach(Array(detents.enumerated()), id: \.element.id) { index, detent in
                            let isActive = index == highlightedIndex
                            VStack(spacing: 4) {
                                Text(detent.shortcut)
                                    .font(EditorialFonts.monoBadge)
                                Text(detent.title)
                                    .font(EditorialFonts.captionProse)
                                    .fontWeight(
                                        EditorialFonts.weight(
                                            for: legibilityWeight,
                                            regular: isActive ? .semibold : .medium,
                                            bold: .bold
                                        )
                                    )
                            }
                            .foregroundStyle(isActive ? Color.white : palette.secondaryInk)
                            .frame(width: slot, height: 96)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isActive ? tintForIndex(index) : Color.clear)
                                    .padding(6)
                            )
                            .scaleEffect(isActive ? 1.04 : 0.96)
                        }
                    }
                    .offset(x: rubberBand(dragOffset, limit: slot * 0.42))
                }
                .contentShape(Capsule(style: .continuous))
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            dragOffset = value.translation.width
                            let next = index(for: value.location.x, width: geo.size.width)
                            if next != highlightedIndex {
                                highlightedIndex = next
                                AtelierFeedback.select()
                            }
                        }
                        .onEnded { value in
                            let next = index(for: value.location.x, width: geo.size.width)
                            highlightedIndex = next
                            if reduceMotion {
                                dragOffset = 0
                            } else {
                                withAnimation(AtelierMotion.toy) {
                                    dragOffset = 0
                                }
                            }
                            AtelierFeedback.detent()
                            onCommit(detents[next].id)
                        }
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("掌握程度滚轮，当前 \(detents[highlightedIndex].title)")
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment:
                        highlightedIndex = min(detents.count - 1, highlightedIndex + 1)
                    case .decrement:
                        highlightedIndex = max(0, highlightedIndex - 1)
                    @unknown default:
                        break
                    }
                    onCommit(detents[highlightedIndex].id)
                }
            }
            .frame(height: 100)
        }
        .padding(14)
        .atelierFolioPlate(cornerRadius: 20)
    }

    private func index(for x: CGFloat, width: CGFloat) -> Int {
        guard !detents.isEmpty, width > 0 else { return 0 }
        let raw = Int((x / width) * CGFloat(detents.count))
        return min(max(raw, 0), detents.count - 1)
    }

    private func rubberBand(_ offset: CGFloat, limit: CGFloat) -> CGFloat {
        let clamped = min(max(offset, -limit * 2), limit * 2)
        return clamped / (1 + abs(clamped) / max(limit, 1))
    }
}

// MARK: - Damped Step Scrubber (Reduction Lab)

public struct AtelierDampedScrubber: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let stepCount: Int
    @Binding public var index: Int
    public var accent: Color

    @State private var liveProgress: CGFloat? = nil

    public init(stepCount: Int, index: Binding<Int>, accent: Color) {
        self.stepCount = stepCount
        self._index = index
        self.accent = accent
    }

    private var maxIndex: Int { max(stepCount - 1, 0) }

    private var progress: CGFloat {
        if let liveProgress { return liveProgress }
        guard maxIndex > 0 else { return stepCount == 0 ? 0 : 1 }
        return CGFloat(min(max(index, 0), maxIndex)) / CGFloat(maxIndex)
    }

    public var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let thumbX = progress * (width - 52)

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(palette.linen)
                    .frame(height: 28)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(palette.hairline, lineWidth: 1)
                    )

                Capsule(style: .continuous)
                    .fill(accent)
                    .frame(width: max(28, thumbX + 26), height: 28)

                Circle()
                    .fill(palette.folio)
                    .frame(width: 52, height: 52)
                    .overlay(
                        Circle()
                            .strokeBorder(accent, lineWidth: 4)
                    )
                    .shadow(color: Color.black.opacity(palette.isDark ? 0.45 : 0.18), radius: 10, y: 4)
                    .offset(x: thumbX)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let raw = min(max(value.location.x / width, 0), 1)
                        liveProgress = raw
                        let next = Int((raw * CGFloat(maxIndex)).rounded())
                        if next != index {
                            index = next
                            AtelierFeedback.tick()
                        }
                    }
                    .onEnded { _ in
                        liveProgress = nil
                        AtelierFeedback.detent()
                    }
            )
        }
        .frame(height: 64)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("归约步进滑块")
        .accessibilityValue("第 \(index + 1) 步，共 \(max(stepCount, 1)) 步")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                index = min(maxIndex, index + 1)
            case .decrement:
                index = max(0, index - 1)
            @unknown default:
                break
            }
        }
        .animation(AtelierMotion.resolved(AtelierMotion.snap, reduceMotion: reduceMotion), value: index)
    }
}

// MARK: - Radial Tool Disk (Pencil Scratchpad)

public struct AtelierRadialToolItem: Identifiable {
    public let id: String
    public let title: String
    public let systemImage: String
    public let isActive: Bool
    public let action: () -> Void

    public init(
        id: String,
        title: String,
        systemImage: String,
        isActive: Bool = false,
        action: @escaping () -> Void
    ) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.isActive = isActive
        self.action = action
    }
}

public struct AtelierRadialToolDisk: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let items: [AtelierRadialToolItem]
    @State private var isExpanded: Bool = true

    public init(items: [AtelierRadialToolItem]) {
        self.items = items
    }

    public var body: some View {
        ZStack {
            if isExpanded {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    let angle = angleForItem(index: index, count: items.count)
                    Button {
                        AtelierFeedback.tick()
                        item.action()
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: item.systemImage)
                                .font(.body.weight(.semibold))
                            Text(item.title)
                                .font(EditorialFonts.monoBadge)
                        }
                        .foregroundStyle(item.isActive ? palette.accent : palette.ink)
                        .frame(width: 58, height: 58)
                        .atelierGlass(cornerRadius: 18)
                    }
                    .buttonStyle(AtelierPressStyle())
                    .offset(offset(for: angle, radius: 86))
                    .accessibilityLabel(item.title)
                    .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                }
            }

            Button {
                AtelierFeedback.select()
                if reduceMotion {
                    isExpanded.toggle()
                } else {
                    withAnimation(AtelierMotion.toy) {
                        isExpanded.toggle()
                    }
                }
            } label: {
                Image(systemName: isExpanded ? "xmark" : "circle.hexagongrid.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(palette.accent)
                    .frame(width: 64, height: 64)
                    .atelierGlass(cornerRadius: 32)
            }
            .buttonStyle(AtelierPressStyle(scale: 0.92))
            .accessibilityLabel(isExpanded ? "收起工具盘" : "展开左手工具盘")
        }
        .frame(width: 240, height: 240)
    }

    private func angleForItem(index: Int, count: Int) -> Double {
        let start = -140.0
        let end = 40.0
        guard count > 1 else { return -50 }
        return start + (end - start) * Double(index) / Double(count - 1)
    }

    private func offset(for degrees: Double, radius: CGFloat) -> CGSize {
        let radians = degrees * .pi / 180
        return CGSize(width: cos(radians) * radius, height: sin(radians) * radius)
    }
}

// MARK: - Bottom Instrument Key

public struct AtelierKeybedItem: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let mode: AppMode
    public let isSelected: Bool
    public let badge: String?
    public let action: () -> Void

    public init(mode: AppMode, isSelected: Bool, badge: String?, action: @escaping () -> Void) {
        self.mode = mode
        self.isSelected = isSelected
        self.badge = badge
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: mode.systemImage)
                    .font(.title2.weight(.semibold))
                Text(mode.shortTitle)
                    .font(EditorialFonts.captionProse)
                    .fontWeight(
                        EditorialFonts.weight(
                            for: legibilityWeight,
                            regular: isSelected ? .bold : .semibold,
                            bold: .bold
                        )
                    )
                if let badge, !badge.isEmpty {
                    Text(badge)
                        .font(EditorialFonts.monoBadge)
                        .opacity(0.86)
                }
            }
            .foregroundStyle(isSelected ? (palette.isDark ? palette.canvas : palette.folio) : palette.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 84)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(isSelected ? palette.accent : palette.linen.opacity(0.72))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(
                        isSelected ? palette.accentDeep.opacity(0.5) : palette.hairline,
                        lineWidth: 1
                    )
            )
            .shadow(
                color: isSelected ? palette.accent.opacity(0.35) : Color.clear,
                radius: 12,
                y: 6
            )
        }
        .buttonStyle(AtelierPressStyle(scale: 0.94))
        .hoverEffect(.highlight)
        .accessibilityLabel("\(mode.title)，\(mode.subtitle)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }
}

// MARK: - Floating Mode Dock Button

public struct AtelierDockItem: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.legibilityWeight) private var legibilityWeight

    public let mode: AppMode
    public let isSelected: Bool
    public let badge: String?
    public let action: () -> Void

    public init(mode: AppMode, isSelected: Bool, badge: String?, action: @escaping () -> Void) {
        self.mode = mode
        self.isSelected = isSelected
        self.badge = badge
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: mode.systemImage)
                    .font(.title3.weight(.semibold))
                    .frame(width: 46, height: 46)
                    .foregroundStyle(isSelected ? palette.folio : palette.ink)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isSelected ? palette.accent : palette.linen.opacity(0.55))
                    )

                Text(mode.shortTitle)
                    .font(EditorialFonts.monoBadge)
                    .fontWeight(
                        EditorialFonts.weight(
                            for: legibilityWeight,
                            regular: isSelected ? .semibold : .medium,
                            bold: .bold
                        )
                    )
                    .foregroundStyle(isSelected ? palette.ink : palette.secondaryInk)

                if let badge, !badge.isEmpty {
                    Text(badge)
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(isSelected ? palette.accent : palette.mutedInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(width: 76)
            .contentShape(Rectangle())
        }
        .buttonStyle(AtelierPressStyle())
        .hoverEffect(.highlight)
        .accessibilityLabel("\(mode.title)，\(mode.subtitle)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }
}
