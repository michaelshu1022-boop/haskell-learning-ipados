import SwiftUI
import UIKit

// MARK: - Flashcard Deck Filter

private enum FlashcardDeckSelection: Hashable {
    case all
    case due
    case mastered
    case stage(Int) // 1...4

    var title: String {
        switch self {
        case .all: return "全部卡片"
        case .due: return "待复习 / 未掌握"
        case .mastered: return "已掌握"
        case .stage(1): return "第一阶段 · 纯函数基石"
        case .stage(2): return "第二阶段 · 类型与函数构造"
        case .stage(3): return "第三阶段 · 代数抽象与效应世界"
        case .stage(4): return "第四阶段 · Monad 家族与不可变结构"
        default: return "全部卡片"
        }
    }

    var shortStageTitle: String {
        switch self {
        case .stage(1): return "纯函数基石"
        case .stage(2): return "类型与函数构造"
        case .stage(3): return "代数抽象与效应"
        case .stage(4): return "Monad 与不可变结构"
        default: return title
        }
    }
}

// MARK: - 3D Card Flip Animatable Modifier (iPadOS 17.0+)

private struct FlashcardFlipModifier: ViewModifier, Animatable {
    var angle: Double
    let isBack: Bool

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let displayedAngle = isBack ? (angle - 180.0) : angle
        let isVisible = isBack ? (angle >= 90.0) : (angle < 90.0)

        return content
            .opacity(isVisible ? 1.0 : 0.0)
            .allowsHitTesting(isVisible)
            .rotation3DEffect(
                .degrees(displayedAngle),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.55
            )
    }
}

// MARK: - Flashcards Study View (V2 Unified Editorial Studio)

public struct FlashcardsStudyView: View {
    @Environment(AppStateStore.self) private var store
    @Environment(CurriculumRepository.self) private var repository
    @Environment(\.editorialPalette) private var palette
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    @State private var selectedDeck: FlashcardDeckSelection = .all
    @State private var selectedCategory: String = "ALL"
    @State private var searchQuery: String = ""

    @State private var currentIndex: Int = 0
    @State private var isFlipped: Bool = false
    @State private var cardTilt: CGSize = .zero
    @State private var reviewedIdsInSession: Set<String> = []
    @State private var isSessionCompleted: Bool = false

    public init() {}

    private var allCards: [FlashcardItem] {
        repository.flashcards
    }

    private var categoryOptions: [String] {
        var seen: Set<String> = []
        var ordered: [String] = []
        for card in allCards {
            if seen.insert(card.category).inserted {
                ordered.append(card.category)
            }
        }
        return ordered
    }

    private var categoryChipItems: [EditorialFilterChipItem] {
        var items: [EditorialFilterChipItem] = [
            EditorialFilterChipItem(id: "ALL", label: "全部分类", count: allCards.count)
        ]
        for category in categoryOptions {
            let count = allCards.filter { $0.category == category }.count
            items.append(EditorialFilterChipItem(id: category, label: category, count: count))
        }
        return items
    }

    private var normalizedSearch: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredDeck: [FlashcardItem] {
        allCards.filter { card in
            let level = store.flashcardMastery[card.id] ?? 0

            switch selectedDeck {
            case .all:
                break
            case .due:
                if level == 3 { return false }
            case .mastered:
                if level != 3 { return false }
            case .stage(let stageNum):
                if stageNumber(for: card) != stageNum { return false }
            }

            if selectedCategory != "ALL" && card.category != selectedCategory {
                return false
            }

            if !normalizedSearch.isEmpty {
                let haystack = "\(card.frontTitle) \(card.frontPrompt) \(card.backAnswer) \(card.category) \(card.stageLabel)".lowercased()
                if !haystack.contains(normalizedSearch) {
                    return false
                }
            }

            return true
        }
    }

    private var safeIndex: Int {
        guard !filteredDeck.isEmpty else { return 0 }
        return min(max(currentIndex, 0), filteredDeck.count - 1)
    }

    private var currentCard: FlashcardItem? {
        guard !filteredDeck.isEmpty else { return nil }
        return filteredDeck[safeIndex]
    }

    private var masteredTotalCount: Int {
        allCards.filter { (store.flashcardMastery[$0.id] ?? 0) == 3 }.count
    }

    private var dueTotalCount: Int {
        max(0, allCards.count - masteredTotalCount)
    }

    public var body: some View {
        EditorialDirectoryLayout(directoryTitle: "复习卡组") {
            directoryPane
        } detail: {
            detailStagePane
        }
        .onChange(of: selectedDeck) { _, _ in resetSessionPointer() }
        .onChange(of: selectedCategory) { _, _ in resetSessionPointer() }
        .onChange(of: searchQuery) { _, _ in resetSessionPointer() }
    }

    // MARK: - Unified Left Directory

    private var directoryPane: some View {
        VStack(spacing: 0) {
            EditorialDirectoryHeader(
                kicker: "SPACED REPETITION · \(allCards.count) 卡",
                title: "概念卡片",
                countText: "\(masteredTotalCount)/\(allCards.count)",
                searchText: $searchQuery,
                searchPlaceholder: "搜索概念、签名或直觉…"
            )

            EditorialFilterChipBar(
                items: categoryChipItems,
                selection: $selectedCategory
            )

            HairlineDivider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    // Section 1: Mastery Deck Filters
                    VStack(alignment: .leading, spacing: 4) {
                        directorySectionLabel("复习状态卡组")

                        EditorialDirectoryRow(
                            indexBadge: "ALL",
                            title: "全部卡片",
                            subtitle: "完整间隔复习卡组",
                            isSelected: selectedDeck == .all,
                            action: { selectDeck(.all) }
                        ) {
                            deckCountPill("\(allCards.count)")
                        }

                        EditorialDirectoryRow(
                            indexBadge: "DUE",
                            title: "待复习 / 未掌握",
                            subtitle: "优先巩固尚未掌握的概念",
                            isSelected: selectedDeck == .due,
                            action: { selectDeck(.due) }
                        ) {
                            deckCountPill("\(dueTotalCount)", tint: dueTotalCount > 0 ? palette.warn : palette.verified)
                        }

                        EditorialDirectoryRow(
                            indexBadge: "OK",
                            title: "已掌握",
                            subtitle: "随时回顾巩固长时记忆",
                            isSelected: selectedDeck == .mastered,
                            action: { selectDeck(.mastered) }
                        ) {
                            deckCountPill("\(masteredTotalCount)", tint: palette.verified)
                        }
                    }

                    HairlineDivider()
                        .padding(.horizontal, 4)

                    // Section 2: 4 Stage-Grouped Decks
                    VStack(alignment: .leading, spacing: 4) {
                        directorySectionLabel("按学习阶段分组")

                        ForEach(1...4, id: \.self) { stageNum in
                            let deck = FlashcardDeckSelection.stage(stageNum)
                            let stageCards = allCards.filter { stageNumber(for: $0) == stageNum }
                            let stageMastered = stageCards.filter { (store.flashcardMastery[$0.id] ?? 0) == 3 }.count

                            EditorialDirectoryRow(
                                indexBadge: String(format: "S%d", stageNum),
                                title: deck.shortStageTitle,
                                subtitle: stageChapterRangeText(stageNum),
                                isSelected: selectedDeck == deck,
                                action: { selectDeck(deck) }
                            ) {
                                deckCountPill(
                                    "\(stageMastered)/\(stageCards.count)",
                                    tint: (stageMastered == stageCards.count && !stageCards.isEmpty) ? palette.verified : nil
                                )
                            }
                        }
                    }

                    HairlineDivider()
                        .padding(.horizontal, 4)

                    // Section 3: Individual Card Quick-Jump List
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            directorySectionLabel("当前卡组快跳（\(filteredDeck.count)）")
                            Spacer()
                        }

                        if filteredDeck.isEmpty {
                            Text("当前筛选下暂无匹配卡片")
                                .font(EditorialFonts.footnote)
                                .foregroundStyle(palette.mutedInk)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                        } else {
                            ForEach(Array(filteredDeck.enumerated()), id: \.element.id) { index, card in
                                let level = store.flashcardMastery[card.id] ?? 0
                                let isCurrent = !isSessionCompleted && currentCard?.id == card.id

                                EditorialDirectoryRow(
                                    indexBadge: String(format: "%02d", index + 1),
                                    title: card.frontTitle,
                                    subtitle: "Ch.\(String(format: "%02d", card.chapterId)) · \(card.category)",
                                    isSelected: isCurrent,
                                    action: {
                                        jumpToCard(at: index)
                                    }
                                ) {
                                    masteryDot(for: level)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 12)
            }
        }
    }

    private func directorySectionLabel(_ title: String) -> some View {
        Text(title)
            .font(EditorialFonts.monoBadge)
            .foregroundStyle(palette.mutedInk)
            .padding(.horizontal, 8)
            .padding(.bottom, 2)
    }

    private func deckCountPill(_ text: String, tint: Color? = nil) -> some View {
        Text(text)
            .font(EditorialFonts.monoBadge)
            .foregroundStyle(tint ?? palette.secondaryInk)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(palette.linen)
            )
    }

    private func masteryDot(for level: Int) -> some View {
        Group {
            switch level {
            case 3:
                Circle()
                    .fill(palette.verified)
                    .frame(width: 7, height: 7)
                    .accessibilityLabel("完全掌握")
            case 2:
                Circle()
                    .fill(palette.accent)
                    .frame(width: 7, height: 7)
                    .accessibilityLabel("已熟悉")
            case 1:
                Circle()
                    .fill(palette.warn)
                    .frame(width: 7, height: 7)
                    .accessibilityLabel("需重温")
            default:
                Circle()
                    .strokeBorder(palette.mutedInk.opacity(0.55), lineWidth: 1.2)
                    .frame(width: 7, height: 7)
                    .accessibilityLabel("新卡片")
            }
        }
    }

    // MARK: - Right Focused 3D Study Stage

    private var detailStagePane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                stageProgressHeader

                HairlineDivider()

                if allCards.isEmpty {
                    loadingStateView
                } else if filteredDeck.isEmpty {
                    emptyDeckCard
                } else if isSessionCompleted {
                    sessionCompletionCard
                } else if let card = currentCard {
                    studyDeckSection(for: card)
                }
            }
            .padding(.horizontal, horizontalSizeClass == .regular ? 32 : 16)
            .padding(.vertical, 24)
            .padding(.bottom, horizontalSizeClass == .regular ? 24 : 72)
            .frame(maxWidth: EditorialMetrics.breakoutMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .atelierCanvas()
    }

    private var stageProgressHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("SENSORY DECK · \(selectedDeck.title)")
                        .font(EditorialFonts.monoNumeral)
                        .foregroundStyle(palette.accent)

                    Text("核心概念间隔记忆卡")
                        .font(EditorialFonts.sectionHeading)
                        .foregroundStyle(palette.ink)
                }

                Spacer(minLength: 8)

                AtelierMasteryRing(
                    progress: allCards.isEmpty ? 0 : Double(masteredTotalCount) / Double(allCards.count),
                    label: "掌握"
                )

                HStack(spacing: 8) {
                    EditorialBadge(
                        "已掌握 \(masteredTotalCount) / \(allCards.count)",
                        tone: masteredTotalCount > 0 ? .verified : .neutral
                    )
                    if horizontalSizeClass == .regular {
                        EditorialBadge(
                            "待复习 \(dueTotalCount)",
                            tone: dueTotalCount > 0 ? .warn : .verified
                        )
                    }
                }
            }

            // Crisp overall mastery progress bar
            GeometryReader { geo in
                let ratio = allCards.isEmpty ? 0 : CGFloat(masteredTotalCount) / CGFloat(allCards.count)
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.linen)
                    Capsule()
                        .fill(palette.verified)
                        .frame(width: geo.size.width * min(1, max(0, ratio)))
                }
            }
            .frame(height: 5)
            .accessibilityLabel("总掌握进度 \(masteredTotalCount) / \(allCards.count)")

            HStack(spacing: 10) {
                Text("当前卡组：\(filteredDeck.isEmpty ? 0 : safeIndex + 1) / \(filteredDeck.count)")
                    .font(EditorialFonts.monoNumeral)
                    .foregroundStyle(palette.secondaryInk)

                Text("· 本轮已评 \(reviewedIdsInSession.count) 张")
                    .font(EditorialFonts.monoNumeral)
                    .foregroundStyle(palette.accent)

                Spacer(minLength: 4)

                if !reviewedIdsInSession.isEmpty || currentIndex > 0 || isSessionCompleted {
                    Button("重新开始") {
                        resetSessionPointer()
                    }
                    .buttonStyle(EditorialGhostButtonStyle(tint: palette.accent))
                }
            }
        }
    }

    // MARK: - Interactive 3D Card Stage

    private func studyDeckSection(for card: FlashcardItem) -> some View {
        VStack(spacing: 18) {
            Group {
                if reduceMotion {
                    ZStack {
                        if isFlipped {
                            cardBackFace(card)
                                .transition(.opacity)
                        } else {
                            cardFrontFace(card)
                                .transition(.opacity)
                        }
                    }
                    .animation(.easeInOut(duration: 0.2), value: isFlipped)
                } else {
                    ZStack {
                        cardFrontFace(card)
                            .modifier(FlashcardFlipModifier(angle: isFlipped ? 180.0 : 0.0, isBack: false))

                        cardBackFace(card)
                            .modifier(FlashcardFlipModifier(angle: isFlipped ? 180.0 : 0.0, isBack: true))
                    }
                    .animation(.spring(response: 0.48, dampingFraction: 0.82), value: isFlipped)
                }
            }
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity, alignment: .center)
            .rotation3DEffect(.degrees(reduceMotion ? 0 : Double(cardTilt.width) / 18), axis: (x: 0, y: 1, z: 0))
            .rotation3DEffect(.degrees(reduceMotion ? 0 : Double(-cardTilt.height) / 22), axis: (x: 1, y: 0, z: 0))
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        cardTilt = value.translation
                    }
                    .onEnded { value in
                        if abs(value.translation.width) > 90 {
                            moveCard(delta: value.translation.width < 0 ? 1 : -1)
                        }
                        if reduceMotion {
                            cardTilt = .zero
                        } else {
                            withAnimation(AtelierMotion.toy) {
                                cardTilt = .zero
                            }
                        }
                    }
            )

            if isFlipped {
                ratingBar(for: card)
                    .frame(maxWidth: 760)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }

            navigationControlBar(for: card)
                .frame(maxWidth: 760)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Card Front Face

    private func cardFrontFace(_ card: FlashcardItem) -> some View {
        let level = store.flashcardMastery[card.id] ?? 0

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 8) {
                EditorialBadge(card.category, tone: .accent)

                Button {
                    store.jumpToChapter(card.chapterId)
                } label: {
                    EditorialBadge(
                        "第 \(String(format: "%02d", card.chapterId)) 章",
                        tone: .neutral,
                        systemImage: "book.closed"
                    )
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("跳转到第 \(card.chapterId) 章精读")

                Spacer(minLength: 6)

                EditorialBadge(masteryLabel(for: level), tone: masteryTone(for: level))
            }

            Text(card.stageLabel)
                .font(EditorialFonts.footnote)
                .foregroundStyle(palette.mutedInk)

            Spacer(minLength: 4)

            Text(card.frontTitle)
                .font(EditorialFonts.chapterTitle)
                .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                .foregroundStyle(palette.ink)
                .multilineTextAlignment(.leading)

            Text(card.frontPrompt)
                .font(EditorialFonts.leadProse)
                .foregroundStyle(palette.secondaryInk)
                .lineSpacing(6)
                .multilineTextAlignment(.leading)

            if let frontCode = card.frontCode?.trimmingCharacters(in: .whitespacesAndNewlines), !frontCode.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    Text(HaskellSyntaxHighlighter.highlight(frontCode, highContrast: palette.isHighContrast))
                        .font(EditorialFonts.codeBody)
                        .lineSpacing(4)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.codeWell, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.white.opacity(palette.isHighContrast ? 0.24 : 0.10), lineWidth: 1)
                )
                .draggable(frontCode)
            }

            Spacer(minLength: 10)

            HairlineDivider()

            HStack {
                Label("轻点卡片或按 Space 查看解析", systemImage: "arrow.triangle.2.circlepath")
                    .font(EditorialFonts.captionProse)
                    .foregroundStyle(palette.accent)
                Spacer()
                Text("正面 · Question")
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(palette.mutedInk)
            }
        }
        .padding(horizontalSizeClass == .regular ? 28 : 20)
        .frame(maxWidth: .infinity, minHeight: 390, alignment: .topLeading)
        .background(palette.folio, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(palette.structuralRule, lineWidth: palette.isHighContrast ? 1.5 : 1)
        )
        .shadow(color: Color.black.opacity(palette.isDark ? 0.28 : 0.07), radius: 14, y: 6)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture {
            AtelierFeedback.tick()
            flipCard()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("概念卡片正面：\(card.frontTitle)。\(card.frontPrompt)")
        .accessibilityHint("轻点或按空格键翻转卡片查看答案与直觉解析")
    }

    // MARK: Card Back Face

    private func cardBackFace(_ card: FlashcardItem) -> some View {
        let level = store.flashcardMastery[card.id] ?? 0
        let trimmedBackCode = card.backCode?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedExpectedOutput = card.expectedOutput?.trimmingCharacters(in: .whitespacesAndNewlines)

        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                EditorialBadge("解析与直觉", tone: .verified, systemImage: "lightbulb")
                EditorialBadge(masteryLabel(for: level), tone: masteryTone(for: level))

                Spacer()

                Button {
                    flipCard()
                } label: {
                    Label("翻回正面", systemImage: "arrow.uturn.backward")
                        .font(EditorialFonts.captionProse)
                        .foregroundStyle(palette.secondaryInk)
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("翻转回卡片正面")
            }

            Text(card.frontTitle)
                .font(EditorialFonts.subheading)
                .foregroundStyle(palette.ink)

            Text(card.backAnswer)
                .font(EditorialFonts.bodyProse)
                .foregroundStyle(palette.ink)
                .lineSpacing(6)
                .textSelection(.enabled)

            if let backCode = trimmedBackCode, !backCode.isEmpty {
                CodePlateView(
                    title: "核心写法与签名",
                    code: backCode,
                    expectedOutput: trimmedExpectedOutput,
                    languageLabel: "Haskell"
                )
            }

            if let expectedOutput = trimmedExpectedOutput, !expectedOutput.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    EditorialBadge("预期输出", tone: .verified, systemImage: "arrow.turn.down.right")

                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(expectedOutput)
                            .font(EditorialFonts.codeInline)
                            .foregroundStyle(palette.ink)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.verifiedTint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(palette.verified.opacity(0.32), lineWidth: 1)
                )
            }

            // Intuition Callout
            HStack(alignment: .top, spacing: 0) {
                Rectangle()
                    .fill(palette.accent)
                    .frame(width: 3)

                VStack(alignment: .leading, spacing: 4) {
                    Text("核心直觉 · Intuition")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(palette.accent)
                    Text(card.intuitionNote)
                        .font(EditorialFonts.captionProse)
                        .foregroundStyle(palette.secondaryInk)
                        .lineSpacing(4)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(palette.accentTint)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .padding(horizontalSizeClass == .regular ? 28 : 20)
        .frame(maxWidth: .infinity, minHeight: 390, alignment: .topLeading)
        .background(palette.folio, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    palette.accent.opacity(palette.isHighContrast ? 0.72 : 0.40),
                    lineWidth: palette.isHighContrast ? 1.5 : 1.2
                )
        )
        .shadow(color: Color.black.opacity(palette.isDark ? 0.28 : 0.07), radius: 14, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("概念卡片背面解析：\(card.backAnswer)。核心直觉：\(card.intuitionNote)")
    }

    // MARK: - Spaced-Repetition Rating Bar (1 / 2 / 3)

    private func ratingBar(for card: FlashcardItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            AtelierDetentWheel(
                detents: [
                    .init(id: 1, title: "再看一次", shortcut: "1"),
                    .init(id: 2, title: "已熟悉", shortcut: "2"),
                    .init(id: 3, title: "完全掌握", shortcut: "3")
                ],
                tintForIndex: { index in
                    switch index {
                    case 0: return palette.warn
                    case 1: return palette.accent
                    default: return palette.verified
                    }
                },
                onCommit: { level in
                    rateCurrentCard(card, level: level)
                }
            )

            HStack(spacing: 10) {
                ratingButton(
                    title: "再看一次",
                    shortcutLabel: "1",
                    key: "1",
                    tint: palette.warn,
                    tintBg: palette.warnTint
                ) {
                    rateCurrentCard(card, level: 1)
                }

                ratingButton(
                    title: "已熟悉",
                    shortcutLabel: "2",
                    key: "2",
                    tint: palette.accent,
                    tintBg: palette.accentTint
                ) {
                    rateCurrentCard(card, level: 2)
                }

                ratingButton(
                    title: "完全掌握",
                    shortcutLabel: "3",
                    key: "3",
                    tint: palette.verified,
                    tintBg: palette.verifiedTint
                ) {
                    rateCurrentCard(card, level: 3)
                }
            }
        }
    }

    private func ratingButton(
        title: String,
        shortcutLabel: String,
        key: KeyEquivalent,
        tint: Color,
        tintBg: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text("\(title) (\(shortcutLabel))")
                .font(EditorialFonts.captionProse)
                .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .frame(minHeight: EditorialMetrics.minTapTarget)
                .background(tintBg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(tint.opacity(palette.isHighContrast ? 0.72 : 0.36), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .keyboardShortcut(key, modifiers: [])
        .accessibilityLabel("\(title)，快捷键 \(shortcutLabel)")
    }

    // MARK: - Navigation & Shortcut Bar

    private func navigationControlBar(for card: FlashcardItem) -> some View {
        HStack(spacing: 12) {
            Button {
                moveCard(delta: -1)
            } label: {
                Label("上一张", systemImage: "chevron.left")
            }
            .buttonStyle(EditorialOutlineButtonStyle(compact: true))
            .disabled(safeIndex <= 0)
            .keyboardShortcut(.leftArrow, modifiers: [])
            .accessibilityLabel("上一张卡片，左方向键")

            Spacer()

            Button {
                flipCard()
            } label: {
                Label(isFlipped ? "翻回正面 (Space)" : "翻转查看答案 (Space)", systemImage: "rectangle.2.swap")
            }
            .buttonStyle(EditorialPrimaryButtonStyle(compact: true))
            .keyboardShortcut(.space, modifiers: [])
            .accessibilityLabel(isFlipped ? "翻转回正面，空格键" : "翻转查看答案，空格键")

            Spacer()

            Button {
                moveCard(delta: 1)
            } label: {
                HStack(spacing: 4) {
                    Text("下一张")
                    Image(systemName: "chevron.right")
                }
            }
            .buttonStyle(EditorialOutlineButtonStyle(compact: true))
            .disabled(safeIndex >= filteredDeck.count - 1)
            .keyboardShortcut(.rightArrow, modifiers: [])
            .accessibilityLabel("下一张卡片，右方向键")
        }
    }

    // MARK: - Session Completion Celebration Card

    private var sessionCompletionCard: some View {
        VStack(spacing: 16) {
            LottieAnimationView(
                name: "chapter_complete_seal",
                loopMode: .playOnce,
                isPlaying: true,
                isDarkTheme: palette.isDark
            )
            .frame(width: 96, height: 96)
            .accessibilityHidden(true)

            Text("完成本轮卡片复习")
                .font(EditorialFonts.chapterTitle)
                .foregroundStyle(palette.ink)

            Text("本轮已评估 \(reviewedIdsInSession.count) 张概念卡片。当前累计完全掌握 \(masteredTotalCount) / \(allCards.count) 张核心概念。")
                .font(EditorialFonts.bodyProse)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)

            HStack(spacing: 12) {
                Button("重新开始本轮") {
                    resetSessionPointer()
                }
                .buttonStyle(EditorialPrimaryButtonStyle())

                if dueTotalCount > 0 && selectedDeck != .due {
                    Button("仅复习待巩固卡片 (\(dueTotalCount))") {
                        selectedDeck = .due
                        resetSessionPointer()
                    }
                    .buttonStyle(EditorialOutlineButtonStyle())
                }
            }
        }
        .padding(32)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
        .background(palette.folio, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(palette.verified.opacity(0.42), lineWidth: 1.2)
        )
    }

    private var emptyDeckCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "rectangle.on.rectangle.angled")
                .font(.largeTitle)
                .foregroundStyle(palette.mutedInk)
            Text("当前卡组筛选条件下暂无卡片")
                .font(EditorialFonts.subheading)
                .foregroundStyle(palette.ink)
            Text("可以切换复习卡组、阶段或分类，浏览全部 \(allCards.count) 张核心概念卡片。")
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
            Button("查看全部 \(allCards.count) 张卡片") {
                selectedDeck = .all
                selectedCategory = "ALL"
                searchQuery = ""
                resetSessionPointer()
            }
            .buttonStyle(EditorialOutlineButtonStyle(compact: true))
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(palette.folio, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 1)
        )
    }

    private var loadingStateView: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(palette.accent)
            Text("正在载入概念卡片…")
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    // MARK: - Actions & Helpers

    private func selectDeck(_ deck: FlashcardDeckSelection) {
        selectedDeck = deck
        resetSessionPointer()
        store.showDirectoryInCompact = false
    }

    private func jumpToCard(at index: Int) {
        guard filteredDeck.indices.contains(index) else { return }
        isSessionCompleted = false
        isFlipped = false
        currentIndex = index
        store.showDirectoryInCompact = false
    }

    private func flipCard() {
        if reduceMotion {
            isFlipped.toggle()
        } else {
            withAnimation(.spring(response: 0.48, dampingFraction: 0.82)) {
                isFlipped.toggle()
            }
        }
    }

    private func moveCard(delta: Int) {
        let target = safeIndex + delta
        guard filteredDeck.indices.contains(target) else { return }
        isFlipped = false
        currentIndex = target
    }

    private func rateCurrentCard(_ card: FlashcardItem, level: Int) {
        let isLastCardInCurrentDeck = safeIndex >= filteredDeck.count - 1
        reviewedIdsInSession.insert(card.id)
        store.setFlashcardMastery(level, for: card.id)

        isFlipped = false

        let updatedDeck = filteredDeck
        if updatedDeck.isEmpty || isLastCardInCurrentDeck {
            isSessionCompleted = true
            store.triggerCelebration("完成本轮卡片复习")
        } else if selectedDeck == .due && level == 3 {
            currentIndex = min(safeIndex, updatedDeck.count - 1)
        } else {
            currentIndex = min(safeIndex + 1, updatedDeck.count - 1)
        }
    }

    private func resetSessionPointer() {
        currentIndex = 0
        isFlipped = false
        reviewedIdsInSession.removeAll()
        isSessionCompleted = false
    }

    private func stageNumber(for card: FlashcardItem) -> Int {
        if card.stageLabel.contains("第一阶段") { return 1 }
        if card.stageLabel.contains("第二阶段") { return 2 }
        if card.stageLabel.contains("第三阶段") { return 3 }
        if card.stageLabel.contains("第四阶段") { return 4 }
        switch card.chapterId {
        case 1...2: return 1
        case 3...6: return 2
        case 7...10: return 3
        default: return 4
        }
    }

    private func stageChapterRangeText(_ stageNum: Int) -> String {
        switch stageNum {
        case 1: return "第 01–02 章"
        case 2: return "第 03–06 章"
        case 3: return "第 07–10 章"
        default: return "第 11–14 章"
        }
    }

    private func masteryLabel(for level: Int) -> String {
        switch level {
        case 1: return "需重温"
        case 2: return "已熟悉"
        case 3: return "完全掌握"
        default: return "新卡片"
        }
    }

    private func masteryTone(for level: Int) -> EditorialBadgeTone {
        switch level {
        case 1: return .warn
        case 2: return .accent
        case 3: return .verified
        default: return .neutral
        }
    }
}
