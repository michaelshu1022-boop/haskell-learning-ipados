import AVFoundation
import AVKit
import SwiftUI

// MARK: - Reduction Lab Studio View

/// Unified iPadOS 17.0+ Editorial Studio for Equational Reduction & Motion Cinema.
///
/// Architectural guarantees:
/// - Shares the exact `EditorialDirectoryLayout` / `EditorialDirectoryHeader` /
///   `EditorialFilterChipBar` / `EditorialDirectoryRow` language across the entire app.
/// - Zero background/looping title-bar Lottie animations.
/// - Paired scenario Lottie plates start on a static representative frame (`autoPlay: false`)
///   so scrolling stays locked at 120fps ProMotion.
/// - Motion Cinema renders ONLY the single selected Lottie animation or single managed
///   `AVPlayer` at a time, releasing playback resources cleanly on switch and `.onDisappear`.
public struct ReductionLabView: View {
    private enum DirectoryTab: String, CaseIterable, Identifiable {
        case scenarios
        case cinema

        var id: String { rawValue }
    }

    @Environment(AppStateStore.self) private var store
    @Environment(CurriculumRepository.self) private var repository
    @Environment(\.editorialPalette) private var palette
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    @State private var activeTabId: String = DirectoryTab.scenarios.rawValue
    @State private var searchQuery: String = ""
    @State private var selectedCinemaItemId: String? = nil

    // Single managed AVPlayer for the active Manim film (strictly 0 or 1 live player)
    @State private var activePlayer: AVPlayer? = nil
    @State private var activePlayerItemId: String? = nil
    @State private var activeVideoMissing: Bool = false

    public init() {}

    // MARK: - Derived Data

    private var activeTab: DirectoryTab {
        DirectoryTab(rawValue: activeTabId) ?? .scenarios
    }

    private var scenarios: [ReductionScenario] {
        repository.reductionScenarios
    }

    private var cinemaItems: [AnimationManifestItem] {
        repository.animationsManifest
    }

    private var trimmedSearch: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredScenarios: [ReductionScenario] {
        guard !trimmedSearch.isEmpty else { return scenarios }
        return scenarios.filter { item in
            item.num.lowercased().contains(trimmedSearch)
                || item.title.lowercased().contains(trimmedSearch)
                || item.shortTitle.lowercased().contains(trimmedSearch)
                || item.enTitle.lowercased().contains(trimmedSearch)
                || item.tagline.lowercased().contains(trimmedSearch)
                || item.relatedChapterLabel.lowercased().contains(trimmedSearch)
                || item.variants.contains { v in
                    v.label.lowercased().contains(trimmedSearch)
                        || v.expression.lowercased().contains(trimmedSearch)
                }
        }
    }

    private var filteredCinemaEntries: [(index: Int, item: AnimationManifestItem)] {
        let indexed = Array(cinemaItems.enumerated()).map { (index: $0.offset + 1, item: $0.element) }
        guard !trimmedSearch.isEmpty else { return indexed }
        return indexed.filter { entry in
            let item = entry.item
            return item.title.lowercased().contains(trimmedSearch)
                || item.subtitle.lowercased().contains(trimmedSearch)
                || item.description.lowercased().contains(trimmedSearch)
                || item.kind.lowercased().contains(trimmedSearch)
                || (item.isVideo && "manim".contains(trimmedSearch))
                || item.concepts.contains { $0.lowercased().contains(trimmedSearch) }
        }
    }

    private var activeScenario: ReductionScenario? {
        if let selectedId = store.selectedReductionId,
           let matched = repository.reductionScenario(id: selectedId) {
            return matched
        }
        return scenarios.first
    }

    private var activeCinemaItem: AnimationManifestItem? {
        if let selectedCinemaItemId,
           let matched = repository.animation(id: selectedCinemaItemId) {
            return matched
        }
        return cinemaItems.first
    }

    private var directoryFilterChips: [EditorialFilterChipItem] {
        [
            EditorialFilterChipItem(
                id: DirectoryTab.scenarios.rawValue,
                label: "归约场景 (\(scenarios.count))"
            ),
            EditorialFilterChipItem(
                id: DirectoryTab.cinema.rawValue,
                label: "数学动效 (\(cinemaItems.count))"
            )
        ]
    }

    private var directoryCountBadgeText: String {
        switch activeTab {
        case .scenarios:
            return trimmedSearch.isEmpty
                ? "\(scenarios.count) 组"
                : "\(filteredScenarios.count) / \(scenarios.count)"
        case .cinema:
            return trimmedSearch.isEmpty
                ? "\(cinemaItems.count) 部"
                : "\(filteredCinemaEntries.count) / \(cinemaItems.count)"
        }
    }

    // MARK: - Body

    public var body: some View {
        EditorialDirectoryLayout(directoryTitle: "归约与动效目录") {
            unifiedDirectoryColumn
        } detail: {
            focusedRightStage
        }
        .onAppear {
            if store.selectedReductionId == nil, let first = scenarios.first {
                store.selectedReductionId = first.id
            }
            if selectedCinemaItemId == nil, let firstCinema = cinemaItems.first {
                selectedCinemaItemId = firstCinema.id
            }
            syncActivePlayer()
        }
        .onDisappear {
            releaseActivePlayer()
        }
        .onChange(of: selectedCinemaItemId) { _, _ in
            syncActivePlayer()
        }
        .onChange(of: activeTabId) { _, newValue in
            if newValue == DirectoryTab.cinema.rawValue {
                if selectedCinemaItemId == nil, let first = cinemaItems.first {
                    selectedCinemaItemId = first.id
                }
                syncActivePlayer()
            } else {
                releaseActivePlayer()
            }
        }
        .onChange(of: store.selectedReductionId) { _, newId in
            if newId != nil, activeTab != .scenarios {
                activeTabId = DirectoryTab.scenarios.rawValue
            }
        }
        .onChange(of: repository.reductionScenarios.count) { _, _ in
            if store.selectedReductionId == nil, let first = scenarios.first {
                store.selectedReductionId = first.id
            }
        }
        .onChange(of: repository.animationsManifest.count) { _, _ in
            if selectedCinemaItemId == nil, let first = cinemaItems.first {
                selectedCinemaItemId = first.id
            }
            syncActivePlayer()
        }
    }

    // MARK: - Unified Left Directory

    private var unifiedDirectoryColumn: some View {
        VStack(spacing: 0) {
            EditorialDirectoryHeader(
                kicker: "EQUATIONAL REDUCTION · \(max(scenarios.count, 12)) 场景",
                title: "归约步进",
                countText: directoryCountBadgeText,
                searchText: $searchQuery,
                searchPlaceholder: activeTab == .scenarios
                    ? "搜索 12 组归约场景…"
                    : "搜索 Lottie / Manim 动效…"
            )

            EditorialFilterChipBar(
                items: directoryFilterChips,
                selection: $activeTabId
            )
            .overlay(alignment: .bottom) {
                HairlineDivider()
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    switch activeTab {
                    case .scenarios:
                        scenarioDirectoryList
                    case .cinema:
                        cinemaDirectoryList
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
            }
        }
    }

    @ViewBuilder
    private var scenarioDirectoryList: some View {
        if scenarios.isEmpty {
            directoryEmptyHint(
                icon: "arrow.triangle.branch",
                title: "正在载入归约场景",
                detail: "12 组等式归约与惰性求值模型即将就绪。"
            )
        } else if filteredScenarios.isEmpty {
            directoryEmptyHint(
                icon: "magnifyingglass",
                title: "无匹配归约场景",
                detail: "试试搜索 fold、monad、thunk、lens 或清空关键词。"
            )
        } else {
            ForEach(filteredScenarios) { item in
                let isSelected = activeScenario?.id == item.id
                EditorialDirectoryRow(
                    indexBadge: item.num,
                    title: item.shortTitle,
                    subtitle: item.enTitle,
                    isSelected: isSelected,
                    action: {
                        selectScenario(item)
                    }
                ) {
                    Text("\(item.variants.count) 变体")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(isSelected ? palette.accent : palette.mutedInk)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? palette.folio : palette.linen)
                        )
                }
            }
        }
    }

    @ViewBuilder
    private var cinemaDirectoryList: some View {
        if cinemaItems.isEmpty {
            directoryEmptyHint(
                icon: "film.stack",
                title: "正在载入数学动效清单",
                detail: "8 组交互式 Lottie 矢量与 3 部 Manim 短片即将就绪。"
            )
        } else if filteredCinemaEntries.isEmpty {
            directoryEmptyHint(
                icon: "magnifyingglass",
                title: "无匹配动效作品",
                detail: "试试搜索 Lottie、Manim、Fold、Zipper 或 Monad。"
            )
        } else {
            ForEach(filteredCinemaEntries, id: \.item.id) { entry in
                let item = entry.item
                let isSelected = activeCinemaItem?.id == item.id

                EditorialDirectoryRow(
                    indexBadge: String(format: "%02d", entry.index),
                    title: item.title,
                    subtitle: item.subtitle,
                    isSelected: isSelected,
                    action: {
                        selectCinemaItem(item)
                    }
                ) {
                    cinemaKindBadge(isVideo: item.isVideo)
                }
            }
        }
    }

    private func cinemaKindBadge(isVideo: Bool) -> some View {
        let label = isVideo ? "Manim" : "Lottie"
        let fg = isVideo ? palette.warn : palette.accent
        let bg = isVideo ? palette.warnTint : palette.accentTint

        return Text(label)
            .font(EditorialFonts.monoBadge)
            .foregroundStyle(fg)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule(style: .continuous).fill(bg))
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(fg.opacity(palette.isHighContrast ? 0.65 : 0.28), lineWidth: 0.75)
            )
    }

    private func directoryEmptyHint(icon: String, title: String, detail: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(palette.mutedInk)
            Text(title)
                .font(EditorialFonts.captionProse)
                .fontWeight(.semibold)
                .foregroundStyle(palette.ink)
            Text(detail)
                .font(EditorialFonts.footnote)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14)
        .padding(.vertical, 28)
    }

    // MARK: - Focused Right Stage

    @ViewBuilder
    private var focusedRightStage: some View {
        switch activeTab {
        case .scenarios:
            scenarioStageView
        case .cinema:
            cinemaStageView
        }
    }

    // MARK: - Stage A: Equational Reduction Scenario

    private var scenarioStageView: some View {
        ScrollView {
            if let scenario = activeScenario {
                VStack(alignment: .leading, spacing: 22) {
                    scenarioEditorialHeader(scenario)

                    ReductionStepperView(scenario: scenario, compact: false)

                    pairedLottieSection(for: scenario)

                    relatedChapterFolioCard(for: scenario)
                }
                .frame(maxWidth: EditorialMetrics.breakoutMaxWidth, alignment: .leading)
                .padding(.horizontal, horizontalSizeClass == .regular ? 28 : 16)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, alignment: .center)
            } else {
                emptyStagePlaceholder(
                    icon: "arrow.triangle.branch",
                    title: "正在载入等式归约实验台",
                    detail: "12 组 Call-by-Need、Fold、Monad、Functor 融合与 Lens 归约场景即将准备就绪。"
                )
            }
        }
    }

    private func scenarioEditorialHeader(_ scenario: ReductionScenario) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 10) {
                    scenarioEyebrowStrip(scenario)
                    Spacer(minLength: 10)
                    jumpToChapterButton(
                        chapterId: scenario.relatedChapterId,
                        label: "第 \(String(format: "%02d", scenario.relatedChapterId)) 章精读"
                    )
                }

                VStack(alignment: .leading, spacing: 8) {
                    scenarioEyebrowStrip(scenario)
                    jumpToChapterButton(
                        chapterId: scenario.relatedChapterId,
                        label: "第 \(String(format: "%02d", scenario.relatedChapterId)) 章 · \(scenario.relatedChapterLabel)"
                    )
                }
            }

            Text(scenario.title)
                .font(EditorialFonts.chapterTitle)
                .foregroundStyle(palette.ink)

            Text(scenario.tagline)
                .font(EditorialFonts.bodyProse)
                .foregroundStyle(palette.secondaryInk)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)

            HairlineDivider()
                .padding(.top, 2)
        }
    }

    private func scenarioEyebrowStrip(_ scenario: ReductionScenario) -> some View {
        HStack(spacing: 8) {
            EditorialBadge("场景 \(scenario.num)", tone: .accent, systemImage: "arrow.triangle.branch")
            Text(scenario.enTitle)
                .font(EditorialFonts.codeCaption)
                .foregroundStyle(palette.mutedInk)
                .lineLimit(1)
        }
    }

    private func jumpToChapterButton(chapterId: Int, label: String) -> some View {
        Button {
            store.jumpToChapter(chapterId)
        } label: {
            Label(label, systemImage: "book.closed")
        }
        .buttonStyle(EditorialOutlineButtonStyle(compact: true, tint: palette.accent))
        .accessibilityLabel("跳转至第 \(chapterId) 章精读")
    }

    private func pairedLottieSection(for scenario: ReductionScenario) -> some View {
        let spec = companionAnimationSpec(for: scenario)

        return VStack(alignment: .leading, spacing: 12) {
            EditorialSectionHeader(
                eyebrow: "COMPANION MOTION PLATE",
                title: "配套交互矢量图板",
                subtitle: "默认展示关键静帧以锁定 120fps 顺滑滚动，轻点图板或播放按钮即可逐帧观察求值结构。"
            ) {
                Button {
                    openInCinema(resourceName: spec.resourceName)
                } label: {
                    Label("在动效厅独览", systemImage: "film.stack")
                }
                .buttonStyle(EditorialGhostButtonStyle(tint: palette.accent))
                .accessibilityLabel("在数学动效放映厅中全屏聚焦观看 \(spec.title)")
            }

            LottieInteractivePlateView(
                name: spec.resourceName,
                title: spec.title,
                subtitle: spec.subtitle,
                concepts: spec.concepts,
                isDarkTheme: palette.isDark,
                autoPlay: false
            )
        }
    }

    private func relatedChapterFolioCard(for scenario: ReductionScenario) -> some View {
        let chapter = repository.chapter(id: scenario.relatedChapterId)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                EditorialBadge(
                    "关联精读 · 第 \(String(format: "%02d", scenario.relatedChapterId)) 章",
                    tone: .accent,
                    systemImage: "book.closed"
                )
                Spacer(minLength: 8)
                Button {
                    store.jumpToChapter(scenario.relatedChapterId)
                } label: {
                    Label("前往精读", systemImage: "arrow.right")
                }
                .buttonStyle(EditorialGhostButtonStyle(tint: palette.accent))
                .accessibilityLabel("前往第 \(scenario.relatedChapterId) 章精读")
            }

            Text(scenario.relatedChapterLabel)
                .font(EditorialFonts.cardTitle)
                .foregroundStyle(palette.ink)

            if let chapter {
                Text(chapter.summary)
                    .font(EditorialFonts.captionProse)
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            palette.folio,
            in: RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.5 : 1)
        )
    }

    // MARK: - Stage B: Single-Item Museum Motion Cinema

    private var cinemaStageView: some View {
        ScrollView {
            if let item = activeCinemaItem {
                VStack(alignment: .leading, spacing: 22) {
                    cinemaEditorialHeader(item)

                    if item.isLottie {
                        LottieInteractivePlateView(
                            name: item.resourceName,
                            title: item.title,
                            subtitle: item.subtitle,
                            concepts: item.concepts,
                            isDarkTheme: palette.isDark,
                            autoPlay: true
                        )
                    } else {
                        manimCinemaStageCard(item)
                    }

                    cinemaDescriptionAndLinksCard(item)

                    cinemaSequenceFooter(currentItem: item)
                }
                .frame(maxWidth: EditorialMetrics.breakoutMaxWidth, alignment: .leading)
                .padding(.horizontal, horizontalSizeClass == .regular ? 28 : 16)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, alignment: .center)
            } else {
                emptyStagePlaceholder(
                    icon: "film.stack",
                    title: "正在载入数学动效放映厅",
                    detail: "请从左侧目录选择任意 Lottie 交互矢量或 Manim 高清短片。"
                )
            }
        }
    }

    private func cinemaEditorialHeader(_ item: AnimationManifestItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 8) {
                    cinemaHeaderBadges(item)
                    Spacer(minLength: 8)
                    if let chapterId = item.relatedChapterId {
                        jumpToChapterButton(
                            chapterId: chapterId,
                            label: "第 \(String(format: "%02d", chapterId)) 章精读"
                        )
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    cinemaHeaderBadges(item)
                    if let chapterId = item.relatedChapterId {
                        jumpToChapterButton(
                            chapterId: chapterId,
                            label: "第 \(String(format: "%02d", chapterId)) 章精读"
                        )
                    }
                }
            }

            Text(item.title)
                .font(EditorialFonts.chapterTitle)
                .foregroundStyle(palette.ink)

            Text(item.subtitle)
                .font(EditorialFonts.codeInline)
                .foregroundStyle(palette.secondaryInk)

            HairlineDivider()
                .padding(.top, 2)
        }
    }

    private func cinemaHeaderBadges(_ item: AnimationManifestItem) -> some View {
        HStack(spacing: 8) {
            EditorialBadge(
                item.isVideo ? "MANIM HD FILM" : "PROMOTION LOTTIE",
                tone: item.isVideo ? .warn : .accent,
                systemImage: item.isVideo ? "film" : "sparkles"
            )
            EditorialBadge(
                item.durationLabel,
                tone: .neutral,
                systemImage: "clock"
            )
        }
    }

    private func manimCinemaStageCard(_ item: AnimationManifestItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Group {
                if let player = activePlayer, activePlayerItemId == item.id {
                    VideoPlayer(player: player)
                        .id(item.id)
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(palette.hairline, lineWidth: 1)
                        )
                        .accessibilityLabel("\(item.title) Manim 数学高清短片播放器")
                } else if activeVideoMissing {
                    missingVideoPlaceholder(for: item)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(palette.codeWell)
                            .aspectRatio(16.0 / 9.0, contentMode: .fit)
                        ProgressView()
                            .tint(palette.codeAccent)
                    }
                }
            }

            HStack(spacing: 10) {
                if let player = activePlayer, activePlayerItemId == item.id {
                    Button {
                        player.seek(to: .zero)
                        player.play()
                    } label: {
                        Label("从头播放", systemImage: "gobackward")
                    }
                    .buttonStyle(EditorialPrimaryButtonStyle(compact: true))
                    .accessibilityLabel("从头重新播放 \(item.title)")

                    Button {
                        player.pause()
                    } label: {
                        Label("暂停", systemImage: "pause.fill")
                    }
                    .buttonStyle(EditorialOutlineButtonStyle(compact: true))
                    .accessibilityLabel("暂停播放 \(item.title)")
                }

                Spacer(minLength: 6)

                Text("支持全屏与画中画 · AVKit 原生硬解")
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(palette.mutedInk)
            }
        }
        .padding(18)
        .background(palette.folio, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.5 : 1)
        )
    }

    private func missingVideoPlaceholder(for item: AnimationManifestItem) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "film.slash")
                .font(.title2)
                .foregroundStyle(palette.codeMuted)
            Text("未找到内嵌视频片段：\(item.resourceName).mp4")
                .font(EditorialFonts.codeCaption)
                .foregroundStyle(palette.codeInk)
            Text("请确认 Resources/Media 目录已随应用打包。")
                .font(EditorialFonts.footnote)
                .foregroundStyle(palette.codeMuted)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .background(palette.codeWell, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("视频片段 \(item.resourceName) 暂不可用")
    }

    private func cinemaDescriptionAndLinksCard(_ item: AnimationManifestItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("策展导览")
                .font(EditorialFonts.monoBadge)
                .foregroundStyle(palette.accent)
                .textCase(.uppercase)

            Text(item.description)
                .font(EditorialFonts.bodyProse)
                .foregroundStyle(palette.secondaryInk)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)

            if !item.concepts.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(item.concepts, id: \.self) { concept in
                            EditorialBadge(concept, tone: .neutral)
                        }
                    }
                }
            }

            if let chapterId = item.relatedChapterId, let chapter = repository.chapter(id: chapterId) {
                HairlineDivider()

                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("关联章节 · 第 \(chapter.formattedNumber) 章 \(chapter.title)")
                            .font(EditorialFonts.cardTitle)
                            .foregroundStyle(palette.ink)
                        Text(chapter.summary)
                            .font(EditorialFonts.captionProse)
                            .foregroundStyle(palette.secondaryInk)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 8)

                    Button {
                        store.jumpToChapter(chapterId)
                    } label: {
                        Label("前往精读", systemImage: "arrow.right")
                    }
                    .buttonStyle(EditorialOutlineButtonStyle(compact: true, tint: palette.accent))
                    .accessibilityLabel("前往第 \(chapterId) 章精读")
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            palette.folio,
            in: RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius + 2, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius + 2, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.5 : 1)
        )
    }

    private func cinemaSequenceFooter(currentItem: AnimationManifestItem) -> some View {
        let index = cinemaItems.firstIndex(where: { $0.id == currentItem.id })
        let prevItem: AnimationManifestItem? = index.flatMap { $0 > 0 ? cinemaItems[$0 - 1] : nil }
        let nextItem: AnimationManifestItem? = index.flatMap {
            $0 + 1 < cinemaItems.count ? cinemaItems[$0 + 1] : nil
        }

        return HStack(spacing: 12) {
            if let prevItem {
                Button {
                    selectCinemaItem(prevItem)
                } label: {
                    Label("上一部：\(prevItem.title)", systemImage: "chevron.left")
                        .lineLimit(1)
                }
                .buttonStyle(EditorialOutlineButtonStyle(compact: true))
            }

            Spacer(minLength: 8)

            if let nextItem {
                Button {
                    selectCinemaItem(nextItem)
                } label: {
                    HStack(spacing: 6) {
                        Text("下一部：\(nextItem.title)")
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                    }
                }
                .buttonStyle(EditorialOutlineButtonStyle(compact: true, tint: palette.accent))
            }
        }
    }

    // MARK: - Helpers & Single AVPlayer Lifecycle

    private func selectScenario(_ scenario: ReductionScenario) {
        if reduceMotion {
            store.selectedReductionId = scenario.id
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                store.selectedReductionId = scenario.id
            }
        }
        store.showDirectoryInCompact = false
    }

    private func selectCinemaItem(_ item: AnimationManifestItem) {
        if reduceMotion {
            selectedCinemaItemId = item.id
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                selectedCinemaItemId = item.id
            }
        }
        store.showDirectoryInCompact = false
    }

    private func openInCinema(resourceName: String) {
        if let matched = cinemaItems.first(where: { $0.isLottie && $0.resourceName == resourceName }) {
            selectedCinemaItemId = matched.id
        }
        if reduceMotion {
            activeTabId = DirectoryTab.cinema.rawValue
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                activeTabId = DirectoryTab.cinema.rawValue
            }
        }
    }

    private func syncActivePlayer() {
        guard activeTab == .cinema, let item = activeCinemaItem, item.isVideo else {
            releaseActivePlayer()
            return
        }

        if activePlayerItemId == item.id, activePlayer != nil {
            return
        }

        releaseActivePlayer()

        let resolvedURL = repository.mediaURL(for: item.resourceName, withExtension: "mp4")
            ?? Bundle.main.url(forResource: item.resourceName, withExtension: "mp4", subdirectory: "Media")
            ?? Bundle.main.url(forResource: item.resourceName, withExtension: "mp4", subdirectory: "Resources/Media")
            ?? Bundle.main.url(forResource: item.resourceName, withExtension: "mp4")

        if let url = resolvedURL {
            activePlayer = AVPlayer(url: url)
            activePlayerItemId = item.id
            activeVideoMissing = false
        } else {
            activeVideoMissing = true
            activePlayerItemId = item.id
        }
    }

    private func releaseActivePlayer() {
        activePlayer?.pause()
        activePlayer?.replaceCurrentItem(with: nil)
        activePlayer = nil
        activePlayerItemId = nil
        activeVideoMissing = false
    }

    private func companionAnimationSpec(for scenario: ReductionScenario) -> CompanionLottieSpec {
        let resourceName: String
        switch scenario.id {
        case "lazy-sharing":
            resourceName = "lazy_thunk_sharing"
        case "fold-comparison":
            resourceName = "fold_reduction_flow"
        case "monad-desugar", "applicative-validation", "writer-monad-logging", "reader-env-injection":
            resourceName = "functor_applicative_monad"
        case "state-monad-threading":
            resourceName = "state_monad_threading"
        case "functor-fusion":
            resourceName = "functor_fusion_pipeline"
        case "adt-zipper", "lens-focus-update":
            resourceName = "zipper_tree_focus"
        case "currying-compose", "infinite-fibs":
            resourceName = "typeclass_constellation"
        default:
            resourceName = "typeclass_constellation"
        }

        if let manifestItem = cinemaItems.first(where: { $0.isLottie && $0.resourceName == resourceName }) {
            return CompanionLottieSpec(
                resourceName: manifestItem.resourceName,
                title: manifestItem.title,
                subtitle: manifestItem.subtitle,
                concepts: manifestItem.concepts
            )
        }

        return CompanionLottieSpec(
            resourceName: resourceName,
            title: scenario.title,
            subtitle: scenario.enTitle,
            concepts: [scenario.shortTitle]
        )
    }

    private func emptyStagePlaceholder(icon: String, title: String, detail: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.largeTitle)
                .foregroundStyle(palette.mutedInk)
            Text(title)
                .font(EditorialFonts.subheading)
                .foregroundStyle(palette.ink)
            Text(detail)
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(44)
    }
}

private struct CompanionLottieSpec {
    let resourceName: String
    let title: String
    let subtitle: String
    let concepts: [String]
}
