import SwiftUI
import UIKit

// MARK: - Typeclass Graph & Typed Holes Studio

/// Apple Design Award-grade iPadOS 17.0+ workspace combining:
/// 1. **类型类图谱 (Typeclassopedia Lattice — 20 Nodes, 4 Clusters, 21 Directed Edges)** —
///    Spacious `1160 × 680` logical lattice automatically fitted to viewport with locked-120fps
///    pure-GPU `.scaleEffect` + `.offset` pinch/pan, zero `TimelineView` animation loops,
///    Metal-backed `.drawingGroup()` `Canvas` curves, pre-indexed O(1) lookups, cached lineage sets,
///    and a full-width scrollable Editorial Inspector below the canvas.
/// 2. **Typed Holes (`_`) 类型推导实验台 (15 Challenges)** — Pure offline Hindley-Milner unification
///    workbench with syntax-highlighted expression plate, immediate Sage/Crimson candidate validation,
///    persistent `store.solvedHoleIds` progress, GHC 9.10 diagnostics, and progressive constraint steps.
public struct TypeclassGraphView: View {
    private enum WorkspaceTab: String, CaseIterable, Identifiable {
        case lattice
        case typedHoles

        var id: String { rawValue }
    }

    @Environment(AppStateStore.self) private var store
    @Environment(CurriculumRepository.self) private var repository
    @Environment(\.editorialPalette) private var palette
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    // Workspace & directory state
    @State private var activeTab: WorkspaceTab = .lattice
    @State private var searchText: String = ""

    // Pure-GPU lattice viewport state (zero SwiftUI layout recalc during gestures)
    @State private var zoomScale: CGFloat = 1.0
    @GestureState private var liveMagnification: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero
    @GestureState private var livePanOffset: CGSize = .zero
    @State private var highlightLineageOnly: Bool = true
    @State private var lastViewportSize: CGSize = .zero

    // Cached O(1) graph lineage & pre-computed Bezier edge geometry (NEVER computed inside body)
    @State private var cachedAncestors: Set<String> = []
    @State private var cachedDescendants: Set<String> = []
    @State private var cachedDirectSuperclasses: Set<String> = []
    @State private var cachedDirectSubclasses: Set<String> = []
    @State private var cachedCompanions: Set<String> = []
    @State private var cachedEdgeGeometries: [LatticeEdgeGeometry] = []
    @State private var cachedNodesByCluster: [String: [TypeclassNode]] = [:]

    // Typed Holes workbench state
    @State private var selectedHoleId: String? = nil
    @State private var selectedCandidateByHole: [String: String] = [:]
    @State private var revealedStepsCountByHole: [String: Int] = [:]
    @State private var didCopyHoleExpression: Bool = false

    private static let logicalWidth: CGFloat = 1160
    private static let logicalHeight: CGFloat = 680
    private static let nodeCardWidth: CGFloat = 142
    private static let nodeCardHeight: CGFloat = 60
    private static let minZoom: CGFloat = 0.85
    private static let maxZoom: CGFloat = 2.2

    public init() {}

    // MARK: - Lightweight O(1) Accessors

    private var dataset: TypeclassGraphDataset {
        repository.typeclassGraph
    }

    private var selectedNode: TypeclassNode? {
        if let id = store.selectedTypeclassId, let node = repository.typeclassNodesById[id] {
            return node
        }
        return repository.typeclassNodesById["Monad"] ?? dataset.nodes.first
    }

    private var activeHole: TypedHoleChallenge? {
        if let id = selectedHoleId,
           let matched = dataset.typedHoles.first(where: { $0.id == id }) {
            return matched
        }
        return dataset.typedHoles.first
    }

    private var effectiveZoom: CGFloat {
        min(max(zoomScale * liveMagnification, Self.minZoom), Self.maxZoom)
    }

    private var effectivePan: CGSize {
        CGSize(
            width: panOffset.width + livePanOffset.width,
            height: panOffset.height + livePanOffset.height
        )
    }

    private var tabSelectionBinding: Binding<String> {
        Binding(
            get: { activeTab.rawValue },
            set: { newValue in
                guard let tab = WorkspaceTab(rawValue: newValue) else { return }
                searchText = ""
                if reduceMotion {
                    activeTab = tab
                } else {
                    withAnimation(.easeOut(duration: 0.16)) {
                        activeTab = tab
                    }
                }
            }
        )
    }

    private var trimmedSearchQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredClusterSections: [(cluster: TypeclassCluster, nodes: [TypeclassNode])] {
        let query = trimmedSearchQuery
        return dataset.clusters.compactMap { cluster in
            let nodes = filteredNodes(in: cluster.id, query: query)
            return nodes.isEmpty ? nil : (cluster: cluster, nodes: nodes)
        }
    }

    private var filteredHoles: [(index: Int, hole: TypedHoleChallenge)] {
        let enumerated = dataset.typedHoles.enumerated().map { (index: $0.offset, hole: $0.element) }
        let query = trimmedSearchQuery
        guard !query.isEmpty else { return enumerated }
        return enumerated.filter { entry in
            let hole = entry.hole
            return hole.title.lowercased().contains(query)
                || hole.conceptTag.lowercased().contains(query)
                || hole.inferredHoleType.lowercased().contains(query)
                || (hole.relatedTypeclass?.lowercased().contains(query) ?? false)
        }
    }

    // MARK: - Body

    public var body: some View {
        EditorialDirectoryLayout(directoryTitle: "类型类与空洞") {
            unifiedDirectoryRail
        } detail: {
            Group {
                switch activeTab {
                case .lattice:
                    latticeDetailWorkspace
                case .typedHoles:
                    typedHolesDetailWorkspace
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.canvas)
        }
        .onAppear {
            initializeIfNeeded()
            if let requestedHole = store.selectedTypedHoleId {
                selectedHoleId = requestedHole
                activeTab = .typedHoles
            }
        }
        .onChange(of: repository.isCoreLoaded) { _, loaded in
            if loaded {
                initializeIfNeeded()
                if let requestedHole = store.selectedTypedHoleId {
                    selectedHoleId = requestedHole
                    activeTab = .typedHoles
                }
            }
        }
        .onChange(of: store.selectedTypeclassId) { _, newId in
            recomputeLineageCache(for: newId)
            if newId != nil && activeTab != .lattice {
                activeTab = .lattice
            }
        }
        .onChange(of: store.selectedTypedHoleId) { _, newHoleId in
            if let newHoleId {
                selectedHoleId = newHoleId
                if activeTab != .typedHoles {
                    activeTab = .typedHoles
                }
            }
        }
    }

    // MARK: - Unified Left Directory Rail

    private var unifiedDirectoryRail: some View {
        VStack(spacing: 0) {
            EditorialDirectoryHeader(
                kicker: activeTab == .lattice
                    ? "TYPECLASSOPEDIA · \(dataset.nodes.count) 节点"
                    : "HINDLEY-MILNER · \(dataset.typedHoles.count) 挑战",
                title: activeTab == .lattice ? "类型类图谱" : "Typed Holes",
                countText: activeTab == .lattice
                    ? "\(dataset.clusters.count) 族群"
                    : "\(store.solvedHoleIds.count)/\(dataset.typedHoles.count) 已解",
                searchText: $searchText,
                searchPlaceholder: activeTab == .lattice ? "搜索类型类、职责或模块…" : "搜索空洞挑战或类型…"
            )

            EditorialFilterChipBar(
                items: [
                    EditorialFilterChipItem(
                        id: WorkspaceTab.lattice.rawValue,
                        label: "类型类图谱",
                        count: dataset.nodes.count
                    ),
                    EditorialFilterChipItem(
                        id: WorkspaceTab.typedHoles.rawValue,
                        label: "Typed Holes",
                        count: dataset.typedHoles.count
                    )
                ],
                selection: tabSelectionBinding
            )

            HairlineDivider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    if activeTab == .lattice {
                        latticeDirectoryList
                    } else {
                        typedHolesDirectoryList
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.folio)
    }

    @ViewBuilder
    private var latticeDirectoryList: some View {
        let sections = filteredClusterSections
        if sections.isEmpty && !dataset.nodes.isEmpty {
            directoryEmptySearchNotice(message: "未找到匹配“\(searchText)”的类型类")
        } else {
            ForEach(sections, id: \.cluster.id) { section in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(section.cluster.labelZh)
                            .font(EditorialFonts.monoBadge)
                            .fontWeight(.semibold)
                            .foregroundStyle(palette.secondaryInk)
                        Spacer(minLength: 4)
                        Text("\(section.nodes.count)")
                            .font(EditorialFonts.monoBadge)
                            .foregroundStyle(palette.mutedInk)
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 8)
                    .padding(.bottom, 2)

                    ForEach(section.nodes) { node in
                        let isSelected = selectedNode?.id == node.id
                        EditorialDirectoryRow(
                            indexBadge: node.kindShort,
                            title: node.id,
                            subtitle: node.zhSubtitle ?? node.module,
                            isSelected: isSelected
                        ) {
                            selectNode(node.id, focusOnCanvas: true, closeCompactDrawer: true)
                        } trailing: {
                            directoryRelationIndicator(for: node.id)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func directoryRelationIndicator(for nodeId: String) -> some View {
        if cachedDirectSuperclasses.contains(nodeId) {
            Circle()
                .fill(palette.accent)
                .frame(width: 6, height: 6)
                .accessibilityLabel("直接超类")
        } else if cachedDirectSubclasses.contains(nodeId) {
            Circle()
                .fill(palette.verified)
                .frame(width: 6, height: 6)
                .accessibilityLabel("直接子类")
        } else if cachedCompanions.contains(nodeId) {
            Circle()
                .fill(palette.warn)
                .frame(width: 6, height: 6)
                .accessibilityLabel("概念关联")
        } else {
            EmptyView()
        }
    }

    @ViewBuilder
    private var typedHolesDirectoryList: some View {
        let items = filteredHoles
        if items.isEmpty && !dataset.typedHoles.isEmpty {
            directoryEmptySearchNotice(message: "未找到匹配“\(searchText)”的空洞挑战")
        } else {
            ForEach(items, id: \.hole.id) { entry in
                let hole = entry.hole
                let isSelected = activeHole?.id == hole.id
                let isSolved = store.solvedHoleIds.contains(hole.id)

                EditorialDirectoryRow(
                    indexBadge: String(format: "%02d", entry.index + 1),
                    title: hole.title,
                    subtitle: hole.conceptTag,
                    isSelected: isSelected
                ) {
                    selectHole(hole.id, closeCompactDrawer: true)
                } trailing: {
                    if isSolved {
                        Circle()
                            .fill(palette.verified)
                            .frame(width: 8, height: 8)
                            .accessibilityLabel("已验证通过")
                    }
                }
            }
        }
    }

    private func directoryEmptySearchNotice(message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.title3)
                .foregroundStyle(palette.mutedInk)
            Text(message)
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 12)
    }

    private func filteredNodes(in clusterId: String, query: String) -> [TypeclassNode] {
        let base = cachedNodesByCluster[clusterId] ?? []
        guard !query.isEmpty else { return base }
        return base.filter { node in
            node.id.lowercased().contains(query)
                || (node.zhSubtitle?.lowercased().contains(query) ?? false)
                || node.module.lowercased().contains(query)
                || node.kindShort.lowercased().contains(query)
                || node.intuition.lowercased().contains(query)
        }
    }

    // MARK: - Stage 1: Spacious Locked-120fps Algebraic Lattice + Full-Width Editorial Inspector

    @ViewBuilder
    private var latticeDetailWorkspace: some View {
        if dataset.nodes.isEmpty {
            emptyStateView(
                icon: "point.3.connected.trianglepath.dotted",
                title: "正在加载 Typeclassopedia 代数图谱",
                subtitle: "20 个核心类型类、4 大代数族群与 15 道 Typed Holes 推导挑战即将就绪。"
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Full-width spacious iPad Algebraic Lattice Stage
                    latticeStageContainer

                    // Rich Editorial Inspector directly below the canvas (full detail width)
                    if let node = selectedNode {
                        nodeEditorialInspector(node: node)
                            .frame(maxWidth: EditorialMetrics.breakoutMaxWidth, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
                .padding(.horizontal, horizontalSizeClass == .regular ? 24 : 14)
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
        }
    }

    private var latticeStageContainer: some View {
        let stageHeight: CGFloat = horizontalSizeClass == .regular ? 540 : 390

        return VStack(spacing: 0) {
            ZStack {
                interactiveLatticeCanvas
                    .frame(maxWidth: .infinity)
                    .frame(height: stageHeight)

                // Top-left subtle legend & focus status pill
                VStack {
                    HStack(alignment: .top, spacing: 10) {
                        floatingLegendBar
                        Spacer(minLength: 8)
                        floatingCanvasControlsBar
                    }
                    .padding(12)

                    Spacer()

                    // Bottom-right subtle gesture status indicator when zoomed
                    if zoomScale > 1.02 || panOffset != .zero {
                        HStack {
                            Spacer()
                            Text("拖动平移画布 · 双击自适应全览")
                                .font(EditorialFonts.monoBadge)
                                .foregroundStyle(palette.secondaryInk)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(palette.folio.opacity(0.92))
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(palette.hairline, lineWidth: 0.75)
                                )
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                        .allowsHitTesting(false)
                    }
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.folio)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.5 : 1)
        )
    }

    private var floatingLegendBar: some View {
        HStack(spacing: 10) {
            legendKeyItem(color: palette.accent, dashed: false, label: "超类继承")
            legendKeyItem(color: palette.warn, dashed: true, label: "概念关联")
            if let node = selectedNode, horizontalSizeClass == .regular {
                Rectangle()
                    .fill(palette.hairline)
                    .frame(width: 1, height: 12)
                    .accessibilityHidden(true)
                Text("焦点 \(node.id)")
                    .font(EditorialFonts.monoBadge)
                    .fontWeight(.semibold)
                    .foregroundStyle(palette.accent)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(
            Capsule(style: .continuous)
                .fill(palette.folio.opacity(0.94))
                .shadow(color: Color.black.opacity(palette.isDark ? 0.30 : 0.07), radius: 8, y: 2)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.25 : 0.75)
        )
    }

    private func legendKeyItem(color: Color, dashed: Bool, label: String) -> some View {
        HStack(spacing: 5) {
            if dashed {
                HStack(spacing: 2) {
                    Capsule().fill(color).frame(width: 4.5, height: 2)
                    Capsule().fill(color).frame(width: 4.5, height: 2)
                    Capsule().fill(color).frame(width: 4.5, height: 2)
                }
                .accessibilityHidden(true)
            } else {
                Capsule()
                    .fill(color)
                    .frame(width: 16, height: 2.2)
                    .accessibilityHidden(true)
            }
            Text(label)
                .font(EditorialFonts.monoBadge)
                .foregroundStyle(palette.secondaryInk)
        }
    }

    private var floatingCanvasControlsBar: some View {
        HStack(spacing: 4) {
            // Fit Viewport
            Button {
                resetGraphViewport()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up.left.and.down.right.magnifyingglass")
                        .font(.caption2.weight(.semibold))
                    if horizontalSizeClass == .regular {
                        Text("自适应")
                            .font(EditorialFonts.monoBadge)
                    }
                }
                .foregroundStyle(palette.ink)
                .padding(.horizontal, 8)
                .frame(height: 30)
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel("自适应缩放至全览")

            controlBarDivider

            // Zoom Out
            Button {
                adjustZoom(by: -0.25)
            } label: {
                Image(systemName: "minus")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(zoomScale <= Self.minZoom + 0.01 ? palette.mutedInk : palette.ink)
                    .frame(width: 28, height: 30)
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(zoomScale <= Self.minZoom + 0.01)
            .hoverEffect(.highlight)
            .accessibilityLabel("缩小类型类图谱")

            Text("\(Int((effectiveZoom * 100).rounded()))%")
                .font(EditorialFonts.monoNumeral)
                .foregroundStyle(palette.secondaryInk)
                .frame(minWidth: 40)
                .accessibilityLabel("缩放比例 \(Int((effectiveZoom * 100).rounded()))%")

            // Zoom In
            Button {
                adjustZoom(by: 0.25)
            } label: {
                Image(systemName: "plus")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(zoomScale >= Self.maxZoom - 0.01 ? palette.mutedInk : palette.ink)
                    .frame(width: 28, height: 30)
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(zoomScale >= Self.maxZoom - 0.01)
            .hoverEffect(.highlight)
            .accessibilityLabel("放大类型类图谱")

            controlBarDivider

            // Lineage Focus / Show All toggle
            Button {
                if reduceMotion {
                    highlightLineageOnly.toggle()
                } else {
                    withAnimation(.easeOut(duration: 0.16)) {
                        highlightLineageOnly.toggle()
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: highlightLineageOnly ? "scope" : "square.grid.2x2")
                        .font(.caption2.weight(.semibold))
                    Text(highlightLineageOnly ? "高亮血缘" : "显示全部")
                        .font(EditorialFonts.monoBadge)
                        .fontWeight(.semibold)
                }
                .foregroundStyle(
                    highlightLineageOnly
                        ? (palette.isDark ? Color(hex: "#0F1115") : Color(hex: "#FCFBF8"))
                        : palette.secondaryInk
                )
                .padding(.horizontal, 9)
                .frame(height: 28)
                .background(
                    Capsule(style: .continuous)
                        .fill(highlightLineageOnly ? palette.accent : palette.linen)
                )
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel(highlightLineageOnly ? "当前仅高亮选中血缘，轻点切换为显示全部" : "当前显示全部节点，轻点切换为高亮选中血缘")
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(
            Capsule(style: .continuous)
                .fill(palette.folio.opacity(0.95))
                .shadow(color: Color.black.opacity(palette.isDark ? 0.32 : 0.08), radius: 10, y: 2)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.25 : 0.75)
        )
    }

    private var controlBarDivider: some View {
        Rectangle()
            .fill(palette.hairline)
            .frame(width: 1, height: 16)
            .accessibilityHidden(true)
    }

    // MARK: - Locked-120fps Pure-GPU Interactive Lattice Canvas

    private var interactiveLatticeCanvas: some View {
        GeometryReader { geo in
            let availW = max(geo.size.width - 32, 200)
            let availH = max(geo.size.height - 56, 180)
            let fitScale = max(0.22, min(availW / Self.logicalWidth, availH / Self.logicalHeight))
            let combinedScale = fitScale * effectiveZoom
            let panEnabled = zoomScale > 1.02 || panOffset != .zero

            let magnificationGesture = MagnifyGesture()
                .updating($liveMagnification) { value, state, _ in
                    state = value.magnification
                }
                .onEnded { value in
                    let nextZoom = min(max(zoomScale * value.magnification, Self.minZoom), Self.maxZoom)
                    zoomScale = nextZoom
                    if nextZoom <= 1.02 {
                        panOffset = .zero
                    } else {
                        panOffset = clampedPan(panOffset, viewport: geo.size, fitScale: fitScale, zoom: nextZoom)
                    }
                }

            let dragGesture = DragGesture(minimumDistance: 6)
                .updating($livePanOffset) { value, state, _ in
                    state = value.translation
                }
                .onEnded { value in
                    let proposed = CGSize(
                        width: panOffset.width + value.translation.width,
                        height: panOffset.height + value.translation.height
                    )
                    panOffset = clampedPan(proposed, viewport: geo.size, fitScale: fitScale, zoom: zoomScale)
                }

            ZStack {
                // Calm archival canvas paper backdrop
                palette.canvas.opacity(palette.isDark ? 0.55 : 0.65)

                // Single 1160 × 680 logical coordinate container scaled purely on GPU
                ZStack(alignment: .topLeading) {
                    // Layer 1: Metal-cached Canvas (4 cluster frames + 21 cubic Bezier directed edges)
                    LatticeEdgesCanvasLayer(
                        clusters: dataset.clusters,
                        edgeGeometries: cachedEdgeGeometries,
                        selectedId: selectedNode?.id,
                        ancestors: cachedAncestors,
                        descendants: cachedDescendants,
                        highlightLineageOnly: highlightLineageOnly,
                        palette: palette
                    )
                    .frame(width: Self.logicalWidth, height: Self.logicalHeight)
                    .drawingGroup()
                    .allowsHitTesting(false)

                    // Layer 2: 20 crisp interactive editorial node cards positioned at native 1160 × 680 coordinates
                    ForEach(dataset.nodes) { node in
                        latticeNodeCard(node: node)
                            .position(x: CGFloat(node.x), y: CGFloat(node.y))
                    }
                }
                .frame(width: Self.logicalWidth, height: Self.logicalHeight)
                .scaleEffect(combinedScale, anchor: .center)
                .offset(
                    x: effectivePan.width,
                    y: effectivePan.height + 16
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .contentShape(Rectangle())
            .simultaneousGesture(magnificationGesture)
            .highPriorityGesture(dragGesture, including: panEnabled ? .all : .subviews)
            .onTapGesture(count: 2) {
                resetGraphViewport()
            }
            .onAppear {
                lastViewportSize = geo.size
            }
            .onChange(of: geo.size) { _, newSize in
                lastViewportSize = newSize
            }
        }
    }

    // MARK: - Interactive Editorial Node Card (`142 × 60pt` Logical)

    private func latticeNodeCard(node: TypeclassNode) -> some View {
        let isSelected = selectedNode?.id == node.id
        let isDirectSuper = cachedDirectSuperclasses.contains(node.id)
        let isDirectSub = cachedDirectSubclasses.contains(node.id)
        let isAncestor = cachedAncestors.contains(node.id)
        let isDescendant = cachedDescendants.contains(node.id)
        let isCompanion = cachedCompanions.contains(node.id)
        let isRelated = isSelected || isAncestor || isDescendant || isCompanion

        let tintFill: Color = {
            if isSelected { return palette.accentTint }
            if isAncestor { return palette.accentTint.opacity(0.62) }
            if isDescendant { return palette.verifiedTint.opacity(0.75) }
            if isCompanion { return palette.warnTint.opacity(0.75) }
            return Color.clear
        }()

        let borderColor: Color = {
            if isSelected { return palette.accent }
            if isAncestor { return palette.accent.opacity(isDirectSuper ? 0.90 : 0.55) }
            if isDescendant { return palette.verified.opacity(isDirectSub ? 0.90 : 0.55) }
            if isCompanion { return palette.warn.opacity(0.78) }
            return palette.structuralRule.opacity(palette.isHighContrast ? 0.72 : 0.45)
        }()

        let borderWidth: CGFloat = {
            if isSelected { return 2.2 }
            if isDirectSuper || isDirectSub || isCompanion { return 1.4 }
            if isAncestor || isDescendant { return 1.15 }
            return 1.0
        }()

        let relationPip: (text: String, color: Color)? = {
            if isSelected { return nil }
            if isDirectSuper { return ("父类", palette.accent) }
            if isDirectSub { return ("子类", palette.verified) }
            if isAncestor { return ("祖先", palette.accent.opacity(0.85)) }
            if isDescendant { return ("后代", palette.verified.opacity(0.85)) }
            if isCompanion { return ("关联", palette.warn) }
            return nil
        }()

        let relationAccessibility: String = {
            if isSelected { return "当前选中节点" }
            if isDirectSuper { return "\(selectedNode?.id ?? "") 的直接超类" }
            if isDirectSub { return "\(selectedNode?.id ?? "") 的直接子类" }
            if isAncestor { return "\(selectedNode?.id ?? "") 的祖先超类" }
            if isDescendant { return "\(selectedNode?.id ?? "") 的后代子类" }
            if isCompanion { return "\(selectedNode?.id ?? "") 的概念关联" }
            return "未关联"
        }()

        let cardOpacity: Double = {
            if !highlightLineageOnly || selectedNode == nil || isRelated {
                return 1.0
            }
            return 0.42
        }()

        return Button {
            selectNode(node.id, focusOnCanvas: false, closeCompactDrawer: false)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                // Top row: Monospace bold Typeclass Name + compact Kind pill
                HStack(alignment: .center, spacing: 4) {
                    Text(node.id)
                        .font(.system(size: 13.0, weight: isSelected ? .bold : .semibold, design: .monospaced))
                        .foregroundStyle(isSelected ? palette.accent : palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .layoutPriority(1)

                    Spacer(minLength: 2)

                    Text(Self.compactCardKind(node.kindShort))
                        .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(isSelected ? palette.accent : palette.mutedInk)
                        .lineLimit(1)
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 1.5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? palette.accent.opacity(0.14) : palette.linen)
                        )
                }

                // Bottom row: Crisp Chinese subtitle + optional lineage relationship pip
                HStack(alignment: .center, spacing: 4) {
                    Text(node.zhSubtitle ?? node.module)
                        .font(.system(size: 10.5, weight: .medium, design: .default))
                        .foregroundStyle(isSelected ? palette.ink : palette.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)

                    Spacer(minLength: 2)

                    if let pip = relationPip {
                        Text(pip.text)
                            .font(.system(size: 8.5, weight: .semibold, design: .default))
                            .foregroundStyle(pip.color)
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1.5)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(pip.color.opacity(0.14))
                            )
                    } else if isSelected {
                        Circle()
                            .fill(palette.accent)
                            .frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(width: Self.nodeCardWidth, height: Self.nodeCardHeight, alignment: .leading)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(palette.folio)
                    if tintFill != .clear {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(tintFill)
                    }
                }
                .shadow(
                    color: isSelected
                        ? palette.accent.opacity(palette.isDark ? 0.34 : 0.22)
                        : Color.black.opacity(palette.isDark ? 0.22 : 0.05),
                    radius: isSelected ? 10 : 3,
                    y: isSelected ? 3 : 1
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: borderWidth)
            )
            .opacity(cardOpacity)
        }
        .buttonStyle(.plain)
        .hoverEffect(.lift)
        .accessibilityLabel("\(node.id)，\(node.zhSubtitle ?? "")，种类 \(node.kind)，所属族群 \(repository.typeclassClustersById[node.cluster]?.labelZh ?? node.cluster)")
        .accessibilityValue(relationAccessibility)
        .accessibilityHint("轻点查看 \(node.id) 的范畴桥梁、核心定义、代数定律与典型实例")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    // MARK: - Rich Scrollable Editorial Inspector (Full Detail Width Below Canvas)

    private func nodeEditorialInspector(node: TypeclassNode) -> some View {
        let cluster = repository.typeclassClustersById[node.cluster]

        return VStack(alignment: .leading, spacing: 20) {
            // 1. Header Plate with Quick Cross-Module Jump Actions
            VStack(alignment: .leading, spacing: 14) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) {
                        inspectorTitleBlock(node: node, cluster: cluster)
                        Spacer(minLength: 12)
                        inspectorActionButtons(node: node)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        inspectorTitleBlock(node: node, cluster: cluster)
                        inspectorActionButtons(node: node)
                    }
                }

                // 2. Intuition + Category Theory Bridge Callout
                if horizontalSizeClass == .regular {
                    HStack(alignment: .top, spacing: 14) {
                        intuitionCard(node: node)
                        if let bridge = node.categoryBridge, !bridge.isEmpty {
                            categoryBridgeCard(bridge: bridge)
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        intuitionCard(node: node)
                        if let bridge = node.categoryBridge, !bridge.isEmpty {
                            categoryBridgeCard(bridge: bridge)
                        }
                    }
                }

                // 3. Interactive Lineage Chips (Superclasses / Subclasses / Companions)
                if !node.superclasses.isEmpty || !node.subclasses.isEmpty || !(node.companions?.isEmpty ?? true) {
                    lineageChipsPlate(node: node)
                }
            }
            .padding(horizontalSizeClass == .regular ? 22 : 16)
            .background(palette.folio, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.5 : 1)
            )

            // 4. Core Signature & Minimal Complete Definition (Syntax-Highlighted CodePlateView)
            VStack(alignment: .leading, spacing: 12) {
                EditorialSectionHeader(
                    eyebrow: "CLASS DEFINITION & MINIMAL PRAGMA",
                    title: "核心签名与最小完整定义",
                    subtitle: "模块 \(node.module) · \(node.kind)"
                )

                CodePlateView(
                    title: "\(node.id) 核心类定义",
                    code: node.coreSignature,
                    typeSignature: "type \(node.id) :: \(node.kind)",
                    languageLabel: "Haskell"
                )

                CodePlateView(
                    title: "最小完整定义（MINIMAL Pragma）",
                    code: node.minimalDefinition,
                    description: "编写自定义 \(node.id) 实例时，至少实现上述组合之一，其余方法可由标准库默认推导。",
                    languageLabel: "Haskell"
                )
            }

            // 5. Algebraic Laws (2-Column Grid on Regular / Stacked on Compact)
            if !node.laws.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    EditorialSectionHeader(
                        eyebrow: "ALGEBRAIC LAWS · \(node.laws.count) 条公理",
                        title: "必须满足的代数定律",
                        subtitle: "Haskell 类型类不是纯语法接口——实例必须遵守以下等式公理，才能安全参与等式推理与编译器融合优化。"
                    )

                    let columns = horizontalSizeClass == .regular
                        ? [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
                        : [GridItem(.flexible())]

                    LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                        ForEach(Array(node.laws.enumerated()), id: \.element.id) { idx, law in
                            lawFormulaCard(index: idx + 1, law: law)
                        }
                    }
                }
            }

            // 6. Canonical Instances (2-Column Grid on Regular / Stacked on Compact)
            if !node.instances.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    EditorialSectionHeader(
                        eyebrow: "CANONICAL INSTANCES · \(node.instances.count) 个典型实例",
                        title: "标准库典型实例",
                        subtitle: "观察同一套抽象接口如何在不同数据结构与效应上下文中呈现一致的代数语义。"
                    )

                    let columns = horizontalSizeClass == .regular
                        ? [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
                        : [GridItem(.flexible())]

                    LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                        ForEach(node.instances) { inst in
                            instanceCard(inst: inst)
                        }
                    }
                }
            }
        }
    }

    private func inspectorTitleBlock(node: TypeclassNode, cluster: TypeclassCluster?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if let cluster {
                        EditorialBadge("\(cluster.labelZh) · \(cluster.labelEn)", tone: .accent)
                    }
                    EditorialBadge(node.kind, tone: .neutral)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(node.id)
                    .font(EditorialFonts.chapterTitle)
                    .foregroundStyle(palette.ink)

                if let zh = node.zhSubtitle, !zh.isEmpty {
                    Text(zh)
                        .font(EditorialFonts.subheading)
                        .foregroundStyle(palette.accent)
                }
            }

            HStack(spacing: 8) {
                Label(node.module, systemImage: "shippingbox")
                    .font(EditorialFonts.codeCaption)
                    .foregroundStyle(palette.secondaryInk)

                Text("·")
                    .foregroundStyle(palette.mutedInk)

                Text(node.chapterLabel)
                    .font(EditorialFonts.footnote)
                    .foregroundStyle(palette.mutedInk)
                    .lineLimit(1)
            }
        }
    }

    private func inspectorActionButtons(node: TypeclassNode) -> some View {
        HStack(spacing: 8) {
            Button {
                store.jumpToChapter(node.chapterId)
            } label: {
                Label("跳至第 \(String(format: "%02d", node.chapterId)) 章", systemImage: "book.closed")
            }
            .buttonStyle(EditorialPrimaryButtonStyle(compact: true))
            .accessibilityLabel("跳转至\(node.chapterLabel)")

            Button {
                store.jumpToHackage(query: node.id)
            } label: {
                Label("在 Hackage 速查", systemImage: "books.vertical")
            }
            .buttonStyle(EditorialOutlineButtonStyle(compact: true, tint: palette.accent))
            .accessibilityLabel("在 Hackage 速查中搜索 \(node.id)")
        }
    }

    private func intuitionCard(node: TypeclassNode) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("直观解释 · INTUITION")
                .font(EditorialFonts.monoBadge)
                .foregroundStyle(palette.secondaryInk)

            Text(node.intuition)
                .font(EditorialFonts.bodyProse)
                .foregroundStyle(palette.ink)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.canvas.opacity(palette.isDark ? 0.55 : 0.72), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 0.75)
        )
    }

    private func categoryBridgeCard(bridge: String) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Rectangle()
                .fill(palette.accent)
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 6) {
                Label("范畴论桥梁 · CATEGORY BRIDGE", systemImage: "function")
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(palette.accent)

                Text(bridge)
                    .font(EditorialFonts.bodyProse)
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.accentTint.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(palette.accent.opacity(palette.isHighContrast ? 0.55 : 0.24), lineWidth: 0.75)
        )
    }

    private func lineageChipsPlate(node: TypeclassNode) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if !node.superclasses.isEmpty {
                relationChipRow(title: "直接超类", icon: "arrow.up.circle", ids: node.superclasses, tone: .accent)
            }
            if !node.subclasses.isEmpty {
                relationChipRow(title: "直接子类", icon: "arrow.down.circle", ids: node.subclasses, tone: .verified)
            }
            if let companions = node.companions, !companions.isEmpty {
                relationChipRow(title: "概念关联", icon: "link", ids: companions, tone: .warn)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.linen.opacity(palette.isDark ? 0.45 : 0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 0.75)
        )
    }

    private func relationChipRow(title: String, icon: String, ids: [String], tone: EditorialBadgeTone) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Label(title, systemImage: icon)
                .font(EditorialFonts.monoBadge)
                .foregroundStyle(palette.secondaryInk)
                .frame(width: 78, alignment: .leading)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ids, id: \.self) { targetId in
                        let zh = repository.typeclassNodesById[targetId]?.zhSubtitle
                        Button {
                            selectNode(targetId, focusOnCanvas: true, closeCompactDrawer: false)
                        } label: {
                            EditorialBadge(
                                zh.map { "\(targetId) · \($0)" } ?? targetId,
                                tone: tone
                            )
                        }
                        .buttonStyle(.plain)
                        .hoverEffect(.highlight)
                        .accessibilityLabel("切换焦点至\(title) \(targetId)")
                    }
                }
            }
        }
    }

    private func lawFormulaCard(index: Int, law: TypeclassLaw) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(String(format: "LAW %02d", index))
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(palette.accentTint, in: RoundedRectangle(cornerRadius: 4, style: .continuous))

                Text(law.name)
                    .font(EditorialFonts.cardTitle)
                    .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                Text(HaskellSyntaxHighlighter.highlight(law.equation, highContrast: palette.isHighContrast))
                    .font(EditorialFonts.codeInline)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.codeWell, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text(law.explanation)
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.folio, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 0.75)
        )
    }

    private func instanceCard(inst: TypeclassInstanceNote) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(inst.typeName)
                .font(EditorialFonts.codeBody)
                .fontWeight(.semibold)
                .foregroundStyle(palette.ink)

            Text(inst.behavior)
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            if let example = inst.example, !example.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    Text(HaskellSyntaxHighlighter.highlight(example, highContrast: palette.isHighContrast))
                        .font(EditorialFonts.codeCaption)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.codeWell, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.folio, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 0.75)
        )
    }

    // MARK: - Stage 2: 15-Challenge Typed Holes (`_`) Unification Workbench

    @ViewBuilder
    private var typedHolesDetailWorkspace: some View {
        if dataset.typedHoles.isEmpty {
            emptyStateView(
                icon: "questionmark.square.dashed",
                title: "正在加载 Typed Holes 推导台",
                subtitle: "15 道 Hindley-Milner 类型统一推导挑战即将就绪。"
            )
        } else if let hole = activeHole {
            ScrollView {
                typedHoleDetailContent(hole: hole)
                    .frame(maxWidth: EditorialMetrics.breakoutMaxWidth, alignment: .leading)
                    .padding(.horizontal, horizontalSizeClass == .regular ? 28 : 16)
                    .padding(.vertical, 22)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private func typedHoleDetailContent(hole: TypedHoleChallenge) -> some View {
        let selectedCandidateId = selectedCandidateByHole[hole.id]
        let selectedCandidate = hole.candidates.first(where: { $0.id == selectedCandidateId })
        let isSolved = store.solvedHoleIds.contains(hole.id)

        return VStack(alignment: .leading, spacing: 20) {
            // Header with Concept Tag, Inferred Type, Solved Status & Lattice Jump
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    holeHeaderBlock(hole: hole, isSolved: isSolved)
                    Spacer(minLength: 8)
                    holeQuickActions(hole: hole)
                }

                VStack(alignment: .leading, spacing: 10) {
                    holeHeaderBlock(hole: hole, isSolved: isSolved)
                    holeQuickActions(hole: hole)
                }
            }

            // Highlighted Expression Plate (`exprBefore` + accented `_` + `exprAfter`)
            holeExpressionPlate(hole: hole, selectedCandidate: selectedCandidate)

            // 2-Column Adaptive Studio (Candidates + Result | GHC Diagnostic + Unification Timeline)
            if horizontalSizeClass == .regular {
                HStack(alignment: .top, spacing: 20) {
                    VStack(alignment: .leading, spacing: 16) {
                        candidateSelectorCard(hole: hole, selectedCandidate: selectedCandidate)
                        if let candidate = selectedCandidate {
                            candidateEvaluationCard(candidate: candidate)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 16) {
                        ghcDiagnosticPlate(hole: hole)
                        unificationTimelineCard(hole: hole)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                candidateSelectorCard(hole: hole, selectedCandidate: selectedCandidate)
                if let candidate = selectedCandidate {
                    candidateEvaluationCard(candidate: candidate)
                }
                ghcDiagnosticPlate(hole: hole)
                unificationTimelineCard(hole: hole)
            }
        }
    }

    private func holeHeaderBlock(hole: TypedHoleChallenge, isSolved: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    EditorialBadge(hole.conceptTag, tone: .accent, systemImage: "questionmark.square.dashed")
                    EditorialBadge("_ :: \(hole.inferredHoleType)", tone: .neutral)
                    if isSolved {
                        EditorialBadge("已验证通过", tone: .verified, systemImage: "checkmark.circle.fill")
                    }
                }
            }

            Text(hole.title)
                .font(EditorialFonts.chapterTitle)
                .foregroundStyle(palette.ink)
        }
    }

    private func holeQuickActions(hole: TypedHoleChallenge) -> some View {
        HStack(spacing: 8) {
            if let relatedTC = hole.relatedTypeclass, repository.typeclassNodesById[relatedTC] != nil {
                Button {
                    store.selectedTypeclassId = relatedTC
                    activeTab = .lattice
                } label: {
                    Label("在图谱查看 \(relatedTC)", systemImage: "point.3.connected.trianglepath.dotted")
                }
                .buttonStyle(EditorialOutlineButtonStyle(compact: true, tint: palette.accent))
                .accessibilityLabel("切换到类型类图谱并查看 \(relatedTC)")
            }

            if let relatedTC = hole.relatedTypeclass {
                Button {
                    store.jumpToHackage(query: relatedTC)
                } label: {
                    Label("Hackage 速查", systemImage: "books.vertical")
                }
                .buttonStyle(EditorialOutlineButtonStyle(compact: true))
                .accessibilityLabel("在 Hackage 中检索 \(relatedTC)")
            }
        }
    }

    private func holeExpressionPlate(hole: TypedHoleChallenge, selectedCandidate: TypedHoleCandidate?) -> some View {
        let holeText = selectedCandidate?.code ?? hole.holeDisplay
        let holeAccent: Color = {
            guard let candidate = selectedCandidate else { return palette.warn }
            return candidate.isValid ? palette.verified : palette.fault
        }()
        let filledExpression = "\(hole.exprBefore)\(holeText)\(hole.exprAfter)"

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(holeAccent)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)

                    Text(
                        selectedCandidate == nil
                            ? "TYPED HOLE EXPRESSION"
                            : (selectedCandidate?.isValid == true ? "UNIFIED EXPRESSION · VALID" : "GHC TYPE MISMATCH")
                    )
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(holeAccent)
                }

                Spacer()

                if selectedCandidate != nil {
                    Button {
                        if reduceMotion {
                            selectedCandidateByHole.removeValue(forKey: hole.id)
                        } else {
                            withAnimation(.easeOut(duration: 0.16)) {
                                selectedCandidateByHole.removeValue(forKey: hole.id)
                            }
                        }
                    } label: {
                        Label("恢复 _ 空洞", systemImage: "arrow.counterclockwise")
                            .font(EditorialFonts.codeCaption)
                            .foregroundStyle(palette.codeMuted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .hoverEffect(.highlight)
                    .accessibilityLabel("重置表达式为空洞占位符")
                }

                Button {
                    UIPasteboard.general.string = filledExpression
                    didCopyHoleExpression = true
                    Task {
                        try? await Task.sleep(nanoseconds: 1_500_000_000)
                        await MainActor.run { didCopyHoleExpression = false }
                    }
                } label: {
                    Label(didCopyHoleExpression ? "已复制" : "复制", systemImage: didCopyHoleExpression ? "checkmark" : "doc.on.doc")
                        .font(EditorialFonts.codeCaption)
                        .foregroundStyle(didCopyHoleExpression ? palette.codeAccent : palette.codeMuted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("复制当前空洞表达式")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.035))

            Rectangle()
                .fill(Color.white.opacity(0.10))
                .frame(height: 1)

            ScrollView(.horizontal, showsIndicators: true) {
                HStack(alignment: .center, spacing: 0) {
                    if !hole.exprBefore.isEmpty {
                        Text(HaskellSyntaxHighlighter.highlight(hole.exprBefore, highContrast: palette.isHighContrast))
                            .font(.system(.title3, design: .monospaced))
                            .fixedSize(horizontal: true, vertical: false)
                    }

                    Text(holeText)
                        .font(.system(.title3, design: .monospaced).weight(.bold))
                        .foregroundStyle(Color(hex: "#FCFBF8"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(holeAccent.opacity(0.30))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(holeAccent, lineWidth: 1.75)
                        )
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 3)

                    if !hole.exprAfter.isEmpty {
                        Text(HaskellSyntaxHighlighter.highlight(hole.exprAfter, highContrast: palette.isHighContrast))
                            .font(.system(.title3, design: .monospaced))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.codeWell, in: RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                .strokeBorder(holeAccent.opacity(0.55), lineWidth: 1.25)
        )
        .draggable(filledExpression)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Typed Hole 表达式：\(filledExpression)，空洞推断类型 \(hole.inferredHoleType)")
    }

    private func candidateSelectorCard(hole: TypedHoleChallenge, selectedCandidate: TypedHoleCandidate?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            EditorialSectionHeader(
                eyebrow: "TEST CANDIDATE TERMS",
                title: "选择候选表达式填入 `_` 检验类型统一",
                subtitle: "轻点任一候选项：合法项立即展示求值结果，非法项展示真实 GHC 报错诊断。"
            )

            VStack(alignment: .leading, spacing: 10) {
                ForEach(hole.candidates) { candidate in
                    let isChosen = selectedCandidate?.id == candidate.id

                    let cardFill: Color = {
                        guard isChosen else { return palette.canvas.opacity(palette.isDark ? 0.45 : 0.65) }
                        return candidate.isValid ? palette.verifiedTint : palette.faultTint
                    }()

                    let borderColor: Color = {
                        guard isChosen else { return palette.hairline }
                        return candidate.isValid ? palette.verified : palette.fault
                    }()

                    Button {
                        testCandidate(candidate, for: hole)
                    } label: {
                        HStack(alignment: .center, spacing: 12) {
                            Image(systemName: isChosen ? (candidate.isValid ? "checkmark.circle.fill" : "xmark.octagon.fill") : "circle")
                                .font(.title3)
                                .foregroundStyle(
                                    isChosen
                                        ? (candidate.isValid ? palette.verified : palette.fault)
                                        : palette.mutedInk
                                )

                            VStack(alignment: .leading, spacing: 4) {
                                Text(candidate.code)
                                    .font(EditorialFonts.codeBody)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(palette.ink)
                                    .multilineTextAlignment(.leading)

                                Text(":: \(candidate.typeSignature)")
                                    .font(EditorialFonts.codeCaption)
                                    .foregroundStyle(palette.secondaryInk)
                                    .multilineTextAlignment(.leading)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            if isChosen {
                                EditorialBadge(
                                    candidate.isValid ? "类型匹配" : "类型冲突",
                                    tone: candidate.isValid ? .verified : .fault
                                )
                            } else {
                                Text("检验")
                                    .font(EditorialFonts.monoBadge)
                                    .foregroundStyle(palette.accent)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(palette.accentTint, in: Capsule())
                            }
                        }
                        .padding(14)
                        .background(cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(borderColor, lineWidth: isChosen ? 1.5 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .hoverEffect(.highlight)
                    .accessibilityLabel("候选表达式 \(candidate.code)，类型 \(candidate.typeSignature)")
                    .accessibilityValue(isChosen ? (candidate.isValid ? "类型统一通过" : "类型不匹配") : "未检验")
                    .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : [.isButton])
                }
            }
        }
        .padding(16)
        .background(palette.folio, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 1)
        )
    }

    private func candidateEvaluationCard(candidate: TypedHoleCandidate) -> some View {
        let accent = candidate.isValid ? palette.verified : palette.fault
        let tint = candidate.isValid ? palette.verifiedTint : palette.faultTint

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: candidate.isValid ? "checkmark.seal.fill" : "exclamationmark.octagon.fill")
                    .font(.headline)
                    .foregroundStyle(accent)

                Text(candidate.isValid ? "Hindley-Milner 类型统一成功" : "GHC 类型检查拒绝此候选项")
                    .font(EditorialFonts.cardTitle)
                    .foregroundStyle(accent)

                Spacer()
            }

            if candidate.isValid, let evalResult = candidate.evalResult, !evalResult.isEmpty {
                HStack(spacing: 10) {
                    Text("⇒ 求值结果")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(palette.verified)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(palette.verifiedTint, in: RoundedRectangle(cornerRadius: 4, style: .continuous))

                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(evalResult)
                            .font(EditorialFonts.codeBody)
                            .fontWeight(.semibold)
                            .foregroundStyle(palette.ink)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.folio, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(palette.verified.opacity(0.45), lineWidth: 1)
                )
            }

            if !candidate.isValid, let ghcError = candidate.ghcError, !ghcError.isEmpty {
                ScrollView(.horizontal, showsIndicators: true) {
                    Text(ghcError)
                        .font(EditorialFonts.codeCaption)
                        .foregroundStyle(Color(hex: "#F19595"))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: false)
                        .lineSpacing(4)
                        .padding(12)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.codeWell, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(palette.fault.opacity(0.6), lineWidth: 1)
                )
            }

            Text(candidate.explanation)
                .font(EditorialFonts.bodyProse)
                .foregroundStyle(palette.ink)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(accent.opacity(0.55), lineWidth: 1.25)
        )
    }

    private func ghcDiagnosticPlate(hole: TypedHoleChallenge) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "terminal.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.codeAccent)
                Text("GHC Typed Hole 编译器诊断输出")
                    .font(EditorialFonts.codeCaption)
                    .fontWeight(.semibold)
                    .foregroundStyle(palette.codeInk)
                Spacer()
                Text("GHC 9.10")
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(palette.codeMuted)
            }

            ScrollView(.horizontal, showsIndicators: true) {
                Text(hole.ghcHoleDiagnostic)
                    .font(EditorialFonts.codeCaption)
                    .foregroundStyle(palette.codeInk.opacity(0.92))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: false)
                    .lineSpacing(4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(palette.codeWell, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(palette.structuralRule, lineWidth: 1)
        )
    }

    private func unificationTimelineCard(hole: TypedHoleChallenge) -> some View {
        let total = hole.unificationSteps.count
        let defaultRevealed = store.solvedHoleIds.contains(hole.id) ? total : min(1, total)
        let revealedCount = min(revealedStepsCountByHole[hole.id] ?? defaultRevealed, total)

        return VStack(alignment: .leading, spacing: 14) {
            EditorialSectionHeader(
                eyebrow: "UNIFICATION DERIVATION",
                title: "逐步类型统一推导（\(revealedCount) / \(total)）",
                subtitle: "逐步观察 Hindley-Milner 如何从外层上下文与函数签名收窄空洞 `_` 的精确类型。"
            ) {
                HStack(spacing: 6) {
                    if revealedCount < total {
                        Button {
                            updateRevealedSteps(for: hole.id, to: min(revealedCount + 1, total))
                        } label: {
                            Label("下一步", systemImage: "plus.circle")
                        }
                        .buttonStyle(EditorialPrimaryButtonStyle(compact: true))
                        .accessibilityLabel("揭示下一步类型统一推导")
                    }

                    Button {
                        let next = (revealedCount == total && total > 1) ? 1 : total
                        updateRevealedSteps(for: hole.id, to: next)
                    } label: {
                        Text(revealedCount == total ? "重头演练" : "显示全部")
                    }
                    .buttonStyle(EditorialOutlineButtonStyle(compact: true, tint: palette.accent))
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(hole.unificationSteps.prefix(revealedCount).enumerated()), id: \.element.id) { idx, step in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 4) {
                            Text("\(step.step)")
                                .font(EditorialFonts.monoNumeral)
                                .fontWeight(.bold)
                                .foregroundStyle(palette.isDark ? Color(hex: "#0F1115") : Color(hex: "#FCFBF8"))
                                .frame(width: 24, height: 24)
                                .background(palette.accent, in: Circle())

                            if idx < revealedCount - 1 {
                                Rectangle()
                                    .fill(palette.accent.opacity(0.32))
                                    .frame(width: 2)
                                    .frame(minHeight: 28)
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                EditorialBadge(step.source, tone: .accent)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    Text(step.constraint)
                                        .font(EditorialFonts.codeCaption)
                                        .fontWeight(.semibold)
                                        .foregroundStyle(palette.ink)
                                        .textSelection(.enabled)
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                            }

                            Text(step.detail)
                                .font(EditorialFonts.captionProse)
                                .foregroundStyle(palette.secondaryInk)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(palette.canvas.opacity(palette.isDark ? 0.50 : 0.72), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(palette.hairline, lineWidth: 0.75)
                        )
                    }
                }
            }
        }
        .padding(16)
        .background(palette.folio, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 1)
        )
    }

    // MARK: - Empty State (Zero Animation Loops)

    private func emptyStateView(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)

            Text(title)
                .font(EditorialFonts.subheading)
                .foregroundStyle(palette.ink)

            Text(subtitle)
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }

    // MARK: - Cache & Actions (Zero Work Inside Body)

    private func initializeIfNeeded() {
        if store.selectedTypeclassId == nil {
            store.selectedTypeclassId = repository.typeclassNodesById["Monad"]?.id ?? dataset.nodes.first?.id
        }
        if selectedHoleId == nil {
            selectedHoleId = dataset.typedHoles.first?.id
        }
        rebuildStaticGraphCaches()
        recomputeLineageCache(for: store.selectedTypeclassId)
    }

    private func rebuildStaticGraphCaches() {
        let nodesById = repository.typeclassNodesById
        cachedEdgeGeometries = LatticeEdgeRouter.buildGeometries(
            edges: dataset.edges,
            nodesById: nodesById,
            cardWidth: Self.nodeCardWidth,
            cardHeight: Self.nodeCardHeight
        )

        var grouped: [String: [TypeclassNode]] = [:]
        for node in dataset.nodes {
            grouped[node.cluster, default: []].append(node)
        }
        cachedNodesByCluster = grouped
    }

    private func recomputeLineageCache(for nodeId: String?) {
        let nodesById = repository.typeclassNodesById
        let resolvedId = nodeId ?? repository.typeclassNodesById["Monad"]?.id ?? dataset.nodes.first?.id
        guard let targetId = resolvedId, let node = nodesById[targetId] else {
            cachedAncestors = []
            cachedDescendants = []
            cachedDirectSuperclasses = []
            cachedDirectSubclasses = []
            cachedCompanions = []
            return
        }

        cachedDirectSuperclasses = Set(node.superclasses)
        cachedDirectSubclasses = Set(node.subclasses)
        cachedCompanions = Set(node.companions ?? [])

        var ancestors: Set<String> = []
        var supQueue: [String] = node.superclasses
        while let current = supQueue.popLast() {
            if ancestors.insert(current).inserted, let parent = nodesById[current] {
                supQueue.append(contentsOf: parent.superclasses)
            }
        }
        cachedAncestors = ancestors

        var descendants: Set<String> = []
        var subQueue: [String] = node.subclasses
        while let current = subQueue.popLast() {
            if descendants.insert(current).inserted, let child = nodesById[current] {
                subQueue.append(contentsOf: child.subclasses)
            }
        }
        cachedDescendants = descendants
    }

    private func selectNode(_ id: String, focusOnCanvas: Bool, closeCompactDrawer: Bool) {
        guard let node = repository.typeclassNodesById[id] else { return }

        let applySelection = {
            store.selectedTypeclassId = id
            if focusOnCanvas && zoomScale > 1.02 && lastViewportSize.width > 0 && lastViewportSize.height > 0 {
                let availW = max(lastViewportSize.width - 32, 200)
                let availH = max(lastViewportSize.height - 56, 180)
                let fitScale = max(0.22, min(availW / Self.logicalWidth, availH / Self.logicalHeight))
                let combinedScale = fitScale * zoomScale
                let dx = (Self.logicalWidth * 0.5 - CGFloat(node.x)) * combinedScale
                let dy = (Self.logicalHeight * 0.5 - CGFloat(node.y)) * combinedScale
                panOffset = clampedPan(CGSize(width: dx, height: dy), viewport: lastViewportSize, fitScale: fitScale, zoom: zoomScale)
            }
            if closeCompactDrawer {
                store.showDirectoryInCompact = false
            }
        }

        if reduceMotion {
            applySelection()
        } else {
            withAnimation(.easeOut(duration: 0.22)) {
                applySelection()
            }
        }
    }

    private func selectHole(_ id: String, closeCompactDrawer: Bool) {
        if reduceMotion {
            selectedHoleId = id
            if closeCompactDrawer {
                store.showDirectoryInCompact = false
            }
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                selectedHoleId = id
                if closeCompactDrawer {
                    store.showDirectoryInCompact = false
                }
            }
        }
    }

    private func testCandidate(_ candidate: TypedHoleCandidate, for hole: TypedHoleChallenge) {
        if reduceMotion {
            selectedCandidateByHole[hole.id] = candidate.id
        } else {
            withAnimation(.easeOut(duration: 0.18)) {
                selectedCandidateByHole[hole.id] = candidate.id
            }
        }

        if candidate.isValid {
            let isFirstSolve = !store.solvedHoleIds.contains(hole.id)
            store.markHoleSolved(hole.id)
            revealedStepsCountByHole[hole.id] = hole.unificationSteps.count
            if isFirstSolve {
                store.triggerCelebration("Typed Hole 验证通过：\(candidate.code) :: \(hole.inferredHoleType)")
            }
        }
    }

    private func updateRevealedSteps(for holeId: String, to count: Int) {
        if reduceMotion {
            revealedStepsCountByHole[holeId] = count
        } else {
            withAnimation(.easeOut(duration: 0.18)) {
                revealedStepsCountByHole[holeId] = count
            }
        }
    }

    private func adjustZoom(by delta: CGFloat) {
        let next = min(max(zoomScale + delta, Self.minZoom), Self.maxZoom)
        let apply = {
            zoomScale = next
            if next <= 1.02 {
                panOffset = .zero
            } else if lastViewportSize.width > 0 && lastViewportSize.height > 0 {
                let availW = max(lastViewportSize.width - 32, 200)
                let availH = max(lastViewportSize.height - 56, 180)
                let fitScale = max(0.22, min(availW / Self.logicalWidth, availH / Self.logicalHeight))
                panOffset = clampedPan(panOffset, viewport: lastViewportSize, fitScale: fitScale, zoom: next)
            }
        }

        if reduceMotion {
            apply()
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                apply()
            }
        }
    }

    private func resetGraphViewport() {
        if reduceMotion {
            zoomScale = 1.0
            panOffset = .zero
        } else {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                zoomScale = 1.0
                panOffset = .zero
            }
        }
    }

    private func clampedPan(_ proposed: CGSize, viewport: CGSize, fitScale: CGFloat, zoom: CGFloat) -> CGSize {
        let scaledW = Self.logicalWidth * fitScale * zoom
        let scaledH = Self.logicalHeight * fitScale * zoom
        let maxX = max(80, (scaledW - viewport.width) * 0.5 + 120)
        let maxY = max(60, (scaledH - viewport.height) * 0.5 + 90)
        return CGSize(
            width: min(max(proposed.width, -maxX), maxX),
            height: min(max(proposed.height, -maxY), maxY)
        )
    }

    private static func compactCardKind(_ kindShort: String) -> String {
        switch kindShort {
        case "(* -> *) -> * -> *":
            return "(*→*)→*"
        case "* -> (* -> *)":
            return "*→(*→*)"
        case "* -> * -> *":
            return "*→*→*"
        case "k -> k -> *":
            return "k→k→*"
        default:
            return kindShort
        }
    }
}

// MARK: - Layer 1: Metal-Backed Cluster & Directed Edge Canvas

private struct LatticeEdgesCanvasLayer: View {
    let clusters: [TypeclassCluster]
    let edgeGeometries: [LatticeEdgeGeometry]
    let selectedId: String?
    let ancestors: Set<String>
    let descendants: Set<String>
    let highlightLineageOnly: Bool
    let palette: EditorialPalette

    var body: some View {
        Canvas { context, _ in
            drawClusters(in: &context)
            drawEdges(in: &context)
        }
    }

    private func drawClusters(in context: inout GraphicsContext) {
        let clusterFill = palette.linen.opacity(palette.isDark ? 0.34 : 0.48)
        let clusterStroke = palette.structuralRule.opacity(palette.isHighContrast ? 0.65 : 0.42)

        for cluster in clusters {
            let rect = CGRect(
                x: CGFloat(cluster.x),
                y: CGFloat(cluster.y),
                width: CGFloat(cluster.width),
                height: CGFloat(cluster.height)
            )
            let rounded = Path(roundedRect: rect, cornerRadius: 14)
            context.fill(rounded, with: .color(clusterFill))
            context.stroke(
                rounded,
                with: .color(clusterStroke),
                style: StrokeStyle(lineWidth: palette.isHighContrast ? 1.4 : 1.0)
            )

            // Crisp Chinese + English editorial cluster captions
            let zhTitle = Text(cluster.labelZh)
                .font(.system(size: 12.5, weight: .semibold, design: .serif))
                .foregroundStyle(palette.secondaryInk)
            context.draw(
                zhTitle,
                at: CGPoint(x: rect.minX + 14, y: rect.minY + 18),
                anchor: .leading
            )

            let enSubtitle = Text(cluster.labelEn.uppercased())
                .font(.system(size: 9.0, weight: .medium, design: .monospaced))
                .foregroundStyle(palette.mutedInk)
            context.draw(
                enSubtitle,
                at: CGPoint(x: rect.minX + 14, y: rect.minY + 34),
                anchor: .leading
            )
        }
    }

    private func drawEdges(in context: inout GraphicsContext) {
        var lineageNodes = ancestors.union(descendants)
        if let selectedId {
            lineageNodes.insert(selectedId)
        }

        // Two-pass rendering: dimmed background edges first, highlighted lineage edges on top!
        for pass in 0..<2 {
            for geom in edgeGeometries {
                let isSuperclass = geom.isSuperclass
                let isDirectLink = (geom.from == selectedId || geom.to == selectedId)
                let isInLineageChain = isSuperclass
                    && lineageNodes.contains(geom.from)
                    && lineageNodes.contains(geom.to)
                let isHighlighted = isDirectLink || isInLineageChain

                if (pass == 0 && isHighlighted) || (pass == 1 && !isHighlighted) {
                    continue
                }

                let strokeColor: Color = {
                    if isHighlighted {
                        return isSuperclass ? palette.accent : palette.warn
                    }
                    let dimAlpha: Double = highlightLineageOnly ? 0.18 : 0.42
                    return isSuperclass
                        ? palette.structuralRule.opacity(palette.isHighContrast ? max(dimAlpha, 0.35) : dimAlpha)
                        : palette.mutedInk.opacity(palette.isHighContrast ? max(dimAlpha, 0.30) : dimAlpha)
                }()

                let lineWidth: CGFloat = isHighlighted ? 2.4 : 1.25
                let strokeStyle: StrokeStyle = isSuperclass
                    ? StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                    : StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round, dash: [6, 5])

                context.stroke(geom.curvePath, with: .color(strokeColor), style: strokeStyle)
                context.fill(geom.arrowheadPath, with: .color(strokeColor))

                if let label = geom.label, let labelPoint = geom.labelPoint {
                    let pillOpacity: Double = isHighlighted ? 1.0 : (highlightLineageOnly ? 0.28 : 0.72)
                    let labelView = Text(label)
                        .font(.system(size: 9.5, weight: isHighlighted ? .semibold : .medium, design: .monospaced))
                        .foregroundStyle(isHighlighted ? strokeColor : palette.mutedInk)

                    let resolved = context.resolve(labelView)
                    let textSize = resolved.measure(in: CGSize(width: 140, height: 24))
                    let bgRect = CGRect(
                        x: labelPoint.x - textSize.width * 0.5 - 5,
                        y: labelPoint.y - textSize.height * 0.5 - 2,
                        width: textSize.width + 10,
                        height: textSize.height + 4
                    )

                    context.drawLayer { layerCtx in
                        layerCtx.opacity = pillOpacity
                        layerCtx.fill(
                            Path(roundedRect: bgRect, cornerRadius: 4),
                            with: .color(palette.folio.opacity(0.92))
                        )
                        layerCtx.draw(resolved, at: labelPoint, anchor: .center)
                    }
                }
            }
        }
    }
}

// MARK: - Pre-Computed Collision-Free Cubic Bezier Edge Router

private struct LatticeEdgeGeometry {
    let id: String
    let from: String
    let to: String
    let isSuperclass: Bool
    let label: String?
    let labelPoint: CGPoint?
    let curvePath: Path
    let arrowheadPath: Path
}

private enum LatticeEdgeRouter {
    static func buildGeometries(
        edges: [TypeclassEdge],
        nodesById: [String: TypeclassNode],
        cardWidth: CGFloat,
        cardHeight: CGFloat
    ) -> [LatticeEdgeGeometry] {
        let hw = cardWidth * 0.5
        let hh = cardHeight * 0.5

        return edges.compactMap { edge in
            guard let u = nodesById[edge.from], let v = nodesById[edge.to] else { return nil }
            let ux = CGFloat(u.x)
            let uy = CGFloat(u.y)
            let vx = CGFloat(v.x)
            let vy = CGFloat(v.y)

            let (p0, c1, c2, p3, labelPt) = routePoints(
                edge: edge,
                ux: ux,
                uy: uy,
                vx: vx,
                vy: vy,
                hw: hw,
                hh: hh
            )

            // Tangent at curve end for crisp arrowhead orientation
            let rawDx = p3.x - c2.x
            let rawDy = p3.y - c2.y
            let rawLen = hypot(rawDx, rawDy)
            let fallbackDx = p3.x - p0.x
            let fallbackDy = p3.y - p0.y
            let tangent = rawLen > 0.01
                ? CGVector(dx: rawDx / rawLen, dy: rawDy / rawLen)
                : {
                    let fl = max(hypot(fallbackDx, fallbackDy), 0.001)
                    return CGVector(dx: fallbackDx / fl, dy: fallbackDy / fl)
                }()

            // Pull tip back 2pt from card border so arrowhead kisses the border cleanly
            let tip = CGPoint(x: p3.x - tangent.dx * 2.0, y: p3.y - tangent.dy * 2.0)
            let arrowSize: CGFloat = 8.5
            let strokeEnd = CGPoint(x: tip.x - tangent.dx * (arrowSize * 0.65), y: tip.y - tangent.dy * (arrowSize * 0.65))

            var curve = Path()
            curve.move(to: p0)
            curve.addCurve(to: strokeEnd, control1: c1, control2: c2)

            let arrow = makeArrowhead(at: tip, unitDirection: tangent, size: arrowSize)

            return LatticeEdgeGeometry(
                id: edge.id,
                from: edge.from,
                to: edge.to,
                isSuperclass: edge.relation == "superclass",
                label: edge.label,
                labelPoint: labelPt,
                curvePath: curve,
                arrowheadPath: arrow
            )
        }
    }

    private static func routePoints(
        edge: TypeclassEdge,
        ux: CGFloat,
        uy: CGFloat,
        vx: CGFloat,
        vy: CGFloat,
        hw: CGFloat,
        hh: CGFloat
    ) -> (CGPoint, CGPoint, CGPoint, CGPoint, CGPoint?) {
        switch edge.id {
        case "monad-monadtrans":
            // Arch cleanly above MonadFail through the open y ≈ 368 corridor
            return (
                CGPoint(x: ux + 34, y: uy - hh),
                CGPoint(x: ux + 70, y: uy - 78),
                CGPoint(x: vx - 70, y: vy - 78),
                CGPoint(x: vx - 34, y: vy - hh),
                CGPoint(x: 512, y: 368)
            )

        case "monad-arrow":
            // Glide cleanly through the horizontal corridor y ≈ 342 above row 3
            return (
                CGPoint(x: ux + 48, y: uy - hh),
                CGPoint(x: ux + 120, y: 336),
                CGPoint(x: vx - 110, y: 336),
                CGPoint(x: vx - 26, y: vy - hh),
                CGPoint(x: 780, y: 344)
            )

        case "monad-comonad":
            // Sweep diagonally up-right between Alternative and MonadFail/MonadTrans
            return (
                CGPoint(x: ux + 20, y: uy - hh),
                CGPoint(x: ux + 170, y: 326),
                CGPoint(x: vx - 140, y: 338),
                CGPoint(x: vx - 26, y: vy + hh),
                CGPoint(x: 648, y: 316)
            )

        case "functor-bifunctor":
            // Gentle upper arc across the clear top corridor
            return (
                CGPoint(x: ux + hw, y: uy - 6),
                CGPoint(x: ux + 200, y: uy - 24),
                CGPoint(x: vx - 200, y: vy - 24),
                CGPoint(x: vx - hw, y: vy - 6),
                CGPoint(x: 610, y: 102)
            )

        case "functor-comonad":
            // Glide along y ≈ 186 above Alternative into Comonad top-left
            return (
                CGPoint(x: ux + hw, y: uy + 8),
                CGPoint(x: ux + 180, y: 186),
                CGPoint(x: vx - 110, y: 178),
                CGPoint(x: vx - 26, y: vy - hh),
                nil
            )

        case "functor-traversable":
            // Glide cleanly between row 1 (bottom 155) and row 2 (top 235)
            return (
                CGPoint(x: ux + hw, y: uy + 2),
                CGPoint(x: ux + 260, y: 182),
                CGPoint(x: vx - 110, y: 178),
                CGPoint(x: vx - 30, y: vy - hh),
                nil
            )

        case "monad-monadstate":
            // Glide cleanly through the y ≈ 500 corridor between row 3 and row 4
            return (
                CGPoint(x: ux + 36, y: uy + hh),
                CGPoint(x: ux + 85, y: 508),
                CGPoint(x: vx - 95, y: 494),
                CGPoint(x: vx - 24, y: vy - hh),
                nil
            )

        case "monadtrans-monadio":
            return (
                CGPoint(x: ux - 36, y: uy + hh),
                CGPoint(x: ux - 90, y: 506),
                CGPoint(x: vx + 90, y: 496),
                CGPoint(x: vx + 36, y: vy - hh),
                CGPoint(x: 512, y: 488)
            )

        case "monad-monadreader":
            let p0 = CGPoint(x: ux + 18, y: uy + hh)
            let p3 = CGPoint(x: vx - 16, y: vy - hh)
            let midY = (p0.y + p3.y) * 0.5
            return (p0, CGPoint(x: p0.x, y: midY), CGPoint(x: p3.x, y: midY), p3, nil)

        case "monadtrans-monadreader":
            let p0 = CGPoint(x: ux - 14, y: uy + hh)
            let p3 = CGPoint(x: vx + 22, y: vy - hh)
            let midY = (p0.y + p3.y) * 0.5
            return (p0, CGPoint(x: p0.x, y: midY), CGPoint(x: p3.x, y: midY), p3, CGPoint(x: 618, y: 502))

        case "profunctor-arrow":
            let p0 = CGPoint(x: ux + 28, y: uy - hh)
            let p3 = CGPoint(x: vx, y: vy + hh)
            let midY = (p0.y + p3.y) * 0.5
            return (p0, CGPoint(x: p0.x, y: midY), CGPoint(x: p3.x, y: midY), p3, CGPoint(x: 1038, y: 508))

        default:
            let dx = vx - ux
            let dy = vy - uy
            if abs(dx) < 1.0 {
                let sign: CGFloat = dy >= 0 ? 1.0 : -1.0
                let p0 = CGPoint(x: ux, y: uy + sign * hh)
                let p3 = CGPoint(x: vx, y: vy - sign * hh)
                let midY = (p0.y + p3.y) * 0.5
                let labelPt = edge.label != nil ? CGPoint(x: ux + 30, y: midY) : nil
                return (p0, CGPoint(x: p0.x, y: midY), CGPoint(x: p3.x, y: midY), p3, labelPt)
            } else if abs(dy) < 1.0 {
                let sign: CGFloat = dx >= 0 ? 1.0 : -1.0
                let p0 = CGPoint(x: ux + sign * hw, y: uy)
                let p3 = CGPoint(x: vx - sign * hw, y: vy)
                let midX = (p0.x + p3.x) * 0.5
                let labelPt = edge.label != nil ? CGPoint(x: midX, y: uy - 14) : nil
                return (p0, CGPoint(x: midX, y: p0.y), CGPoint(x: midX, y: p3.y), p3, labelPt)
            } else {
                let sign: CGFloat = dy >= 0 ? 1.0 : -1.0
                let p0 = CGPoint(x: ux, y: uy + sign * hh)
                let p3 = CGPoint(x: vx, y: vy - sign * hh)
                let midY = (p0.y + p3.y) * 0.5
                let labelPt = edge.label != nil ? CGPoint(x: (p0.x + p3.x) * 0.5, y: midY) : nil
                return (p0, CGPoint(x: p0.x, y: midY), CGPoint(x: p3.x, y: midY), p3, labelPt)
            }
        }
    }

    private static func makeArrowhead(at tip: CGPoint, unitDirection u: CGVector, size: CGFloat) -> Path {
        let px = -u.dy
        let py = u.dx
        let base = CGPoint(x: tip.x - u.dx * size, y: tip.y - u.dy * size)
        let left = CGPoint(x: base.x + px * size * 0.44, y: base.y + py * size * 0.44)
        let right = CGPoint(x: base.x - px * size * 0.44, y: base.y - py * size * 0.44)

        var path = Path()
        path.move(to: tip)
        path.addLine(to: left)
        path.addLine(to: right)
        path.closeSubpath()
        return path
    }
}
