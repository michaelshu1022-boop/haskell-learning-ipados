import SwiftUI
import UIKit

// MARK: - Equational Reduction Stepper View

/// High-performance 120fps step-by-step equational reduction player for Haskell
/// Call-by-Need evaluation, fold comparison, Monad desugaring, fusion, and Lens/Zipper focus.
///
/// Architectural guarantees for iPadOS 17.0+ ProMotion fluidity:
/// - Zero layout-geometry thrashing inside `ScrollView`.
/// - Lightweight GPU opacity transitions and crisp active-redex highlight capsule.
/// - Isolated `.task(id: autoPlayTaskKey)` auto-play loop that cancels cleanly on disappear
///   or whenever scenario/variant changes.
/// - Tactile numbered step scrubber + continuous progress track for instant zero-lag seeking.
public struct ReductionStepperView: View {
    public let scenario: ReductionScenario
    public var compact: Bool

    @Environment(\.editorialPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    @State private var selectedVariantIndex: Int = 0
    @State private var currentStepIndex: Int = 0
    @State private var isAutoPlaying: Bool = false
    @State private var showAllSteps: Bool = false
    @State private var didCopyExpression: Bool = false
    @State private var copyFeedbackNonce: Int = 0

    public init(scenario: ReductionScenario, compact: Bool = false) {
        self.scenario = scenario
        self.compact = compact
    }

    // MARK: - Derived Safe State

    private var safeVariantIndex: Int {
        guard !scenario.variants.isEmpty else { return 0 }
        return min(max(selectedVariantIndex, 0), scenario.variants.count - 1)
    }

    private var activeVariant: ReductionVariant? {
        guard !scenario.variants.isEmpty else { return nil }
        return scenario.variants[safeVariantIndex]
    }

    private var steps: [ReductionStep] {
        activeVariant?.steps ?? []
    }

    private var safeStepIndex: Int {
        guard !steps.isEmpty else { return 0 }
        return min(max(currentStepIndex, 0), steps.count - 1)
    }

    private var activeStep: ReductionStep? {
        guard !steps.isEmpty else { return nil }
        return steps[safeStepIndex]
    }

    private var previousStep: ReductionStep? {
        guard safeStepIndex > 0, safeStepIndex - 1 < steps.count else { return nil }
        return steps[safeStepIndex - 1]
    }

    private var isAtFirstStep: Bool {
        safeStepIndex == 0
    }

    private var isAtLastStep: Bool {
        steps.isEmpty || safeStepIndex >= steps.count - 1
    }

    private var progressFraction: Double {
        guard steps.count > 1 else { return steps.isEmpty ? 0.0 : 1.0 }
        return Double(safeStepIndex) / Double(steps.count - 1)
    }

    private var stepTransitionAnimation: Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.16)
    }

    private var autoPlayTaskKey: String {
        guard isAutoPlaying, let variant = activeVariant, steps.count > 1 else {
            return "idle"
        }
        return "play|\(scenario.id)|\(variant.id)|\(reduceMotion ? 1 : 0)"
    }

    // MARK: - Body

    public var body: some View {
        VStack(alignment: .leading, spacing: compact ? 12 : 16) {
            if let variant = activeVariant, let step = activeStep {
                headerAndVariantStrip(variant: variant)
                tactileStepScrubber
                expressionWell(step: step, variant: variant)
                ruleDetailCard(step: step)
                controlsBar(variant: variant)

                if !compact {
                    fullTrajectoryDisclosure
                }
            } else {
                emptyScenarioPlaceholder
            }
        }
        .padding(compact ? 14 : 20)
        .background(
            RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius + 4, style: .continuous)
                .fill(palette.folio)
        )
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius + 4, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: palette.isHighContrast ? 1.5 : 1)
        )
        .task(id: autoPlayTaskKey) {
            guard isAutoPlaying, steps.count > 1 else { return }
            let intervalNanos: UInt64 = reduceMotion ? 2_200_000_000 : 1_500_000_000

            while !Task.isCancelled && isAutoPlaying {
                do {
                    try await Task.sleep(nanoseconds: intervalNanos)
                } catch {
                    return
                }

                guard !Task.isCancelled, isAutoPlaying else { return }

                if safeStepIndex < steps.count - 1 {
                    let nextIndex = safeStepIndex + 1
                    if reduceMotion {
                        currentStepIndex = nextIndex
                    } else {
                        withAnimation(.easeOut(duration: 0.16)) {
                            currentStepIndex = nextIndex
                        }
                    }

                    if nextIndex >= steps.count - 1 {
                        isAutoPlaying = false
                        return
                    }
                } else {
                    isAutoPlaying = false
                    return
                }
            }
        }
        .task(id: copyFeedbackNonce) {
            guard copyFeedbackNonce > 0 else { return }
            do {
                try await Task.sleep(nanoseconds: 1_600_000_000)
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            if reduceMotion {
                didCopyExpression = false
            } else {
                withAnimation(.easeOut(duration: 0.16)) {
                    didCopyExpression = false
                }
            }
        }
        .onChange(of: scenario.id) { _, _ in
            isAutoPlaying = false
            selectedVariantIndex = 0
            currentStepIndex = 0
            showAllSteps = false
            didCopyExpression = false
        }
        .onChange(of: selectedVariantIndex) { _, _ in
            isAutoPlaying = false
            currentStepIndex = 0
        }
        .onDisappear {
            isAutoPlaying = false
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - Header & Variant Selector

    private func headerAndVariantStrip(variant: ReductionVariant) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                HStack(spacing: 8) {
                    Text(scenario.num)
                        .font(EditorialFonts.monoNumeral)
                        .fontWeight(.semibold)
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(palette.accentTint)
                        )

                    Text(compact ? scenario.shortTitle : scenario.title)
                        .font(compact ? EditorialFonts.cardTitle : EditorialFonts.subheading)
                        .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                        .foregroundStyle(palette.ink)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                Text("Step \(safeStepIndex + 1) / \(max(steps.count, 1))")
                    .font(EditorialFonts.monoNumeral)
                    .fontWeight(.semibold)
                    .foregroundStyle(isAtLastStep ? palette.verified : palette.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(isAtLastStep ? palette.verifiedTint : palette.accentTint, in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                (isAtLastStep ? palette.verified : palette.accent)
                                    .opacity(palette.isHighContrast ? 0.65 : 0.30),
                                lineWidth: 1
                            )
                    )
                    .accessibilityLabel("当前第 \(safeStepIndex + 1) 步，共 \(steps.count) 步")
            }

            if scenario.variants.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(scenario.variants.enumerated()), id: \.element.id) { idx, item in
                            let isSelected = idx == safeVariantIndex
                            Button {
                                selectVariant(idx)
                            } label: {
                                Text(compact ? item.shortLabel : item.label)
                                    .font(EditorialFonts.codeCaption)
                                    .fontWeight(isSelected ? .semibold : .medium)
                                    .foregroundStyle(
                                        isSelected
                                            ? (palette.isDark ? Color(hex: "#0F1115") : Color(hex: "#FCFBF8"))
                                            : palette.ink
                                    )
                                    .lineLimit(1)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                                            .fill(isSelected ? palette.accent : palette.linen)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                                            .strokeBorder(
                                                isSelected ? palette.accent : palette.hairline,
                                                lineWidth: palette.isHighContrast ? 1.4 : 1
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                            .frame(minHeight: 36)
                            .hoverEffect(.highlight)
                            .accessibilityLabel("归约变体：\(item.label)")
                            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            if !variant.summary.isEmpty {
                Text(variant.summary)
                    .font(EditorialFonts.captionProse)
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Tactile Step Scrubber (Numbered Pills + Progress Track)

    private var tactileStepScrubber: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Clickable numbered step pills for zero-lag direct seeking
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { idx, step in
                        let isCurrent = idx == safeStepIndex
                        let isCompleted = idx < safeStepIndex
                        let isFinal = idx == steps.count - 1

                        let activeFill: Color = isFinal ? palette.verified : palette.warn
                        let pillFill: Color = {
                            if isCurrent { return activeFill }
                            if isCompleted { return palette.accentTint }
                            return palette.linen
                        }()

                        let pillForeground: Color = {
                            if isCurrent {
                                return palette.isDark ? Color(hex: "#0F1115") : Color(hex: "#FCFBF8")
                            }
                            if isCompleted { return palette.accent }
                            return palette.mutedInk
                        }()

                        let pillBorder: Color = {
                            if isCurrent { return activeFill }
                            if isCompleted { return palette.accent.opacity(palette.isHighContrast ? 0.65 : 0.30) }
                            return palette.hairline
                        }()

                        Button {
                            jumpToStep(idx)
                        } label: {
                            HStack(spacing: 4) {
                                Text(String(format: "%02d", idx + 1))
                                    .font(EditorialFonts.monoNumeral)
                                    .fontWeight(isCurrent ? .bold : .medium)

                                if isCurrent && isFinal {
                                    Image(systemName: "checkmark")
                                        .font(.caption2.weight(.bold))
                                }
                            }
                            .foregroundStyle(pillForeground)
                            .padding(.horizontal, compact ? 9 : 11)
                            .frame(minWidth: compact ? 32 : 36, minHeight: compact ? 30 : 34)
                            .background(Capsule(style: .continuous).fill(pillFill))
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(pillBorder, lineWidth: palette.isHighContrast ? 1.4 : 0.9)
                            )
                            .contentShape(Capsule(style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .hoverEffect(.highlight)
                        .accessibilityLabel("跳转至第 \(idx + 1) 步：\(step.rule)")
                        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : [.isButton])
                    }
                }
                .padding(.vertical, 1)
            }

            // Continuous progress track
            GeometryReader { geo in
                let totalWidth = max(geo.size.width, 1.0)
                let fillWidth = max(totalWidth * CGFloat(progressFraction), steps.isEmpty ? 0 : 8)

                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(palette.hairline.opacity(palette.isDark ? 0.85 : 0.9))
                        .frame(height: 4)

                    Capsule(style: .continuous)
                        .fill(isAtLastStep ? palette.verified : palette.accent)
                        .frame(width: fillWidth, height: 4)
                        .animation(stepTransitionAnimation, value: safeStepIndex)
                }
                .frame(maxHeight: .infinity, alignment: .center)
            }
            .frame(height: 8)
            .accessibilityHidden(true)

            HStack {
                Text("起始表达式")
                    .font(EditorialFonts.monoBadge)
                    .foregroundStyle(palette.mutedInk)

                Spacer()

                if isAtLastStep {
                    Label("已达范式 Normal Form", systemImage: "checkmark.seal.fill")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(palette.verified)
                } else {
                    Text("轻点步号直达任意归约步骤")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(palette.mutedInk)
                }
            }
        }
    }

    // MARK: - Obsidian Active Expression Well (GPU-Only Transitions)

    private func expressionWell(step: ReductionStep, variant: ReductionVariant) -> some View {
        let style = RuleKindPresentation(kind: step.ruleKind, isFinalStep: isAtLastStep)
        let redexAccent = style.redexHighlightColor(in: palette)

        return VStack(alignment: .leading, spacing: 0) {
            // Top telemetry bar inside obsidian well
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(redexAccent)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)

                    Text(isAtLastStep ? "NORMAL FORM" : "ACTIVE REDEX")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(redexAccent)

                    Text("· \(style.badgeTitle)")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(palette.codeMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Button {
                    copyExpression(step.fullExpression)
                } label: {
                    Label(
                        didCopyExpression ? "已复制" : "复制当前式",
                        systemImage: didCopyExpression ? "checkmark" : "doc.on.doc"
                    )
                    .font(EditorialFonts.codeCaption)
                    .foregroundStyle(didCopyExpression ? palette.codeAccent : palette.codeMuted)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.white.opacity(0.07))
                    )
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel(didCopyExpression ? "已复制当前表达式" : "复制当前归约表达式")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.035))

            Rectangle()
                .fill(Color.white.opacity(palette.isHighContrast ? 0.24 : 0.10))
                .frame(height: 1)

            // Previous step ghost line for equational continuity
            if let prev = previousStep {
                HStack(spacing: 8) {
                    Text("前一步")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(palette.codeMuted)

                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(prev.fullExpression)
                            .font(EditorialFonts.codeCaption)
                            .foregroundStyle(palette.codeMuted.opacity(0.85))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 2)
                .accessibilityLabel("前一步表达式：\(prev.fullExpression)")
            }

            // Main active expression with GPU-only opacity transition and crisp redex capsule
            ScrollView(.horizontal, showsIndicators: true) {
                HStack(alignment: .center, spacing: 0) {
                    if !step.before.isEmpty {
                        Text(step.before)
                            .font(compact ? EditorialFonts.codeInline : .system(.title3, design: .monospaced))
                            .foregroundStyle(palette.codeInk.opacity(0.90))
                            .fixedSize(horizontal: true, vertical: false)
                    }

                    if !step.redex.isEmpty {
                        Text(step.redex)
                            .font(
                                compact
                                    ? EditorialFonts.codeInline.weight(.semibold)
                                    : .system(.title3, design: .monospaced).weight(.semibold)
                            )
                            .foregroundStyle(Color(hex: "#FCFBF8"))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(redexAccent.opacity(0.28))
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(redexAccent, lineWidth: palette.isHighContrast ? 2.0 : 1.5)
                            )
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, (step.before.isEmpty && step.after.isEmpty) ? 0 : 3)
                    }

                    if !step.after.isEmpty {
                        Text(step.after)
                            .font(compact ? EditorialFonts.codeInline : .system(.title3, design: .monospaced))
                            .foregroundStyle(palette.codeInk.opacity(0.90))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .id("\(variant.id)-\(safeStepIndex)")
                .transition(.opacity)
                .padding(.horizontal, 16)
                .padding(.vertical, compact ? 14 : 20)
                .frame(minHeight: compact ? 52 : 68, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(
            RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                .fill(palette.codeWell)
        )
        .clipShape(RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.plateCornerRadius, style: .continuous)
                .strokeBorder(
                    palette.isDark ? palette.structuralRule : Color(hex: "#1A1B1E").opacity(0.20),
                    lineWidth: palette.isHighContrast ? 1.5 : 1
                )
        )
        .draggable(step.fullExpression)
        .contextMenu {
            Button("复制当前表达式", systemImage: "doc.on.doc") {
                copyExpression(step.fullExpression)
            }
            Button("复制原始表达式", systemImage: "text.alignleft") {
                copyExpression(variant.expression)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("当前归约表达式：\(step.fullExpression)，活跃归约子项：\(step.redex)")
        .accessibilityHint("可拖放此表达式或长按复制")
    }

    // MARK: - Rule Explanation & Heap Note Card

    private func ruleDetailCard(step: ReductionStep) -> some View {
        let style = RuleKindPresentation(kind: step.ruleKind, isFinalStep: isAtLastStep)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                EditorialBadge(style.badgeTitle, tone: style.badgeTone, systemImage: style.systemImage)

                Text(step.rule)
                    .font(EditorialFonts.cardTitle)
                    .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(2)

                Spacer(minLength: 4)
            }

            Text(step.explanation)
                .font(EditorialFonts.bodyProse)
                .foregroundStyle(palette.secondaryInk)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)

            if let heapNote = step.heapNote, !heapNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "memorychip")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(style.heapTintColor(in: palette))
                        .padding(.top, 2)
                        .accessibilityHidden(true)

                    Text(heapNote)
                        .font(EditorialFonts.codeCaption)
                        .foregroundStyle(palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                        .fill(palette.linen)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                        .strokeBorder(palette.hairline, lineWidth: 1)
                )
                .accessibilityElement(children: .combine)
                .accessibilityLabel("堆与求值状态：\(heapNote)")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius + 2, style: .continuous)
                .fill(palette.canvas.opacity(palette.isDark ? 0.55 : 0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius + 2, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 1)
        )
    }

    // MARK: - Playback & Copy Controls Bar

    private func controlsBar(variant: ReductionVariant) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                stepNavigationButtons
                Spacer(minLength: 8)
                copyOriginalButton(variant: variant)
            }

            VStack(alignment: .leading, spacing: 10) {
                stepNavigationButtons
                copyOriginalButton(variant: variant)
            }
        }
    }

    private var stepNavigationButtons: some View {
        HStack(spacing: 8) {
            Button {
                resetSteps()
            } label: {
                Label("重置", systemImage: "arrow.counterclockwise")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 22)
            }
            .buttonStyle(EditorialOutlineButtonStyle(compact: compact))
            .disabled(isAtFirstStep && !isAutoPlaying)
            .opacity((isAtFirstStep && !isAutoPlaying) ? 0.45 : 1.0)
            .accessibilityLabel("重置归约到第 1 步")

            Button {
                stepBackward()
            } label: {
                Label("上一步", systemImage: "chevron.backward")
            }
            .buttonStyle(EditorialOutlineButtonStyle(compact: compact))
            .disabled(isAtFirstStep)
            .opacity(isAtFirstStep ? 0.45 : 1.0)
            .accessibilityLabel("上一步归约")

            Button {
                toggleAutoPlay()
            } label: {
                Label(
                    isAutoPlaying ? "暂停" : (reduceMotion ? "慢速步进" : "自动播放"),
                    systemImage: isAutoPlaying ? "pause.fill" : "play.fill"
                )
            }
            .buttonStyle(EditorialPrimaryButtonStyle(compact: compact))
            .disabled(steps.count <= 1)
            .opacity(steps.count <= 1 ? 0.45 : 1.0)
            .accessibilityLabel(isAutoPlaying ? "暂停自动归约步进" : "开始自动归约步进")
            .accessibilityHint(
                reduceMotion
                    ? "已开启减弱动态效果，将以较慢间隔切换步骤"
                    : "每 1.5 秒自动推进一步归约"
            )

            Button {
                stepForward()
            } label: {
                Label("下一步", systemImage: "chevron.forward")
            }
            .buttonStyle(EditorialOutlineButtonStyle(compact: compact))
            .disabled(isAtLastStep)
            .opacity(isAtLastStep ? 0.45 : 1.0)
            .accessibilityLabel("下一步归约")
        }
    }

    private func copyOriginalButton(variant: ReductionVariant) -> some View {
        Button {
            copyExpression(variant.expression)
        } label: {
            Label("复制起始式", systemImage: "doc.on.doc")
        }
        .buttonStyle(EditorialOutlineButtonStyle(compact: compact, tint: palette.secondaryInk))
        .accessibilityLabel("复制起始表达式 \(variant.expression)")
    }

    // MARK: - Expandable Full Reduction Trajectory Timeline (!compact)

    private var fullTrajectoryDisclosure: some View {
        VStack(alignment: .leading, spacing: 10) {
            HairlineDivider()

            Button {
                if reduceMotion {
                    showAllSteps.toggle()
                } else {
                    withAnimation(.easeOut(duration: 0.18)) {
                        showAllSteps.toggle()
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: showAllSteps ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.accent)
                        .frame(width: 14)

                    Text("完整归约轨迹")
                        .font(EditorialFonts.captionProse)
                        .fontWeight(EditorialFonts.weight(for: legibilityWeight, regular: .semibold, bold: .bold))
                        .foregroundStyle(palette.ink)

                    Text("共 \(steps.count) 步")
                        .font(EditorialFonts.monoBadge)
                        .foregroundStyle(palette.mutedInk)

                    Spacer()

                    Text(showAllSteps ? "收起" : "展开")
                        .font(EditorialFonts.captionProse)
                        .foregroundStyle(palette.secondaryInk)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel(showAllSteps ? "收起完整归约轨迹" : "展开完整归约轨迹，共 \(steps.count) 步")

            if showAllSteps {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { idx, step in
                        let isCurrent = idx == safeStepIndex
                        let style = RuleKindPresentation(kind: step.ruleKind, isFinalStep: idx == steps.count - 1)

                        Button {
                            jumpToStep(idx)
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Text(String(format: "%02d", idx + 1))
                                    .font(EditorialFonts.monoNumeral)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(isCurrent ? palette.accent : palette.mutedInk)
                                    .frame(width: 24, alignment: .leading)
                                    .padding(.top, 2)

                                VStack(alignment: .leading, spacing: 4) {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        Text(step.fullExpression)
                                            .font(EditorialFonts.codeCaption)
                                            .foregroundStyle(palette.ink)
                                            .fixedSize(horizontal: true, vertical: false)
                                    }

                                    HStack(spacing: 6) {
                                        EditorialBadge(style.badgeTitle, tone: style.badgeTone)
                                        Text(step.rule)
                                            .font(EditorialFonts.footnote)
                                            .foregroundStyle(palette.secondaryInk)
                                            .lineLimit(1)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                                    .fill(isCurrent ? palette.accentTint : palette.canvas.opacity(palette.isDark ? 0.45 : 0.6))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: EditorialMetrics.chipCornerRadius, style: .continuous)
                                    .strokeBorder(
                                        isCurrent ? palette.accent.opacity(0.6) : palette.hairline,
                                        lineWidth: isCurrent ? 1.25 : 0.75
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .hoverEffect(.highlight)
                        .accessibilityLabel("第 \(idx + 1) 步，\(step.rule)，表达式 \(step.fullExpression)")
                        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : [.isButton])
                    }
                }
                .transition(.opacity)
            }
        }
    }

    private var emptyScenarioPlaceholder: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.triangle.branch")
                .foregroundStyle(palette.mutedInk)
            Text("当前归约场景暂无可用步骤。")
                .font(EditorialFonts.captionProse)
                .foregroundStyle(palette.secondaryInk)
        }
        .padding(.vertical, 12)
    }

    // MARK: - Actions

    private func selectVariant(_ index: Int) {
        isAutoPlaying = false
        if reduceMotion {
            selectedVariantIndex = index
            currentStepIndex = 0
        } else {
            withAnimation(.easeOut(duration: 0.14)) {
                selectedVariantIndex = index
                currentStepIndex = 0
            }
        }
    }

    private func jumpToStep(_ index: Int) {
        isAutoPlaying = false
        let clamped = min(max(index, 0), max(steps.count - 1, 0))
        if reduceMotion {
            currentStepIndex = clamped
        } else {
            withAnimation(stepTransitionAnimation) {
                currentStepIndex = clamped
            }
        }
    }

    private func resetSteps() {
        isAutoPlaying = false
        if reduceMotion {
            currentStepIndex = 0
        } else {
            withAnimation(stepTransitionAnimation) {
                currentStepIndex = 0
            }
        }
    }

    private func stepBackward() {
        isAutoPlaying = false
        guard safeStepIndex > 0 else { return }
        let target = safeStepIndex - 1
        if reduceMotion {
            currentStepIndex = target
        } else {
            withAnimation(stepTransitionAnimation) {
                currentStepIndex = target
            }
        }
    }

    private func stepForward() {
        isAutoPlaying = false
        guard safeStepIndex < steps.count - 1 else { return }
        let target = safeStepIndex + 1
        if reduceMotion {
            currentStepIndex = target
        } else {
            withAnimation(stepTransitionAnimation) {
                currentStepIndex = target
            }
        }
    }

    private func toggleAutoPlay() {
        guard steps.count > 1 else { return }
        if isAutoPlaying {
            isAutoPlaying = false
            return
        }
        if isAtLastStep {
            currentStepIndex = 0
        }
        isAutoPlaying = true
    }

    private func copyExpression(_ text: String) {
        UIPasteboard.general.string = text
        if reduceMotion {
            didCopyExpression = true
        } else {
            withAnimation(.easeOut(duration: 0.14)) {
                didCopyExpression = true
            }
        }
        copyFeedbackNonce += 1
    }
}

// MARK: - Rule Kind Semantic Presentation

private struct RuleKindPresentation {
    let badgeTitle: String
    let badgeTone: EditorialBadgeTone
    let systemImage: String
    private let normalizedKind: String
    private let isFinalStep: Bool

    init(kind: String, isFinalStep: Bool) {
        self.normalizedKind = kind.lowercased()
        self.isFinalStep = isFinalStep

        switch self.normalizedKind {
        case "pattern":
            self.badgeTitle = "模式匹配"
            self.badgeTone = .accent
            self.systemImage = "square.grid.2x2"
        case "beta":
            self.badgeTitle = "β-代换"
            self.badgeTone = .accent
            self.systemImage = "function"
        case "thunk":
            self.badgeTitle = "Thunk 悬置"
            self.badgeTone = .warn
            self.systemImage = "clock.arrow.2.circlepath"
        case "whnf":
            self.badgeTitle = "WHNF 强制"
            self.badgeTone = .warn
            self.systemImage = "bolt.fill"
        case "share":
            self.badgeTitle = isFinalStep ? "范式 / 共享" : "图共享"
            self.badgeTone = .verified
            self.systemImage = "arrow.triangle.merge"
        case "law":
            self.badgeTitle = "代数定律"
            self.badgeTone = .neutral
            self.systemImage = "equal.circle"
        case "desugar":
            self.badgeTitle = "语法去糖"
            self.badgeTone = .neutral
            self.systemImage = "wand.and.stars"
        case "shortcircuit":
            self.badgeTitle = "短路求值"
            self.badgeTone = .verified
            self.systemImage = "scissors"
        default:
            self.badgeTitle = kind.uppercased()
            self.badgeTone = .neutral
            self.systemImage = "arrow.right.circle"
        }
    }

    func redexHighlightColor(in palette: EditorialPalette) -> Color {
        if isFinalStep || normalizedKind == "share" || normalizedKind == "shortcircuit" {
            return palette.codeAccent
        }
        switch normalizedKind {
        case "thunk", "whnf":
            return Color(hex: "#DF8A5D")
        default:
            return palette.codeAccent
        }
    }

    func heapTintColor(in palette: EditorialPalette) -> Color {
        switch badgeTone {
        case .warn: return palette.warn
        case .verified: return palette.verified
        case .fault: return palette.fault
        default: return palette.accent
        }
    }
}
