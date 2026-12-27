import SwiftUI

// MARK: - Adaptive Root Shell View (V2 Unified Editorial Studio · iPadOS 17.0+)

struct RootShellView: View {
    @Environment(AppStateStore.self) private var store
    @Environment(CurriculumRepository.self) private var repository
    @Environment(\.editorialPalette) private var palette
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.openWindow) private var openWindow

    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var scrollTargetSectionId: String? = nil

    // Compact size class navigation state (Slide Over & 1/3 Split View)
    @State private var compactTab: CompactRootTab = .reader
    @State private var compactMorePath: [AppMode] = []

    private static let monographModes: [AppMode] = [.reader, .reduction, .typeclass]
    private static let referenceModes: [AppMode] = [.patterns, .flashcards, .hackage]

    private var scratchpadPresentedBinding: Binding<Bool> {
        Binding(
            get: { store.showScratchpad },
            set: { store.showScratchpad = $0 }
        )
    }

    private var masteredFlashcardsCount: Int {
        store.flashcardMastery.values.filter { $0 == 3 }.count
    }

    private var totalChaptersCount: Int {
        max(repository.chapters.count, 16)
    }

    private var totalFlashcardsCount: Int {
        max(repository.flashcards.count, 63)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Group {
                if !repository.isCoreLoaded {
                    EditorialLoadingSplashView()
                } else if sizeClass == .regular {
                    regularWorkspace
                } else {
                    compactWorkspace
                }
            }
            .background(palette.canvas.ignoresSafeArea())

            // Floating Celebration Toast Banner
            if let message = store.celebrationMessage {
                CelebrationToastBanner(message: message) {
                    if reduceMotion {
                        store.dismissCelebration()
                    } else {
                        withAnimation(.easeOut(duration: 0.2)) {
                            store.dismissCelebration()
                        }
                    }
                }
                .padding(.top, 12)
                .padding(.horizontal, 20)
                .zIndex(100)
            }
        }
        .animation(
            reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.86),
            value: store.celebrationMessage
        )
        .sheet(isPresented: scratchpadPresentedBinding) {
            PencilScratchpadView(chapterId: store.activeChapterId)
                .presentationDetents([.large])
        }
        .onChange(of: store.activeMode) { _, newMode in
            store.showDirectoryInCompact = false
            syncCompactNavigation(for: newMode)
        }
        .onAppear {
            syncCompactNavigation(for: store.activeMode)
        }
    }

    // MARK: - Regular Width Layout (Constant 6-Mode NavigationSplitView)

    private var regularWorkspace: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            regularSidebar
                .navigationSplitViewColumnWidth(min: 220, ideal: 236, max: 252)
                .toolbar(.hidden, for: .navigationBar)
        } detail: {
            activeWorkspaceView
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.canvas.ignoresSafeArea())
                .navigationTitle(detailNavigationTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    regularDetailToolbar
                }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var regularSidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            sidebarMasthead

            HairlineDivider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    sidebarModeSection(title: "核心专著", modes: Self.monographModes)
                    sidebarModeSection(title: "内化与参考", modes: Self.referenceModes)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 14)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HairlineDivider()

            sidebarBottomUtilityBar
        }
        .background(palette.folio.ignoresSafeArea())
    }

    private var sidebarMasthead: some View {
        HStack(spacing: 10) {
            EditorialLambdaMonogram(size: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text("λ Haskell")
                    .font(EditorialFonts.subheading)
                    .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)

                Text("已精读 \(store.completedChapterIds.count)/\(totalChaptersCount) · 掌握 \(masteredFlashcardsCount)/\(totalFlashcardsCount) 卡")
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(palette.mutedInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
    }

    private func sidebarModeSection(title: String, modes: [AppMode]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(EditorialFonts.monoBadge)
                .foregroundStyle(palette.mutedInk)
                .padding(.horizontal, 10)
                .padding(.bottom, 2)

            VStack(spacing: 3) {
                ForEach(modes) { mode in
                    let isSelected = store.activeMode == mode

                    Button {
                        selectMode(mode)
                    } label: {
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .fill(isSelected ? palette.accent : Color.clear)
                                .frame(width: 3, height: 20)
                                .accessibilityHidden(true)

                            Image(systemName: mode.systemImage)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(isSelected ? palette.accent : palette.secondaryInk)
                                .frame(width: 20)

                            Text(mode.title)
                                .font(EditorialFonts.captionProse)
                                .fontWeight(EditorialFonts.weight(
                                    for: legibilityWeight,
                                    regular: isSelected ? .semibold : .medium,
                                    bold: .bold
                                ))
                                .foregroundStyle(isSelected ? palette.ink : palette.secondaryInk)
                                .lineLimit(1)

                            Spacer(minLength: 4)

                            if let badgeText = progressBadgeText(for: mode) {
                                Text(badgeText)
                                    .font(EditorialFonts.monoBadge)
                                    .foregroundStyle(isSelected ? palette.accent : palette.mutedInk)
                            }
                        }
                        .padding(.leading, 4)
                        .padding(.trailing, 10)
                        .padding(.vertical, 9)
                        .frame(maxWidth: .infinity, minHeight: EditorialMetrics.minTapTarget, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isSelected ? palette.accentTint : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    isSelected
                                        ? palette.accent.opacity(palette.isHighContrast ? 0.72 : 0.26)
                                        : Color.clear,
                                    lineWidth: palette.isHighContrast ? 1.25 : 0.75
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .hoverEffect(.highlight)
                    .contextMenu {
                        modeContextMenu(for: mode)
                    }
                    .accessibilityLabel("\(mode.title)，\(mode.subtitle)")
                    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                }
            }
        }
    }

    private var sidebarBottomUtilityBar: some View {
        HStack(spacing: 8) {
            Button {
                store.readerTheme.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: store.readerTheme == .paper ? "sun.max" : "moon.stars")
                        .font(.caption.weight(.medium))
                    Text(store.readerTheme == .paper ? "暖纸" : "深墨")
                        .font(EditorialFonts.footnote)
                        .fontWeight(.medium)
                }
                .foregroundStyle(palette.secondaryInk)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.linen)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(palette.hairline, lineWidth: 0.75)
                )
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel(store.readerTheme == .paper ? "当前暖纸主题，点击切换为深墨主题" : "当前深墨主题，点击切换为暖纸主题")

            Button {
                store.showScratchpad.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "pencil.tip.crop.circle")
                        .font(.caption.weight(.medium))
                    Text("演算板")
                        .font(EditorialFonts.footnote)
                        .fontWeight(.medium)
                }
                .foregroundStyle(palette.accent)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.accentTint)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(palette.accent.opacity(0.28), lineWidth: 0.75)
                )
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel("打开 Apple Pencil 推导演算板")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func modeContextMenu(for mode: AppMode) -> some View {
        Button("切换到 \(mode.title)", systemImage: mode.systemImage) {
            selectMode(mode)
        }
        if mode == .reader {
            Button("在新窗口精读当前章节", systemImage: "rectangle.badge.plus") {
                openWindow(id: "chapter-window", value: store.activeChapterId)
            }
        }
    }

    @ToolbarContentBuilder
    private var regularDetailToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if store.activeMode == .reader {
                Button {
                    openWindow(id: "chapter-window", value: store.activeChapterId)
                } label: {
                    Label("新建章节窗口", systemImage: "rectangle.badge.plus")
                }
                .hoverEffect(.highlight)
                .accessibilityLabel("在独立窗口打开当前精读章节")
            }

            Button {
                store.showScratchpad.toggle()
            } label: {
                Label("演算板", systemImage: "pencil.tip.crop.circle")
            }
            .hoverEffect(.highlight)
            .accessibilityLabel("打开 Apple Pencil 推导演算板")

            Button {
                store.readerTheme.toggle()
            } label: {
                Label(
                    store.readerTheme == .paper ? "深墨 Ink" : "暖纸 Paper",
                    systemImage: store.readerTheme == .paper ? "moon.stars" : "sun.max"
                )
            }
            .hoverEffect(.highlight)
            .accessibilityLabel(store.readerTheme == .paper ? "切换至深墨 Ink 主题" : "切换至暖纸 Paper 主题")
        }
    }

    // MARK: - Compact Width Layout (Slide Over & 1/3 Split View)

    private var compactWorkspace: some View {
        TabView(selection: $compactTab) {
            // Tab 1: Chapter Reader (unified EditorialDirectoryLayout built in)
            NavigationStack {
                ChapterReaderView(
                    chapterIdOverride: nil,
                    scrollTargetSectionId: $scrollTargetSectionId
                )
                .navigationTitle(compactReaderTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    compactDirectoryLeadingButton
                    compactTrailingToolbar
                }
            }
            .tabItem {
                Label("精读", systemImage: AppMode.reader.systemImage)
            }
            .tag(CompactRootTab.reader)

            // Tab 2: Reduction Lab
            NavigationStack {
                ReductionLabView()
                    .navigationTitle(AppMode.reduction.title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        compactDirectoryLeadingButton
                        compactTrailingToolbar
                    }
            }
            .tabItem {
                Label("归约", systemImage: AppMode.reduction.systemImage)
            }
            .tag(CompactRootTab.reduction)

            // Tab 3: Typeclass Graph & Typed Holes
            NavigationStack {
                TypeclassGraphView()
                    .navigationTitle(AppMode.typeclass.title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        compactDirectoryLeadingButton
                        compactTrailingToolbar
                    }
            }
            .tabItem {
                Label("图谱", systemImage: AppMode.typeclass.systemImage)
            }
            .tag(CompactRootTab.typeclass)

            // Tab 4: More Hub (实战模式 / 概念卡片 / Hackage 速查)
            NavigationStack(path: $compactMorePath) {
                compactMoreHubView
                    .navigationTitle("更多")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        compactTrailingToolbar
                    }
                    .navigationDestination(for: AppMode.self) { mode in
                        workspaceView(for: mode)
                            .navigationTitle(mode.title)
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbar {
                                compactTrailingToolbar
                            }
                    }
            }
            .tabItem {
                Label("更多", systemImage: "square.grid.2x2")
            }
            .tag(CompactRootTab.more)
        }
        .onChange(of: compactTab) { _, newTab in
            store.showDirectoryInCompact = false
            switch newTab {
            case .reader:
                if store.activeMode != .reader { store.activeMode = .reader }
            case .reduction:
                if store.activeMode != .reduction { store.activeMode = .reduction }
            case .typeclass:
                if store.activeMode != .typeclass { store.activeMode = .typeclass }
            case .more:
                if let top = compactMorePath.last, store.activeMode != top {
                    store.activeMode = top
                }
            }
        }
    }

    private var compactMoreHubView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                EditorialSectionHeader(
                    eyebrow: "λ HASKELL STUDIO",
                    title: "内化与参考工具",
                    subtitle: "实战架构模式、56 张间隔记忆卡与 Hackage 离线速查"
                )

                ForEach(Self.referenceModes) { mode in
                    NavigationLink(value: mode) {
                        HStack(spacing: 12) {
                            Image(systemName: mode.systemImage)
                                .font(.title3)
                                .foregroundStyle(palette.accent)
                                .frame(width: 38, height: 38)
                                .background(palette.accentTint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 8) {
                                    Text(mode.title)
                                        .font(EditorialFonts.cardTitle)
                                        .foregroundStyle(palette.ink)

                                    if let badge = progressBadgeText(for: mode) {
                                        EditorialBadge(badge, tone: .accent)
                                    }
                                }

                                Text(mode.subtitle)
                                    .font(EditorialFonts.footnote)
                                    .foregroundStyle(palette.secondaryInk)
                                    .multilineTextAlignment(.leading)
                            }

                            Spacer(minLength: 8)

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(palette.mutedInk)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, minHeight: EditorialMetrics.minTapTarget, alignment: .leading)
                        .background(
                            palette.folio,
                            in: RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                                .strokeBorder(palette.hairline, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .hoverEffect(.highlight)
                    .accessibilityLabel("\(mode.title)，\(mode.subtitle)")
                }
            }
            .padding(16)
        }
        .background(palette.canvas.ignoresSafeArea())
    }

    @ToolbarContentBuilder
    private var compactDirectoryLeadingButton: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                store.showDirectoryInCompact = true
            } label: {
                Image(systemName: "sidebar.left")
            }
            .hoverEffect(.highlight)
            .accessibilityLabel("打开当前模块目录")
        }
    }

    @ToolbarContentBuilder
    private var compactTrailingToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                store.showScratchpad = true
            } label: {
                Image(systemName: "pencil.tip.crop.circle")
            }
            .hoverEffect(.highlight)
            .accessibilityLabel("打开 Apple Pencil 演算板")

            Button {
                store.readerTheme.toggle()
            } label: {
                Image(systemName: store.readerTheme == .paper ? "moon.stars" : "sun.max")
            }
            .hoverEffect(.highlight)
            .accessibilityLabel(store.readerTheme == .paper ? "切换至深墨 Ink 主题" : "切换至暖纸 Paper 主题")
        }
    }

    // MARK: - Active Workspace Router

    @ViewBuilder
    private var activeWorkspaceView: some View {
        workspaceView(for: store.activeMode)
    }

    @ViewBuilder
    private func workspaceView(for mode: AppMode) -> some View {
        switch mode {
        case .reader:
            ChapterReaderView(
                chapterIdOverride: nil,
                scrollTargetSectionId: $scrollTargetSectionId
            )
        case .reduction:
            ReductionLabView()
        case .typeclass:
            TypeclassGraphView()
        case .patterns:
            PatternsCheatsheetView()
        case .flashcards:
            FlashcardsStudyView()
        case .hackage:
            HackageExplorerView()
        }
    }

    // MARK: - Helpers

    private var detailNavigationTitle: String {
        if store.activeMode == .reader, let chapter = repository.chapter(id: store.activeChapterId) {
            return "Ch.\(chapter.formattedNumber) · \(chapter.title)"
        }
        return store.activeMode.title
    }

    private var compactReaderTitle: String {
        if let chapter = repository.chapter(id: store.activeChapterId) {
            return "\(chapter.formattedNumber) · \(chapter.title)"
        }
        return "精读"
    }

    private func selectMode(_ mode: AppMode) {
        if reduceMotion {
            store.activeMode = mode
        } else {
            withAnimation(.easeInOut(duration: 0.16)) {
                store.activeMode = mode
            }
        }
    }

    private func syncCompactNavigation(for mode: AppMode) {
        switch mode {
        case .reader:
            compactTab = .reader
        case .reduction:
            compactTab = .reduction
        case .typeclass:
            compactTab = .typeclass
        case .patterns, .flashcards, .hackage:
            compactTab = .more
            if compactMorePath.last != mode {
                compactMorePath = [mode]
            }
        }
    }

    private func progressBadgeText(for mode: AppMode) -> String? {
        switch mode {
        case .reader:
            return "\(store.completedChapterIds.count)/\(totalChaptersCount)"
        case .reduction:
            let count = repository.reductionScenarios.count
            return count > 0 ? "\(count)" : nil
        case .typeclass:
            let count = repository.typeclassGraph.nodes.count
            return count > 0 ? "\(count)" : nil
        case .patterns:
            let total = repository.fpPatterns.count
            return total > 0 ? "\(store.studiedPatternIds.count)/\(total)" : nil
        case .flashcards:
            let total = repository.flashcards.count
            return total > 0 ? "\(masteredFlashcardsCount)/\(total)" : nil
        case .hackage:
            let count = repository.hackageSignatures.count
            return count > 0 ? "\(count)+" : nil
        }
    }
}

// MARK: - Compact Tab Identifier

private enum CompactRootTab: Hashable {
    case reader
    case reduction
    case typeclass
    case more
}

// MARK: - Calm Static Editorial Loading Splash (Zero Spinning Icons)

struct EditorialLoadingSplashView: View {
    @Environment(\.editorialPalette) private var palette

    var body: some View {
        VStack(spacing: 18) {
            EditorialLambdaMonogram(size: 56)

            VStack(spacing: 6) {
                Text("λ Haskell")
                    .font(EditorialFonts.displayTitle)
                    .foregroundStyle(palette.ink)

                Text("现代 Haskell · iPadOS 交互式中文专著")
                    .font(EditorialFonts.captionProse)
                    .foregroundStyle(palette.secondaryInk)
            }

            HStack(spacing: 10) {
                ProgressView()
                    .tint(palette.accent)
                Text("正在载入 16 章专著、归约场景与类型类图谱…")
                    .font(EditorialFonts.footnote)
                    .foregroundStyle(palette.mutedInk)
            }
            .padding(.top, 6)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.canvas.ignoresSafeArea())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("正在载入 Haskell 交互式学习专著")
    }
}
