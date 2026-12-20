import Observation
import SwiftUI
import UIKit

// MARK: - Hackage Explorer View (V2 Unified Editorial Studio)

public struct HackageExplorerView: View {
    @Environment(AppStateStore.self) private var store
    @Environment(CurriculumRepository.self) private var repository
    @Environment(\.editorialPalette) private var palette
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.openURL) private var openURL

    // Scope identifiers: "curated" | "signatures" | "packages"
    @State private var selectedScope: String = "curated"
    @State private var selectedCuratedCategory: String = "ALL"
    @State private var selectedIndexPackage: String = "ALL"
    @State private var selectedPackageCategory: String = "ALL"

    @State private var activeCuratedId: String? = nil
    @State private var activeIndexSignatureId: String? = nil
    @State private var activeIndexPackageId: String? = nil
    @State private var copiedTag: String? = nil

    private static let renderLimit = 120

    public init() {}

    // MARK: - Derived Data & Filters

    private var normalizedQuery: String {
        store.hackageSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var scopeChipItems: [EditorialFilterChipItem] {
        [
            EditorialFilterChipItem(
                id: "curated",
                label: "精选 Base",
                count: repository.hackageSignatures.count
            ),
            EditorialFilterChipItem(
                id: "signatures",
                label: "全量签名 (13k)",
                count: nil
            ),
            EditorialFilterChipItem(
                id: "packages",
                label: "包索引 (1.5k)",
                count: nil
            )
        ]
    }

    private var curatedCategories: [String] {
        let preferredOrder = ["function", "foldable", "typeclass", "monad"]
        let existing = Set(repository.hackageSignatures.map { $0.category })
        let ordered = preferredOrder.filter { existing.contains($0) }
        let rest = existing.subtracting(ordered).sorted()
        return ordered + rest
    }

    private var curatedCategoryChips: [EditorialFilterChipItem] {
        var items: [EditorialFilterChipItem] = [
            EditorialFilterChipItem(id: "ALL", label: "全部", count: repository.hackageSignatures.count)
        ]
        for cat in curatedCategories {
            let count = repository.hackageSignatures.filter { $0.category == cat }.count
            items.append(EditorialFilterChipItem(id: cat, label: curatedCategoryLabel(cat), count: count))
        }
        return items
    }

    private var corePackageChips: [EditorialFilterChipItem] {
        let fromDataset = repository.hackageIndex.corePackages.map { $0.name }
        let packageNames = fromDataset.isEmpty
            ? ["base", "containers", "text", "bytestring", "mtl", "transformers", "vector", "aeson"]
            : Array(fromDataset.prefix(12))

        var items: [EditorialFilterChipItem] = [
            EditorialFilterChipItem(id: "ALL", label: "全部包")
        ]
        for pkg in packageNames {
            items.append(EditorialFilterChipItem(id: pkg, label: pkg))
        }
        if selectedIndexPackage != "ALL" && !packageNames.contains(selectedIndexPackage) {
            items.insert(EditorialFilterChipItem(id: selectedIndexPackage, label: selectedIndexPackage), at: 1)
        }
        return items
    }

    private var packageCategoryChips: [EditorialFilterChipItem] {
        var items: [EditorialFilterChipItem] = [
            EditorialFilterChipItem(id: "ALL", label: "全部分类")
        ]
        for cat in Array((repository.hackageIndex.categories ?? []).prefix(12)) {
            items.append(EditorialFilterChipItem(id: cat.category, label: cat.category, count: cat.count))
        }
        return items
    }

    private var filteredCuratedSignatures: [HackageSignature] {
        repository.hackageSignatures.filter { sig in
            if selectedCuratedCategory != "ALL" && sig.category != selectedCuratedCategory {
                return false
            }
            guard !normalizedQuery.isEmpty else { return true }
            let haystack = "\(sig.name) \(sig.module) \(sig.signature) \(sig.summary) \(sig.category)".lowercased()
            return haystack.contains(normalizedQuery)
        }
    }

    private var matchedIndexSignatures: [HackageIndexSignature] {
        let all = repository.hackageIndex.signatures
        guard !all.isEmpty else { return [] }

        return all.filter { sig in
            if selectedIndexPackage != "ALL" && sig.packageName != selectedIndexPackage {
                return false
            }
            guard !normalizedQuery.isEmpty else { return true }
            if sig.symbolName.lowercased().contains(normalizedQuery) { return true }
            if sig.typeSignature.lowercased().contains(normalizedQuery) { return true }
            if sig.moduleName.lowercased().contains(normalizedQuery) { return true }
            if sig.packageName.lowercased().contains(normalizedQuery) { return true }
            if let doc = sig.docSummary, doc.lowercased().contains(normalizedQuery) { return true }
            return false
        }
    }

    private var matchedIndexPackages: [HackageIndexPackage] {
        let all = repository.hackageIndex.packages
        guard !all.isEmpty else { return [] }

        return all.filter { pkg in
            if selectedPackageCategory != "ALL" && !pkg.category.localizedCaseInsensitiveContains(selectedPackageCategory) {
                return false
            }
            guard !normalizedQuery.isEmpty else { return true }
            if pkg.name.lowercased().contains(normalizedQuery) { return true }
            if pkg.synopsis.lowercased().contains(normalizedQuery) { return true }
            if pkg.category.lowercased().contains(normalizedQuery) { return true }
            return false
        }
    }

    private var activeCuratedSignature: HackageSignature? {
        if let activeCuratedId,
           let matched = filteredCuratedSignatures.first(where: { $0.id == activeCuratedId }) {
            return matched
        }
        if let activeCuratedId,
           let matched = repository.hackageSignature(id: activeCuratedId),
           normalizedQuery.isEmpty {
            return matched
        }
        return filteredCuratedSignatures.first
    }

    private var activeIndexSignature: HackageIndexSignature? {
        let displayed = Array(matchedIndexSignatures.prefix(Self.renderLimit))
        if let activeIndexSignatureId,
           let matched = displayed.first(where: { $0.id == activeIndexSignatureId }) {
            return matched
        }
        return displayed.first
    }

    private var activeIndexPackage: HackageIndexPackage? {
        let displayed = Array(matchedIndexPackages.prefix(Self.renderLimit))
        if let activeIndexPackageId,
           let matched = displayed.first(where: { $0.id == activeIndexPackageId }) {
            return matched
        }
        return displayed.first
    }

    private var headerCountText: String {
        switch selectedScope {
        case "curated":
            return "\(filteredCuratedSignatures.count)/\(repository.hackageSignatures.count)"
        case "signatures":
            return repository.isHackageIndexLoaded ? "\(matchedIndexSignatures.count)" : "…"
        default:
            return repository.isHackageIndexLoaded ? "\(matchedIndexPackages.count)" : "…"
        }
    }

    // MARK: - Body

    public var body: some View {
        @Bindable var bindableStore = store

        EditorialDirectoryLayout(directoryTitle: "Hackage 目录") {
            directoryPane(queryBinding: $bindableStore.hackageSearchQuery)
        } detail: {
            detailPane
        }
        .task {
            await repository.loadHackageIndexIfNeeded()
        }
        .onAppear {
            syncExternalSelection()
        }
        .onChange(of: store.selectedHackageId) { _, _ in
            syncExternalSelection()
        }
        .onChange(of: store.hackageSearchQuery) { _, _ in
            if selectedScope == "curated",
               !normalizedQuery.isEmpty,
               filteredCuratedSignatures.isEmpty,
               repository.isHackageIndexLoaded {
                // Keep user in curated unless they tap jump, or select first match automatically.
                activeCuratedId = nil
            }
        }
    }

    // MARK: - Unified Left Directory

    private func directoryPane(queryBinding: Binding<String>) -> some View {
        VStack(spacing: 0) {
            EditorialDirectoryHeader(
                kicker: "HACKAGE BASE · \(repository.hackageSignatures.count) 精选",
                title: "Hackage 速查",
                countText: headerCountText,
                searchText: queryBinding,
                searchPlaceholder: "搜索函数、类型签名、模块或包…"
            )

            EditorialFilterChipBar(
                items: scopeChipItems,
                selection: $selectedScope
            )

            // Secondary contextual category / package filter bar
            Group {
                if selectedScope == "curated" {
                    EditorialFilterChipBar(
                        items: curatedCategoryChips,
                        selection: $selectedCuratedCategory
                    )
                } else if selectedScope == "signatures" {
                    EditorialFilterChipBar(
                        items: corePackageChips,
                        selection: $selectedIndexPackage
                    )
                } else {
                    EditorialFilterChipBar(
                        items: packageCategoryChips,
                        selection: $selectedPackageCategory
                    )
                }
            }
            .padding(.top, -4)

            HairlineDivider()

            directoryListContent
        }
    }

    @ViewBuilder
    private var directoryListContent: some View {
        switch selectedScope {
        case "curated":
            let items = filteredCuratedSignatures
            if items.isEmpty {
                directoryEmptyState(
                    message: "精选 Base 签名中未找到匹配项",
                    offerFullIndexJump: true
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(items) { sig in
                            let isSelected = activeCuratedSignature?.id == sig.id
                            let lawCount = sig.laws?.count ?? 0

                            EditorialDirectoryRow(
                                indexBadge: curatedShortTag(sig.category),
                                title: sig.name,
                                subtitle: sig.module,
                                isSelected: isSelected,
                                action: {
                                    activeCuratedId = sig.id
                                    store.selectedHackageId = sig.id
                                    store.showDirectoryInCompact = false
                                }
                            ) {
                                if lawCount > 0 {
                                    Text("\(lawCount) 律")
                                        .font(EditorialFonts.monoBadge)
                                        .foregroundStyle(isSelected ? palette.accent : palette.mutedInk)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                }
            }

        case "signatures":
            if !repository.isHackageIndexLoaded {
                indexLoadingDirectoryState
            } else {
                let allMatches = matchedIndexSignatures
                let displayed = Array(allMatches.prefix(Self.renderLimit))

                if displayed.isEmpty {
                    directoryEmptyState(
                        message: "全量 13,266 条签名中未找到匹配项",
                        offerFullIndexJump: false
                    )
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            if allMatches.count > Self.renderLimit {
                                Text("匹配 \(allMatches.count) 条 · 显示前 \(Self.renderLimit) 条")
                                    .font(EditorialFonts.monoBadge)
                                    .foregroundStyle(palette.mutedInk)
                                    .padding(.horizontal, 8)
                                    .padding(.bottom, 4)
                            }

                            ForEach(displayed) { item in
                                let isSelected = activeIndexSignature?.id == item.id

                                EditorialDirectoryRow(
                                    indexBadge: indexKindShortTag(item.kind),
                                    title: item.symbolName,
                                    subtitle: "\(item.packageName) · \(item.moduleName)",
                                    isSelected: isSelected,
                                    action: {
                                        activeIndexSignatureId = item.id
                                        store.showDirectoryInCompact = false
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                    }
                }
            }

        default:
            if !repository.isHackageIndexLoaded {
                indexLoadingDirectoryState
            } else {
                let allMatches = matchedIndexPackages
                let displayed = Array(allMatches.prefix(Self.renderLimit))

                if displayed.isEmpty {
                    directoryEmptyState(
                        message: "1,500 个热门包索引中未找到匹配项",
                        offerFullIndexJump: false
                    )
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            if allMatches.count > Self.renderLimit {
                                Text("匹配 \(allMatches.count) 个包 · 显示前 \(Self.renderLimit) 个")
                                    .font(EditorialFonts.monoBadge)
                                    .foregroundStyle(palette.mutedInk)
                                    .padding(.horizontal, 8)
                                    .padding(.bottom, 4)
                            }

                            ForEach(displayed) { pkg in
                                let isSelected = activeIndexPackage?.id == pkg.id

                                EditorialDirectoryRow(
                                    indexBadge: nil,
                                    title: pkg.name,
                                    subtitle: "\(pkg.category) · v\(pkg.version)",
                                    isSelected: isSelected,
                                    action: {
                                        activeIndexPackageId = pkg.id
                                        store.showDirectoryInCompact = false
                                    }
                                ) {
                                    if pkg.reverseDeps > 0 {
                                        Text("\(pkg.reverseDeps)")
                                            .font(EditorialFonts.monoBadge)
                                            .foregroundStyle(isSelected ? palette.accent : palette.mutedInk)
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
    }

    private var indexLoadingDirectoryState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(palette.accent)
            Text("后台解码 Hackage 全量索引…")
                .font(EditorialFonts.footnote)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }

    private func directoryEmptyState(message: String, offerFullIndexJump: Bool) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "books.vertical")
                .font(.title3)
                .foregroundStyle(palette.mutedInk)
            Text(message)
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)

            if offerFullIndexJump && !normalizedQuery.isEmpty {
                Button("改查 13,266 全量签名 →") {
                    selectedScope = "signatures"
                }
                .buttonStyle(EditorialPrimaryButtonStyle(compact: true))
            }

            Button("清空搜索词") {
                store.hackageSearchQuery = ""
                selectedCuratedCategory = "ALL"
                selectedIndexPackage = "ALL"
                selectedPackageCategory = "ALL"
            }
            .buttonStyle(EditorialGhostButtonStyle(tint: palette.accent))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(20)
    }

    // MARK: - Right Rich Editorial Detail Monograph

    @ViewBuilder
    private var detailPane: some View {
        switch selectedScope {
        case "curated":
            if let sig = activeCuratedSignature {
                curatedSignatureDetail(sig)
            } else {
                emptyDetailPlaceholder(
                    title: "未选中精选签名",
                    subtitle: normalizedQuery.isEmpty
                        ? "从左侧目录选择任意 base 核心签名查看完整类型定义、实用示例与代数定律。"
                        : "精选 Base 签名中未找到「\(store.hackageSearchQuery)」，可切换到「全量签名 (13k)」继续检索。",
                    offerFullIndexJump: !normalizedQuery.isEmpty
                )
            }

        case "signatures":
            if !repository.isHackageIndexLoaded {
                fullIndexLoadingDetail
            } else if let item = activeIndexSignature {
                indexSignatureDetail(item)
            } else {
                emptyDetailPlaceholder(
                    title: "未匹配到全量索引签名",
                    subtitle: "请缩短搜索关键词，或将包筛选重置为「全部包」。",
                    offerFullIndexJump: false
                )
            }

        default:
            if !repository.isHackageIndexLoaded {
                fullIndexLoadingDetail
            } else if let pkg = activeIndexPackage {
                indexPackageDetail(pkg)
            } else {
                emptyDetailPlaceholder(
                    title: "未匹配到 Hackage 包",
                    subtitle: "请缩短搜索关键词，或切换包分类筛选。",
                    offerFullIndexJump: false
                )
            }
        }
    }

    // MARK: Curated Signature Monograph (45)

    private func curatedSignatureDetail(_ sig: HackageSignature) -> some View {
        let laws = sig.laws ?? []
        let exampleUsage = sig.exampleUsage?.trimmingCharacters(in: .whitespacesAndNewlines)
        let expectedOutput = sig.expectedOutput?.trimmingCharacters(in: .whitespacesAndNewlines)
        let isCopied = copiedTag == "sig-\(sig.id)"

        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 8) {
                        EditorialBadge(curatedCategoryLabel(sig.category), tone: .accent)
                        EditorialBadge(sig.module, tone: .neutral)
                        Spacer(minLength: 8)
                    }

                    Text(sig.name)
                        .font(EditorialFonts.displayTitle)
                        .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                        .foregroundStyle(palette.ink)
                        .textSelection(.enabled)

                    HStack(spacing: 10) {
                        Button {
                            copyText(sig.signature, tag: "sig-\(sig.id)")
                        } label: {
                            Label(isCopied ? "已复制签名" : "复制类型签名", systemImage: isCopied ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(EditorialPrimaryButtonStyle(compact: true))

                        if let url = URL(string: sig.hackageUrl) {
                            Button {
                                openURL(url)
                            } label: {
                                Label("Hackage 官方文档", systemImage: "safari")
                            }
                            .buttonStyle(EditorialOutlineButtonStyle(compact: true))
                        }
                    }

                    HairlineDivider(structural: true)
                }

                // Full Syntax-Highlighted Signature
                VStack(alignment: .leading, spacing: 10) {
                    EditorialSectionHeader(
                        eyebrow: "CANONICAL TYPE SIGNATURE",
                        title: "GHC 9.x 标准类型签名"
                    )

                    CodePlateView(
                        title: sig.module,
                        code: sig.signature,
                        description: "支持长按拖放类型签名至笔记或其他 iPadOS 应用。",
                        languageLabel: "Haskell"
                    )
                }

                // Editorial Summary Prose
                HStack(alignment: .top, spacing: 0) {
                    Rectangle()
                        .fill(palette.accent)
                        .frame(width: 3)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("EDITORIAL COMMENTARY")
                            .font(EditorialFonts.monoBadge)
                            .foregroundStyle(palette.accent)
                        Text("语义与设计精解")
                            .font(EditorialFonts.cardTitle)
                            .foregroundStyle(palette.ink)
                        Text(sig.summary)
                            .font(EditorialFonts.bodyProse)
                            .foregroundStyle(palette.secondaryInk)
                            .lineSpacing(6)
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

                // Practical Example Usage & Expected Output
                if let usage = exampleUsage, !usage.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        EditorialSectionHeader(
                            eyebrow: "PRACTICAL USAGE & EVALUATION",
                            title: "实用示例与预期输出"
                        )

                        CodePlateView(
                            title: "\(sig.name) · 实用示例",
                            code: usage,
                            expectedOutput: expectedOutput,
                            languageLabel: "Haskell"
                        )

                        if let expected = expectedOutput, !expected.isEmpty {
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
                            .background(palette.verifiedTint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(palette.verified.opacity(0.32), lineWidth: 1)
                            )
                        }
                    }
                }

                // Algebraic Laws
                if !laws.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        EditorialSectionHeader(
                            eyebrow: "ALGEBRAIC LAWS · \(laws.count) 条",
                            title: "必须满足的代数定律",
                            subtitle: "所有合法实例都应满足以下等式规约，从而保证编译器融合优化与等式推理成立。"
                        )

                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(laws) { law in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(law.name)
                                        .font(EditorialFonts.cardTitle)
                                        .foregroundStyle(palette.ink)

                                    ScrollView(.horizontal, showsIndicators: false) {
                                        Text(HaskellSyntaxHighlighter.highlight(law.equation, highContrast: palette.isHighContrast))
                                            .font(EditorialFonts.codeInline)
                                            .textSelection(.enabled)
                                            .fixedSize(horizontal: true, vertical: false)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 9)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(palette.codeWell, in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                                    Text(law.explanation)
                                        .font(EditorialFonts.captionProse)
                                        .foregroundStyle(palette.secondaryInk)
                                        .lineSpacing(4)
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(palette.folio, in: RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                                        .strokeBorder(palette.hairline, lineWidth: 1)
                                )
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, horizontalSizeClass == .regular ? 32 : 16)
            .padding(.vertical, 24)
            .padding(.bottom, horizontalSizeClass == .regular ? 24 : 72)
            .frame(maxWidth: EditorialMetrics.breakoutMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .id("curated-\(sig.id)")
        .draggable(sig.signature)
    }

    // MARK: Full Index Signature Detail (13,266)

    private func indexSignatureDetail(_ item: HackageIndexSignature) -> some View {
        let fullSignature = item.typeSignature.isEmpty
            ? "\(item.kind) \(item.symbolName)"
            : "\(item.symbolName) :: \(item.typeSignature)"
        let isCopied = copiedTag == "idx-\(item.id)"

        return ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        EditorialBadge(item.packageName, tone: .accent)
                        EditorialBadge(item.moduleName, tone: .neutral)
                        EditorialBadge(item.kind, tone: .neutral)
                    }

                    Text(item.symbolName)
                        .font(EditorialFonts.chapterTitle)
                        .foregroundStyle(palette.ink)
                        .textSelection(.enabled)

                    HStack(spacing: 10) {
                        Button {
                            copyText(fullSignature, tag: "idx-\(item.id)")
                        } label: {
                            Label(isCopied ? "已复制签名" : "复制完整签名", systemImage: isCopied ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(EditorialPrimaryButtonStyle(compact: true))

                        Button {
                            selectedIndexPackage = item.packageName
                        } label: {
                            Label("筛选 \(item.packageName)", systemImage: "line.3.horizontal.decrease.circle")
                        }
                        .buttonStyle(EditorialOutlineButtonStyle(compact: true))

                        if let url = URL(string: item.hackageUrl) {
                            Button {
                                openURL(url)
                            } label: {
                                Label("Hackage 文档", systemImage: "safari")
                            }
                            .buttonStyle(EditorialOutlineButtonStyle(compact: true))
                        }
                    }

                    HairlineDivider(structural: true)
                }

                CodePlateView(
                    title: "\(item.packageName) · \(item.moduleName)",
                    code: fullSignature,
                    description: "摘自离线 Hackage 全量签名索引（\(repository.hackageIndex.signatures.count) 条）。",
                    languageLabel: "Haskell"
                )

                if let doc = item.docSummary?.trimmingCharacters(in: .whitespacesAndNewlines), !doc.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        EditorialSectionHeader(
                            eyebrow: "HADDOCK SYNOPSIS",
                            title: "文档摘要"
                        )

                        Text(doc)
                            .font(EditorialFonts.bodyProse)
                            .foregroundStyle(palette.secondaryInk)
                            .lineSpacing(6)
                            .textSelection(.enabled)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(palette.folio, in: RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                                    .strokeBorder(palette.hairline, lineWidth: 1)
                            )
                    }
                }
            }
            .padding(.horizontal, horizontalSizeClass == .regular ? 32 : 16)
            .padding(.vertical, 24)
            .padding(.bottom, horizontalSizeClass == .regular ? 24 : 72)
            .frame(maxWidth: EditorialMetrics.breakoutMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .id("idxsig-\(item.id)")
        .draggable(fullSignature)
    }

    // MARK: Full Index Package Detail (1,500)

    private func indexPackageDetail(_ pkg: HackageIndexPackage) -> some View {
        let cabalDep = "\(pkg.name) >= \(pkg.version)"
        let isCopied = copiedTag == "pkg-\(pkg.id)"

        return ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        EditorialBadge("v\(pkg.version)", tone: .accent)
                        EditorialBadge(pkg.category, tone: .neutral)
                        if pkg.reverseDeps > 0 {
                            EditorialBadge("\(pkg.reverseDeps) 个上游依赖", tone: .verified)
                        }
                    }

                    Text(pkg.name)
                        .font(EditorialFonts.displayTitle)
                        .foregroundStyle(palette.ink)
                        .textSelection(.enabled)

                    HStack(spacing: 10) {
                        Button {
                            selectedIndexPackage = pkg.name
                            store.hackageSearchQuery = ""
                            selectedScope = "signatures"
                        } label: {
                            Label("浏览此包内签名", systemImage: "magnifyingglass")
                        }
                        .buttonStyle(EditorialPrimaryButtonStyle(compact: true))

                        Button {
                            copyText(cabalDep, tag: "pkg-\(pkg.id)")
                        } label: {
                            Label(isCopied ? "已复制依赖" : "复制 Cabal 依赖", systemImage: isCopied ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(EditorialOutlineButtonStyle(compact: true))

                        if let url = URL(string: pkg.hackageUrl) {
                            Button {
                                openURL(url)
                            } label: {
                                Label("Hackage 页面", systemImage: "safari")
                            }
                            .buttonStyle(EditorialOutlineButtonStyle(compact: true))
                        }
                    }

                    HairlineDivider(structural: true)
                }

                if !pkg.synopsis.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        EditorialSectionHeader(
                            eyebrow: "PACKAGE SYNOPSIS",
                            title: "包功能简介"
                        )

                        Text(pkg.synopsis)
                            .font(EditorialFonts.leadProse)
                            .foregroundStyle(palette.ink)
                            .lineSpacing(6)
                            .textSelection(.enabled)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(palette.folio, in: RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                                    .strokeBorder(palette.hairline, lineWidth: 1)
                            )
                    }
                }

                // Metadata Plate
                VStack(alignment: .leading, spacing: 10) {
                    EditorialSectionHeader(
                        eyebrow: "PACKAGE METADATA",
                        title: "包元数据"
                    )

                    VStack(spacing: 8) {
                        metadataRow(label: "最新版本", value: "v\(pkg.version)（共 \(pkg.versionCount) 个发布版本）")
                        metadataRow(label: "生态分类", value: pkg.category)
                        if !pkg.license.isEmpty {
                            metadataRow(label: "开源协议", value: pkg.license)
                        }
                        metadataRow(label: "反向依赖数", value: "\(pkg.reverseDeps)")
                        metadataRow(label: "Cabal 依赖片段", value: cabalDep)
                    }
                    .padding(14)
                    .background(palette.folio, in: RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                            .strokeBorder(palette.hairline, lineWidth: 1)
                    )
                }
            }
            .padding(.horizontal, horizontalSizeClass == .regular ? 32 : 16)
            .padding(.vertical, 24)
            .padding(.bottom, horizontalSizeClass == .regular ? 24 : 72)
            .frame(maxWidth: EditorialMetrics.breakoutMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .id("idxpkg-\(pkg.id)")
    }

    private func metadataRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(EditorialFonts.monoBadge)
                .foregroundStyle(palette.mutedInk)
                .frame(width: 108, alignment: .leading)
            Text(value)
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.ink)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var fullIndexLoadingDetail: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
                .tint(palette.accent)
            Text("正在异步解码 Hackage 全量离线索引（13,266 签名 · 1,500 包）…")
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    private func emptyDetailPlaceholder(title: String, subtitle: String, offerFullIndexJump: Bool) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "books.vertical")
                .font(.largeTitle)
                .foregroundStyle(palette.mutedInk)
            Text(title)
                .font(EditorialFonts.subheading)
                .foregroundStyle(palette.ink)
            Text(subtitle)
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            HStack(spacing: 10) {
                if offerFullIndexJump {
                    Button("在 13,266 全量签名中检索") {
                        selectedScope = "signatures"
                    }
                    .buttonStyle(EditorialPrimaryButtonStyle(compact: true))
                }
                if !normalizedQuery.isEmpty {
                    Button("清空搜索词") {
                        store.hackageSearchQuery = ""
                    }
                    .buttonStyle(EditorialOutlineButtonStyle(compact: true))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    // MARK: - Helpers

    private func syncExternalSelection() {
        if let requested = store.selectedHackageId,
           repository.hackageSignature(id: requested) != nil {
            selectedScope = "curated"
            selectedCuratedCategory = "ALL"
            activeCuratedId = requested
        } else if activeCuratedId == nil {
            activeCuratedId = repository.hackageSignatures.first?.id
        }
    }

    private func curatedCategoryLabel(_ category: String) -> String {
        switch category.lowercased() {
        case "function": return "函数"
        case "typeclass": return "类型类"
        case "foldable": return "折叠遍历"
        case "monad": return "Monad"
        default: return category
        }
    }

    private func curatedShortTag(_ category: String) -> String {
        switch category.lowercased() {
        case "function": return "fn"
        case "typeclass": return "cls"
        case "foldable": return "fld"
        case "monad": return "mnd"
        default: return "sig"
        }
    }

    private func indexKindShortTag(_ kind: String) -> String {
        switch kind.lowercased() {
        case "function": return "fn"
        case "typeclass", "class": return "cls"
        case "data", "newtype", "type": return "typ"
        default: return "sym"
        }
    }

    private func copyText(_ text: String, tag: String) {
        UIPasteboard.general.string = text
        if reduceMotion {
            copiedTag = tag
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                copiedTag = tag
            }
        }
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            await MainActor.run {
                if copiedTag == tag {
                    copiedTag = nil
                }
            }
        }
    }
}
