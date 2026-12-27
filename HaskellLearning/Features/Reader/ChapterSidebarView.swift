import SwiftUI

// MARK: - Sidebar Filter

private enum ChapterSidebarFilter: String, CaseIterable, Identifiable {
    case all
    case bookmarked
    case unread

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "全部"
        case .bookmarked: return "收藏"
        case .unread: return "未读"
        }
    }
}

// MARK: - Stage Group Model

private struct ChapterStageGroup: Identifiable {
    let stage: String
    let stageLabel: String
    let chapters: [Chapter]

    var id: String { stage }
}

// MARK: - Chapter Sidebar View

public struct ChapterSidebarView: View {
    @Binding private var selectedSectionId: String?

    @Environment(AppStateStore.self) private var store
    @Environment(CurriculumRepository.self) private var repository
    @Environment(\.editorialPalette) private var palette
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    @State private var searchText: String = ""
    @State private var activeFilterRaw: String = ChapterSidebarFilter.all.rawValue
    @State private var expandedChapterIds: Set<Int> = []

    public init(selectedSectionId: Binding<String?> = .constant(nil)) {
        self._selectedSectionId = selectedSectionId
    }

    private var activeFilter: ChapterSidebarFilter {
        ChapterSidebarFilter(rawValue: activeFilterRaw) ?? .all
    }

    private var completedCount: Int {
        store.completedChapterIds.count
    }

    private var totalChapters: Int {
        max(repository.chapters.count, 16)
    }

    private var unreadCount: Int {
        max(0, repository.chapters.count - store.completedChapterIds.count)
    }

    private var progressFraction: Double {
        guard totalChapters > 0 else { return 0 }
        return min(1.0, max(0.0, Double(completedCount) / Double(totalChapters)))
    }

    private var filterChipItems: [EditorialFilterChipItem] {
        [
            EditorialFilterChipItem(
                id: ChapterSidebarFilter.all.rawValue,
                label: ChapterSidebarFilter.all.label,
                count: repository.chapters.count
            ),
            EditorialFilterChipItem(
                id: ChapterSidebarFilter.bookmarked.rawValue,
                label: ChapterSidebarFilter.bookmarked.label,
                count: store.bookmarkedChapterIds.count
            ),
            EditorialFilterChipItem(
                id: ChapterSidebarFilter.unread.rawValue,
                label: ChapterSidebarFilter.unread.label,
                count: unreadCount
            )
        ]
    }

    private var filteredChapters: [Chapter] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return repository.chapters.filter { chapter in
            switch activeFilter {
            case .all:
                break
            case .bookmarked:
                guard store.bookmarkedChapterIds.contains(chapter.id) else { return false }
            case .unread:
                guard !store.completedChapterIds.contains(chapter.id) else { return false }
            }

            guard !query.isEmpty else { return true }

            if chapter.title.lowercased().contains(query) ||
                chapter.subtitle.lowercased().contains(query) ||
                chapter.lyahTitle.lowercased().contains(query) ||
                chapter.partNumber.lowercased().contains(query) ||
                chapter.formattedNumber.contains(query) ||
                chapter.stageLabel.lowercased().contains(query) {
                return true
            }

            return chapter.sections.contains { section in
                section.heading.lowercased().contains(query)
            }
        }
    }

    private var groupedStages: [ChapterStageGroup] {
        var order: [String] = []
        var labels: [String: String] = [:]
        var buckets: [String: [Chapter]] = [:]

        for chapter in filteredChapters {
            if buckets[chapter.stage] == nil {
                order.append(chapter.stage)
                labels[chapter.stage] = chapter.stageLabel
                buckets[chapter.stage] = []
            }
            buckets[chapter.stage, default: []].append(chapter)
        }

        return order.map { stage in
            ChapterStageGroup(
                stage: stage,
                stageLabel: labels[stage] ?? stage,
                chapters: buckets[stage] ?? []
            )
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Unified Editorial Directory Header
            EditorialDirectoryHeader(
                kicker: "MONOGRAPH · \(totalChapters) 章",
                title: "精读目录",
                countText: "\(completedCount)/\(totalChapters)",
                searchText: $searchText,
                searchPlaceholder: "搜索章节、小节或主题…"
            )

            // Hairline reading completion progress strip
            readingProgressStrip

            // Unified Filter Chip Bar (全部 / 收藏 / 未读)
            EditorialFilterChipBar(
                items: filterChipItems,
                selection: $activeFilterRaw,
                horizontalPadding: 14
            )

            HairlineDivider()

            if !repository.isCoreLoaded && repository.chapters.isEmpty {
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(palette.accent)
                    Text("正在载入 \(totalChapters) 章精读目录…")
                        .font(EditorialFonts.captionProse)
                        .foregroundStyle(palette.secondaryInk)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.folio)
            } else if groupedStages.isEmpty {
                emptySearchState
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(groupedStages) { group in
                            stageSection(group)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 12)
                    .padding(.bottom, 28)
                }
                .background(palette.folio)
            }
        }
        .background(palette.folio)
        .onAppear {
            expandedChapterIds.insert(store.activeChapterId)
        }
        .onChange(of: store.activeChapterId) { _, newChapterId in
            expandedChapterIds.insert(newChapterId)
        }
    }

    // MARK: - Reading Progress Strip

    private var readingProgressStrip: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(palette.hairline.opacity(0.65))
                Rectangle()
                    .fill(palette.verified)
                    .frame(width: max(0, geo.size.width * CGFloat(progressFraction)))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.24), value: progressFraction)
            }
        }
        .frame(height: 2.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("精读总进度")
        .accessibilityValue("已完成 \(completedCount) 章，共 \(totalChapters) 章")
    }

    // MARK: - Stage Section

    private func stageSection(_ group: ChapterStageGroup) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(group.stageLabel)
                    .font(EditorialFonts.monoBadge)
                    .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                    .foregroundStyle(palette.mutedInk)
                    .lineLimit(1)

                Rectangle()
                    .fill(palette.hairline)
                    .frame(height: 1)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 3)
            .accessibilityAddTraits(.isHeader)

            ForEach(group.chapters) { chapter in
                chapterRowBlock(chapter)
            }
        }
    }

    // MARK: - Unified Chapter Directory Row + Expandable Section Anchors

    private func chapterRowBlock(_ chapter: Chapter) -> some View {
        let isActive = store.activeChapterId == chapter.id
        let isCompleted = store.completedChapterIds.contains(chapter.id)
        let isBookmarked = store.bookmarkedChapterIds.contains(chapter.id)
        let isExpanded = isActive && expandedChapterIds.contains(chapter.id)

        let subtitleText: String = {
            var parts = ["\(chapter.readingMinutes) 分钟", "\(chapter.sections.count) 节"]
            if isCompleted {
                parts.append("已精读")
            }
            return parts.joined(separator: " · ")
        }()

        return VStack(alignment: .leading, spacing: 3) {
            EditorialDirectoryRow(
                indexBadge: chapter.formattedNumber,
                title: chapter.title,
                subtitle: subtitleText,
                isSelected: isActive,
                action: {
                    selectChapter(chapter)
                }
            ) {
                HStack(spacing: 6) {
                    if isBookmarked {
                        Image(systemName: "bookmark.fill")
                            .font(.caption2)
                            .foregroundStyle(palette.accent)
                            .accessibilityHidden(true)
                    }

                    // 6pt Sage completion dot
                    if isCompleted {
                        Circle()
                            .fill(palette.verified)
                            .frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                    } else {
                        Circle()
                            .strokeBorder(palette.hairline, lineWidth: 1)
                            .frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                    }

                    if isActive && !chapter.sections.isEmpty {
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(palette.accent)
                            .frame(width: 14)
                            .accessibilityHidden(true)
                    }
                }
            }
            .contextMenu {
                Button {
                    store.toggleChapterCompleted(chapter.id, chapterTitle: chapter.title)
                } label: {
                    Label(
                        isCompleted ? "取消已读标记" : "标记本章已读",
                        systemImage: isCompleted ? "xmark.circle" : "checkmark.circle"
                    )
                }

                Button {
                    store.toggleChapterBookmarked(chapter.id)
                } label: {
                    Label(
                        isBookmarked ? "取消收藏" : "收藏本章",
                        systemImage: isBookmarked ? "bookmark.slash" : "bookmark"
                    )
                }

                Divider()

                Button {
                    openWindow(id: "chapter-window", value: chapter.id)
                } label: {
                    Label("在新窗口打开", systemImage: "macwindow.badge.plus")
                }
            }
            .accessibilityHint("轻点阅读本章或展开小节目录，长按或右键打开章节操作菜单")

            // Expandable in-chapter section anchors when active
            if isExpanded && !chapter.sections.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(chapter.sections.enumerated()), id: \.element.id) { index, section in
                        let isSectionSelected = selectedSectionId == section.id
                        Button {
                            store.activeChapterId = chapter.id
                            store.activeMode = .reader
                            selectedSectionId = section.id
                            store.showDirectoryInCompact = false
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(String(format: "%02d", index + 1))
                                    .font(EditorialFonts.monoBadge)
                                    .foregroundStyle(isSectionSelected ? palette.accent : palette.mutedInk)
                                    .frame(width: 18, alignment: .trailing)

                                Text(section.heading)
                                    .font(EditorialFonts.footnote)
                                    .fontWeight(isSectionSelected ? .semibold : .regular)
                                    .foregroundStyle(isSectionSelected ? palette.accent : palette.secondaryInk)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)

                                Spacer(minLength: 4)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                                    .fill(isSectionSelected ? palette.accentTint : Color.clear)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .hoverEffect(.highlight)
                        .accessibilityLabel("第 \(index + 1) 节：\(section.heading)")
                        .accessibilityHint("轻点跳转至正文对应小节")
                        .accessibilityAddTraits(isSectionSelected ? [.isButton, .isSelected] : [.isButton])
                    }
                }
                .padding(.leading, 22)
                .padding(.vertical, 4)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(palette.hairline)
                        .frame(width: 1)
                        .padding(.leading, 16)
                        .padding(.vertical, 6)
                        .accessibilityHidden(true)
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    // MARK: - Empty Search State

    private var emptySearchState: some View {
        VStack(spacing: 10) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.title2)
                .foregroundStyle(palette.mutedInk)
            Text("未找到匹配章节")
                .font(EditorialFonts.cardTitle)
                .foregroundStyle(palette.ink)
            Text("尝试清除筛选或搜索其他关键词")
                .font(EditorialFonts.footnote)
                .foregroundStyle(palette.secondaryInk)

            Button("重置筛选") {
                searchText = ""
                activeFilterRaw = ChapterSidebarFilter.all.rawValue
            }
            .buttonStyle(EditorialOutlineButtonStyle(compact: true))
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
        .background(palette.folio)
    }

    // MARK: - Actions

    private func selectChapter(_ chapter: Chapter) {
        let changingChapter = store.activeChapterId != chapter.id
        store.activeChapterId = chapter.id
        store.activeMode = .reader
        if changingChapter {
            selectedSectionId = nil
            store.showDirectoryInCompact = false
            if reduceMotion {
                expandedChapterIds.insert(chapter.id)
            } else {
                withAnimation(.easeOut(duration: 0.2)) {
                    expandedChapterIds.insert(chapter.id)
                }
            }
        } else {
            toggleExpanded(chapter.id)
        }
    }

    private func toggleExpanded(_ chapterId: Int) {
        let update = {
            if expandedChapterIds.contains(chapterId) {
                expandedChapterIds.remove(chapterId)
            } else {
                expandedChapterIds.insert(chapterId)
            }
        }
        if reduceMotion {
            update()
        } else {
            withAnimation(.easeOut(duration: 0.18)) {
                update()
            }
        }
    }
}
