import SwiftUI
import UIKit

// MARK: - Patterns Cheatsheet View (V2 Unified Editorial Studio)

public struct PatternsCheatsheetView: View {
    @Environment(AppStateStore.self) private var store
    @Environment(CurriculumRepository.self) private var repository
    @Environment(\.editorialPalette) private var palette
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    @State private var searchQuery: String = ""
    @State private var selectedCategory: String = "ALL"
    @State private var activePatternId: String? = nil

    public init() {}

    private var allPatterns: [FPPatternItem] {
        repository.fpPatterns
    }

    private var categories: [String] {
        var seen: Set<String> = []
        var ordered: [String] = []
        for item in allPatterns {
            if seen.insert(item.category).inserted {
                ordered.append(item.category)
            }
        }
        return ordered
    }

    private var categoryChipItems: [EditorialFilterChipItem] {
        var items: [EditorialFilterChipItem] = [
            EditorialFilterChipItem(id: "ALL", label: "全部", count: allPatterns.count)
        ]
        for category in categories {
            let count = allPatterns.filter { $0.category == category }.count
            items.append(EditorialFilterChipItem(id: category, label: category, count: count))
        }
        return items
    }

    private var normalizedSearch: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredPatterns: [FPPatternItem] {
        allPatterns.filter { item in
            if selectedCategory != "ALL" && item.category != selectedCategory {
                return false
            }
            guard !normalizedSearch.isEmpty else { return true }
            let haystack = "\(item.num) \(item.title) \(item.enTitle) \(item.category) \(item.difficulty) \(item.summary)".lowercased()
            return haystack.contains(normalizedSearch)
        }
    }

    private var activePattern: FPPatternItem? {
        if let activePatternId,
           let matched = filteredPatterns.first(where: { $0.id == activePatternId }) {
            return matched
        }
        if let activePatternId,
           let matched = allPatterns.first(where: { $0.id == activePatternId }) {
            return matched
        }
        return filteredPatterns.first ?? allPatterns.first
    }

    public var body: some View {
        EditorialDirectoryLayout(directoryTitle: "实战模式目录") {
            directoryPane
        } detail: {
            detailPane
        }
        .onAppear {
            syncInitialSelection()
        }
        .onChange(of: store.selectedPatternId) { _, newValue in
            if let newValue, allPatterns.contains(where: { $0.id == newValue }) {
                activePatternId = newValue
                selectedCategory = "ALL"
                searchQuery = ""
            }
        }
        .onChange(of: allPatterns.count) { _, _ in
            syncInitialSelection()
        }
    }

    // MARK: - Unified Left Directory

    private var directoryPane: some View {
        VStack(spacing: 0) {
            EditorialDirectoryHeader(
                kicker: "FP PATTERNS · \(allPatterns.count) 模式",
                title: "实战模式",
                countText: "\(store.studiedPatternIds.count)/\(allPatterns.count)",
                searchText: $searchQuery,
                searchPlaceholder: "搜索模式、痛点或分类…"
            )

            EditorialFilterChipBar(
                items: categoryChipItems,
                selection: $selectedCategory
            )

            HairlineDivider()

            if filteredPatterns.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "square.stack.3d.up")
                        .font(.title3)
                        .foregroundStyle(palette.mutedInk)
                    Text("没有匹配的实战模式")
                        .font(EditorialFonts.captionProse)
                        .foregroundStyle(palette.secondaryInk)
                    Button("重置筛选") {
                        selectedCategory = "ALL"
                        searchQuery = ""
                    }
                    .buttonStyle(EditorialGhostButtonStyle(tint: palette.accent))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(filteredPatterns) { pattern in
                            let isSelected = activePattern?.id == pattern.id
                            let isStudied = store.studiedPatternIds.contains(pattern.id)

                            EditorialDirectoryRow(
                                indexBadge: pattern.num,
                                title: pattern.title,
                                subtitle: "\(pattern.category) · \(pattern.difficulty)",
                                isSelected: isSelected,
                                action: {
                                    selectPattern(pattern)
                                }
                            ) {
                                if isStudied {
                                    Circle()
                                        .fill(palette.verified)
                                        .frame(width: 7, height: 7)
                                        .accessibilityLabel("已掌握")
                                }
                            }
                            .contextMenu {
                                Button(
                                    isStudied ? "取消已掌握标记" : "标记为已掌握",
                                    systemImage: isStudied ? "checkmark.circle.badge.xmark" : "checkmark.circle"
                                ) {
                                    store.togglePatternStudied(pattern.id)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                }
            }
        }
    }

    // MARK: - Editorial Detail Monograph

    @ViewBuilder
    private var detailPane: some View {
        if allPatterns.isEmpty {
            VStack(spacing: 12) {
                ProgressView()
                    .tint(palette.accent)
                Text("正在载入实战模式专著…")
                    .font(EditorialFonts.captionProse)
                    .foregroundStyle(palette.secondaryInk)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let pattern = activePattern {
            patternDetailScrollView(pattern)
        } else {
            VStack(spacing: 12) {
                Image(systemName: "square.stack.3d.up")
                    .font(.largeTitle)
                    .foregroundStyle(palette.mutedInk)
                Text("从左侧目录选择一篇实战模式")
                    .font(EditorialFonts.subheading)
                    .foregroundStyle(palette.secondaryInk)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func patternDetailScrollView(_ pattern: FPPatternItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                detailHeader(pattern)
                problemAndSolutionCards(pattern)
                codeContrastSection(pattern)
                runnableDemoSection(pattern)
                takeawaysSection(pattern)
                relatedChaptersSection(pattern)
            }
            .padding(.horizontal, horizontalSizeClass == .regular ? 32 : 16)
            .padding(.vertical, 24)
            .padding(.bottom, horizontalSizeClass == .regular ? 24 : 72)
            .frame(maxWidth: EditorialMetrics.breakoutMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .id(pattern.id)
    }

    private func detailHeader(_ pattern: FPPatternItem) -> some View {
        let isStudied = store.studiedPatternIds.contains(pattern.id)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                EditorialBadge("PATTERN \(pattern.num)", tone: .accent)
                EditorialBadge(pattern.category, tone: .neutral)
                EditorialBadge(pattern.difficulty, tone: difficultyTone(pattern.difficulty))

                Spacer(minLength: 8)

                Button {
                    if reduceMotion {
                        store.togglePatternStudied(pattern.id)
                    } else {
                        withAnimation(.easeOut(duration: 0.18)) {
                            store.togglePatternStudied(pattern.id)
                        }
                    }
                } label: {
                    Label(
                        isStudied ? "已掌握" : "标记已掌握",
                        systemImage: isStudied ? "checkmark.seal.fill" : "checkmark.seal"
                    )
                }
                .buttonStyle(
                    EditorialOutlineButtonStyle(
                        compact: true,
                        tint: isStudied ? palette.verified : palette.accent
                    )
                )
                .accessibilityLabel(isStudied ? "取消已掌握标记" : "标记本实战模式为已掌握")
            }

            Text(pattern.title)
                .font(EditorialFonts.chapterTitle)
                .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                .foregroundStyle(palette.ink)
                .textSelection(.enabled)

            Text(pattern.enTitle)
                .font(EditorialFonts.subheading)
                .italic()
                .foregroundStyle(palette.secondaryInk)

            Text(pattern.summary)
                .font(EditorialFonts.leadProse)
                .foregroundStyle(palette.ink)
                .lineSpacing(6)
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

            HairlineDivider(structural: true)
        }
    }

    @ViewBuilder
    private func problemAndSolutionCards(_ pattern: FPPatternItem) -> some View {
        if horizontalSizeClass == .regular {
            HStack(alignment: .top, spacing: 16) {
                narrativeCard(
                    eyebrow: "PROBLEM STATEMENT",
                    title: "工程痛点",
                    body: pattern.problemStatement,
                    accentBar: palette.warn
                )
                narrativeCard(
                    eyebrow: "FUNCTIONAL SOLUTION",
                    title: "Haskell 解法原理",
                    body: pattern.solutionExplanation,
                    accentBar: palette.accent
                )
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                narrativeCard(
                    eyebrow: "PROBLEM STATEMENT",
                    title: "工程痛点",
                    body: pattern.problemStatement,
                    accentBar: palette.warn
                )
                narrativeCard(
                    eyebrow: "FUNCTIONAL SOLUTION",
                    title: "Haskell 解法原理",
                    body: pattern.solutionExplanation,
                    accentBar: palette.accent
                )
            }
        }
    }

    private func narrativeCard(eyebrow: String, title: String, body: String, accentBar: Color) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Rectangle()
                .fill(accentBar)
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 8) {
                Text(eyebrow)
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(accentBar)
                Text(title)
                    .font(EditorialFonts.cardTitle)
                    .foregroundStyle(palette.ink)
                Text(body)
                    .font(EditorialFonts.bodyProse)
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(5)
                    .textSelection(.enabled)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.folio)
        .clipShape(RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.5 : 1)
        )
    }

    private func codeContrastSection(_ pattern: FPPatternItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            EditorialSectionHeader(
                eyebrow: "ANTI-PATTERN VS IDIOMATIC HASKELL",
                title: "反模式 vs 地道 Haskell 对比",
                subtitle: "左/上侧呈现易出错或失去类型保障的常见反模式，右/下侧呈现编译期可验证的地道实现。"
            )

            if horizontalSizeClass == .regular {
                HStack(alignment: .top, spacing: 14) {
                    contrastCodeWrapper(
                        title: "反模式 · Anti-Pattern",
                        code: pattern.antiPatternCode,
                        isAntiPattern: true
                    )
                    contrastCodeWrapper(
                        title: "地道 Haskell · Idiomatic",
                        code: pattern.idiomaticCode,
                        isAntiPattern: false
                    )
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    contrastCodeWrapper(
                        title: "反模式 · Anti-Pattern",
                        code: pattern.antiPatternCode,
                        isAntiPattern: true
                    )
                    contrastCodeWrapper(
                        title: "地道 Haskell · Idiomatic",
                        code: pattern.idiomaticCode,
                        isAntiPattern: false
                    )
                }
            }
        }
    }

    private func contrastCodeWrapper(title: String, code: String, isAntiPattern: Bool) -> some View {
        let semanticColor = isAntiPattern ? palette.fault : palette.verified
        let semanticTint = isAntiPattern ? palette.faultTint : palette.verifiedTint

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: isAntiPattern ? "xmark.circle.fill" : "checkmark.seal.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(semanticColor)
                Text(title)
                    .font(EditorialFonts.codeCaption)
                    .fontWeight(.semibold)
                    .foregroundStyle(semanticColor)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                    .fill(semanticTint)
            )
            .overlay(
                RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                    .strokeBorder(semanticColor.opacity(palette.isHighContrast ? 0.65 : 0.30), lineWidth: 1)
            )

            CodePlateView(
                title: isAntiPattern ? "脆弱写法" : "推荐写法",
                code: code,
                languageLabel: "Haskell"
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func runnableDemoSection(_ pattern: FPPatternItem) -> some View {
        if let demo = pattern.ghciDemo?.trimmingCharacters(in: .whitespacesAndNewlines), !demo.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                EditorialSectionHeader(
                    eyebrow: "WORKED DEMONSTRATION",
                    title: "演练示例与预期求值",
                    subtitle: "结合类型签名与求值结果验证模式行为；点击代码板「运行输出」可切换展示预期输出。"
                )

                CodePlateView(
                    title: "\(pattern.title) · 完整示例",
                    code: demo,
                    expectedOutput: pattern.expectedOutput,
                    description: "支持长按拖放代码，或点击「复制」在本地 GHCi 中扩展实验。",
                    languageLabel: "Haskell"
                )

                if let expected = pattern.expectedOutput?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !expected.isEmpty {
                    HStack(alignment: .top, spacing: 10) {
                        EditorialBadge("预期输出", tone: .verified, systemImage: "arrow.turn.down.right")

                        ScrollView(.horizontal, showsIndicators: false) {
                            Text(expected)
                                .font(EditorialFonts.codeInline)
                                .foregroundStyle(palette.ink)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        palette.verifiedTint,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(palette.verified.opacity(0.32), lineWidth: 1)
                    )
                }
            }
        }
    }

    private func takeawaysSection(_ pattern: FPPatternItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            EditorialSectionHeader(
                eyebrow: "KEY TAKEAWAYS",
                title: "核心要点清单"
            )

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(pattern.keyTakeaways.enumerated()), id: \.offset) { index, takeaway in
                    HStack(alignment: .top, spacing: 10) {
                        Text(String(format: "%02d", index + 1))
                            .font(EditorialFonts.monoNumeral)
                            .fontWeight(.semibold)
                            .foregroundStyle(palette.accent)
                            .padding(.top, 2)

                        Text(takeaway)
                            .font(EditorialFonts.bodyProse)
                            .foregroundStyle(palette.ink)
                            .lineSpacing(4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(12)
                    .background(palette.folio, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(palette.hairline, lineWidth: 1)
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func relatedChaptersSection(_ pattern: FPPatternItem) -> some View {
        if !pattern.relatedChapterIds.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                EditorialSectionHeader(
                    eyebrow: "RELATED CHAPTERS",
                    title: "延伸精读章节"
                )

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(pattern.relatedChapterIds, id: \.self) { chapterId in
                            let chapterTitle = repository.chapter(id: chapterId)?.title
                                ?? "第 \(String(format: "%02d", chapterId)) 章"

                            Button {
                                store.jumpToChapter(chapterId)
                            } label: {
                                Label(
                                    "Ch.\(String(format: "%02d", chapterId)) · \(chapterTitle)",
                                    systemImage: "book.closed"
                                )
                                .font(EditorialFonts.captionProse)
                                .foregroundStyle(palette.accent)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    palette.accentTint,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(palette.accent.opacity(0.32), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .hoverEffect(.highlight)
                            .accessibilityLabel("跳转到第 \(chapterId) 章精读：\(chapterTitle)")
                        }
                    }
                }
            }
        }
    }

    // MARK: - Selection & Helpers

    private func syncInitialSelection() {
        if let requested = store.selectedPatternId,
           allPatterns.contains(where: { $0.id == requested }) {
            activePatternId = requested
        } else if activePatternId == nil {
            activePatternId = allPatterns.first?.id
        }
    }

    private func selectPattern(_ pattern: FPPatternItem) {
        activePatternId = pattern.id
        store.selectedPatternId = pattern.id
        store.showDirectoryInCompact = false
    }

    private func difficultyTone(_ difficulty: String) -> EditorialBadgeTone {
        if difficulty.contains("核心") || difficulty.contains("难") || difficulty.contains("高") {
            return .fault
        }
        if difficulty.contains("进阶") {
            return .warn
        }
        return .verified
    }
}
