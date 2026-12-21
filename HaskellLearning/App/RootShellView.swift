import SwiftUI

// MARK: - Adaptive Root Shell View (V3 λ Atelier · iPadOS 17.0+)

struct RootShellView: View {
    @Environment(AppStateStore.self) private var store
    @Environment(CurriculumRepository.self) private var repository
    @Environment(\.editorialPalette) private var palette
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.openWindow) private var openWindow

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

    private var totalFlashcardsCount: Int {
        max(repository.flashcards.count, 56)
    }

    var body: some View {
        ZStack(alignment: .top) {
            AtelierAtmosphereBackground()

            Group {
                if !repository.isCoreLoaded {
                    EditorialLoadingSplashView()
                } else if sizeClass == .regular {
                    regularWorkspace
                } else {
                    compactWorkspace
                }
            }

            if let message = store.celebrationMessage {
                CelebrationToastBanner(message: message) {
                    if reduceMotion {
                        store.dismissCelebration()
                    } else {
                        withAnimation(AtelierMotion.silk) {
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
            reduceMotion ? nil : AtelierMotion.toy,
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

    // MARK: - Regular Width Layout (Full-bleed stage + bottom instrument keybed)

    private var regularWorkspace: some View {
        VStack(spacing: 0) {
            regularInstrumentBar
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 8)

            activeWorkspaceView
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            regularKeybed
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
        }
    }

    private var regularInstrumentBar: some View {
        HStack(spacing: 14) {
            EditorialLambdaMonogram(size: 42)

            VStack(alignment: .leading, spacing: 2) {
                Text(store.activeMode.title)
                    .font(EditorialFonts.chapterTitle)
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)

                Text(detailNavigationTitle)
                    .font(EditorialFonts.footnote)
                    .foregroundStyle(palette.secondaryInk)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text("精读 \(store.completedChapterIds.count)/14")
                .font(EditorialFonts.monoBadge)
                .foregroundStyle(palette.mutedInk)

            instrumentIconButton(
                systemImage: "sidebar.right",
                label: store.showDirectoryDrawer ? "收起\(directoryTitleForActiveMode)" : "打开\(directoryTitleForActiveMode)",
                tint: store.showDirectoryDrawer ? palette.accent : palette.ink
            ) {
                toggleDirectoryDrawer()
            }

            if store.activeMode == .reader {
                instrumentIconButton(
                    systemImage: "rectangle.badge.plus",
                    label: "在独立窗口打开当前精读章节",
                    tint: palette.ink
                ) {
                    openWindow(id: "chapter-window", value: store.activeChapterId)
                }
            }

            instrumentIconButton(
                systemImage: "pencil.tip.crop.circle",
                label: "打开 Apple Pencil 推导演算板",
                tint: palette.accent
            ) {
                AtelierFeedback.tick()
                store.showScratchpad.toggle()
            }

            instrumentIconButton(
                systemImage: store.readerTheme.iconName,
                label: "当前\(store.readerTheme.displayName)，点击切换阅读氛围",
                tint: palette.ink
            ) {
                AtelierFeedback.select()
                store.readerTheme.cycle()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .atelierGlass(cornerRadius: 28)
    }

    private var regularKeybed: some View {
        HStack(spacing: 10) {
            ForEach(Self.monographModes + Self.referenceModes) { mode in
                AtelierKeybedItem(
                    mode: mode,
                    isSelected: store.activeMode == mode,
                    badge: progressBadgeText(for: mode)
                ) {
                    selectMode(mode)
                }
                .contextMenu {
                    modeContextMenu(for: mode)
                }
            }
        }
        .padding(10)
        .atelierGlass(cornerRadius: 32)
    }

    private func instrumentIconButton(
        systemImage: String,
        label: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(palette.linen.opacity(0.7), in: Circle())
        }
        .buttonStyle(AtelierPressStyle())
        .accessibilityLabel(label)
    }

    private var directoryTitleForActiveMode: String {
        switch store.activeMode {
        case .reader: return "精读目录"
        case .reduction: return "归约目录"
        case .typeclass: return "类型类目录"
        case .patterns: return "实战模式目录"
        case .flashcards: return "复习卡组"
        case .hackage: return "Hackage 目录"
        }
    }

    private func toggleDirectoryDrawer() {
        AtelierFeedback.select()
        if reduceMotion {
            store.showDirectoryDrawer.toggle()
        } else {
            withAnimation(AtelierMotion.toy) {
                store.showDirectoryDrawer.toggle()
            }
        }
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

    // MARK: - Compact Width Layout (Slide Over & 1/3 Split View)

    private var compactWorkspace: some View {
        TabView(selection: $compactTab) {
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
                    eyebrow: "λ ATELIER",
                    title: "内化与参考工具",
                    subtitle: "实战架构模式、56 张间隔记忆卡与 Hackage 离线速查"
                )

                ForEach(Self.referenceModes) { mode in
                    NavigationLink(value: mode) {
                        HStack(spacing: 12) {
                            Image(systemName: mode.systemImage)
                                .font(.title3)
                                .foregroundStyle(palette.accent)
                                .frame(width: 42, height: 42)
                                .background(palette.accentTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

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
                        .padding(16)
                        .frame(maxWidth: .infinity, minHeight: EditorialMetrics.minTapTarget, alignment: .leading)
                        .atelierFolioPlate(cornerRadius: 18)
                    }
                    .buttonStyle(AtelierPressStyle())
                    .hoverEffect(.highlight)
                    .accessibilityLabel("\(mode.title)，\(mode.subtitle)")
                }
            }
            .padding(16)
        }
        .atelierCanvas()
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
                store.readerTheme.cycle()
            } label: {
                Image(systemName: store.readerTheme.iconName)
            }
            .hoverEffect(.highlight)
            .accessibilityLabel("当前\(store.readerTheme.displayName)，点击切换阅读氛围")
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
        AtelierFeedback.select()
        store.showDirectoryDrawer = false
        if reduceMotion {
            store.activeMode = mode
        } else {
            withAnimation(AtelierMotion.silk) {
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
            return "\(store.completedChapterIds.count)/14"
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

// MARK: - Atelier Loading Splash

struct EditorialLoadingSplashView: View {
    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 20) {
            EditorialLambdaMonogram(size: 72)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.82)
                .opacity(appeared || reduceMotion ? 1 : 0.2)

            VStack(spacing: 6) {
                Text("λ Haskell")
                    .font(EditorialFonts.displayTitle)
                    .foregroundStyle(palette.ink)

            Text("Learn You a Haskell · 夜仪工作室")
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
            }

            HStack(spacing: 10) {
                ProgressView()
                    .tint(palette.accent)
                Text("正在铺开专著、归约滑轨与类型类星图…")
                    .font(EditorialFonts.footnote)
                    .foregroundStyle(palette.mutedInk)
            }
            .padding(.top, 6)
        }
        .padding(36)
        .atelierGlass(cornerRadius: 28, interactive: false)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .atelierCanvas()
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(AtelierMotion.toy) {
                    appeared = true
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("正在载入 Haskell 交互式学习专著")
    }
}
