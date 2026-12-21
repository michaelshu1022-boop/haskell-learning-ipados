import SwiftUI

#if canImport(Lottie)
import Lottie
#endif

// MARK: - Playback Mode

public enum LottieLoopMode: String, CaseIterable, Sendable {
    case loop
    case playOnce
    case pingPong
}

// MARK: - Shared Progress Math Helper

private enum LottieTimelineMath {
    @inline(__always)
    static func progress(
        at date: Date,
        anchorDate: Date,
        anchorProgress: Double,
        speed: Double,
        duration: Double,
        loopMode: LottieLoopMode
    ) -> Double {
        let elapsed = max(0.0, date.timeIntervalSince(anchorDate))
        let deltaCycles = (elapsed * max(0.05, speed)) / max(0.05, duration)
        let raw = anchorProgress + deltaCycles

        switch loopMode {
        case .loop:
            let wrapped = raw.truncatingRemainder(dividingBy: 1.0)
            return wrapped < 0.0 ? wrapped + 1.0 : wrapped

        case .playOnce:
            return min(1.0, max(0.0, raw))

        case .pingPong:
            let cycle = raw.truncatingRemainder(dividingBy: 2.0)
            let norm = cycle < 0.0 ? cycle + 2.0 : cycle
            return norm <= 1.0 ? norm : (2.0 - norm)
        }
    }
}

// MARK: - Native SwiftUI Zero-Invalidation Lottie Player View

/// High-performance zero-dependency native SwiftUI Lottie player backed by
/// pre-compiled `CompiledLottieAnimation` + `Canvas(rendersAsynchronously: true)`.
///
/// Architectural guarantees for iPadOS 17.0+ 60/120Hz fluidity:
/// - NEVER mutates any parent `@Binding` or `@State` inside `TimelineView`.
/// - When `scrubProgress != nil` or paused, renders a single static `Canvas` with NO active `TimelineView`.
/// - Automatically pauses off-screen via `.onDisappear` so scrolled-away animations consume 0% CPU/GPU.
public struct LottieAnimationView: View {
    public let name: String
    public let loopMode: LottieLoopMode
    public let speed: Double
    public let isPlaying: Bool
    public let isDarkTheme: Bool
    public let scrubProgress: Double?
    public let onFinished: (() -> Void)?

    private let allowMotionOverride: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var compiled: CompiledLottieAnimation?
    @State private var isVisible: Bool = false
    @State private var anchorDate: Date = Date()
    @State private var anchorProgress: Double = 0.0
    @State private var didFinishOnce: Bool = false
    @State private var playSessionID: Int = 0

    public init(
        name: String,
        loopMode: LottieLoopMode = .loop,
        speed: Double = 1.0,
        isPlaying: Bool = true,
        isDarkTheme: Bool = false,
        scrubProgress: Double? = nil,
        onFinished: (() -> Void)? = nil
    ) {
        self.name = name
        self.loopMode = loopMode
        self.speed = speed
        self.isPlaying = isPlaying
        self.isDarkTheme = isDarkTheme
        self.scrubProgress = scrubProgress
        self.onFinished = onFinished
        self.allowMotionOverride = false
        _compiled = State(initialValue: LottieCache.shared.cachedCompiledAnimation(named: name))
    }

    init(
        name: String,
        loopMode: LottieLoopMode = .loop,
        speed: Double = 1.0,
        isPlaying: Bool = true,
        isDarkTheme: Bool = false,
        scrubProgress: Double? = nil,
        allowMotionOverride: Bool,
        onFinished: (() -> Void)? = nil
    ) {
        self.name = name
        self.loopMode = loopMode
        self.speed = speed
        self.isPlaying = isPlaying
        self.isDarkTheme = isDarkTheme
        self.scrubProgress = scrubProgress
        self.onFinished = onFinished
        self.allowMotionOverride = allowMotionOverride
        _compiled = State(initialValue: LottieCache.shared.cachedCompiledAnimation(named: name))
    }

    private var motionPausedForAccessibility: Bool {
        reduceMotion && !allowMotionOverride
    }

    private var effectivePlaying: Bool {
        guard scrubProgress == nil else { return false }
        guard isVisible, isPlaying, !motionPausedForAccessibility else { return false }
        guard let anim = compiled, anim.duration > 0.0 else { return false }
        if loopMode == .playOnce && (didFinishOnce || anchorProgress >= 0.9999) {
            return false
        }
        return true
    }

    private var staticProgressValue: Double {
        if let scrub = scrubProgress {
            return min(max(scrub, 0.0), 1.0)
        }
        if motionPausedForAccessibility {
            return Self.representativeStaticProgress(for: name, loopMode: loopMode)
        }
        return min(max(anchorProgress, 0.0), 1.0)
    }

    private var playOnceTaskKey: String {
        guard loopMode == .playOnce, effectivePlaying else { return "idle" }
        return "\(name)-\(playSessionID)-\(speed)"
    }

    public var body: some View {
        Group {
            if let anim = compiled {
                if effectivePlaying {
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                        let p = LottieTimelineMath.progress(
                            at: timeline.date,
                            anchorDate: anchorDate,
                            anchorProgress: anchorProgress,
                            speed: speed,
                            duration: anim.duration,
                            loopMode: loopMode
                        )
                        let frame = anim.inPoint + p * anim.totalFrames

                        Canvas(opaque: false, colorMode: .nonLinear, rendersAsynchronously: true) { context, size in
                            LottieEvaluator.render(
                                compiled: anim,
                                at: frame,
                                in: &context,
                                size: size,
                                isDarkTheme: isDarkTheme
                            )
                        }
                    }
                } else {
                    let frame = anim.inPoint + staticProgressValue * anim.totalFrames
                    Canvas(opaque: false, colorMode: .nonLinear, rendersAsynchronously: true) { context, size in
                        LottieEvaluator.render(
                            compiled: anim,
                            at: frame,
                            in: &context,
                            size: size,
                            isDarkTheme: isDarkTheme
                        )
                    }
                }
            } else {
                Color.clear
            }
        }
        .task(id: playOnceTaskKey) {
            guard loopMode == .playOnce, effectivePlaying, let anim = compiled else { return }
            let remainingProgress = max(0.0, 1.0 - anchorProgress)
            let remainingSeconds = (remainingProgress * anim.duration) / max(0.05, speed)
            if remainingSeconds > 0.001 {
                let ns = UInt64((remainingSeconds * 1_000_000_000.0).rounded())
                do {
                    try await Task.sleep(nanoseconds: ns)
                } catch {
                    return
                }
            }
            guard !Task.isCancelled, effectivePlaying else { return }
            anchorProgress = 1.0
            anchorDate = Date()
            didFinishOnce = true
            onFinished?()
        }
        .onAppear {
            if compiled == nil {
                compiled = LottieCache.shared.compiledAnimation(named: name)
            }
            anchorDate = Date()
            if let scrub = scrubProgress {
                anchorProgress = min(max(scrub, 0.0), 1.0)
            }
            isVisible = true
            playSessionID += 1
        }
        .onDisappear {
            if effectivePlaying, let anim = compiled {
                anchorProgress = LottieTimelineMath.progress(
                    at: Date(),
                    anchorDate: anchorDate,
                    anchorProgress: anchorProgress,
                    speed: speed,
                    duration: anim.duration,
                    loopMode: loopMode
                )
                anchorDate = Date()
            }
            isVisible = false
        }
        .onChange(of: name) { _, newName in
            compiled = LottieCache.shared.compiledAnimation(named: newName)
            anchorDate = Date()
            anchorProgress = scrubProgress.map { min(max($0, 0.0), 1.0) } ?? 0.0
            didFinishOnce = false
            playSessionID += 1
        }
        .onChange(of: isPlaying) { oldVal, newVal in
            let now = Date()
            if oldVal && !newVal {
                if let anim = compiled, scrubProgress == nil, !motionPausedForAccessibility {
                    anchorProgress = LottieTimelineMath.progress(
                        at: now,
                        anchorDate: anchorDate,
                        anchorProgress: anchorProgress,
                        speed: speed,
                        duration: anim.duration,
                        loopMode: loopMode
                    )
                }
                anchorDate = now
            } else if !oldVal && newVal {
                if let scrub = scrubProgress {
                    anchorProgress = min(max(scrub, 0.0), 1.0)
                }
                if loopMode == .playOnce && (didFinishOnce || anchorProgress >= 0.995) {
                    anchorProgress = 0.0
                    didFinishOnce = false
                }
                anchorDate = now
                playSessionID += 1
            }
        }
        .onChange(of: speed) { oldSpeed, _ in
            guard effectivePlaying, let anim = compiled else { return }
            let now = Date()
            anchorProgress = LottieTimelineMath.progress(
                at: now,
                anchorDate: anchorDate,
                anchorProgress: anchorProgress,
                speed: oldSpeed,
                duration: anim.duration,
                loopMode: loopMode
            )
            anchorDate = now
            playSessionID += 1
        }
        .onChange(of: scrubProgress) { oldScrub, newScrub in
            let now = Date()
            if let s = newScrub {
                anchorProgress = min(max(s, 0.0), 1.0)
                anchorDate = now
                if s < 0.995 {
                    didFinishOnce = false
                }
            } else if let prev = oldScrub {
                let clamped = min(max(prev, 0.0), 1.0)
                if loopMode == .playOnce && clamped >= 0.995 {
                    anchorProgress = 0.0
                    didFinishOnce = false
                } else {
                    anchorProgress = clamped
                    didFinishOnce = false
                }
                anchorDate = now
                playSessionID += 1
            }
        }
    }

    /// Selects a crisp, pedagogically meaningful mid-frame when paused or Reduce Motion is active.
    public static func representativeStaticProgress(for name: String, loopMode: LottieLoopMode) -> Double {
        if loopMode == .playOnce || name.contains("seal") {
            return 1.0
        }
        switch name {
        case "fold_reduction_flow":
            return 0.68
        case "functor_applicative_monad":
            return 0.56
        case "lazy_thunk_sharing":
            return 0.64
        case "zipper_tree_focus":
            return 0.52
        case "typeclass_constellation":
            return 0.60
        case "state_monad_threading":
            return 0.66
        case "functor_fusion_pipeline":
            return 0.72
        default:
            return 0.54
        }
    }
}

// MARK: - Isolated 10Hz Playing Progress Bar / 120Hz Interactive Scrubber

/// Self-contained editorial scrubber track:
/// - While playing (`manualProgress == nil && isPlaying && isVisible`), runs an isolated
///   10Hz `TimelineView(.periodic)` drawing ONLY a 3pt Canvas bar — ZERO parent invalidation!
/// - When paused or dragged (`manualProgress != nil`), renders a static track + thumb with
///   instant 120Hz tactile scrubbing and zero background timer overhead.
private struct LottieIsolatedScrubberBar: View {
    let isPlaying: Bool
    let isVisible: Bool
    let manualProgress: Double?
    let anchorDate: Date
    let anchorProgress: Double
    let speed: Double
    let duration: Double
    let loopMode: LottieLoopMode
    let accentColor: Color
    let trackColor: Color
    let knobOutlineColor: Color
    let onScrub: (Double) -> Void

    private var showsLiveProgressBar: Bool {
        manualProgress == nil && isPlaying && isVisible && duration > 0.0
    }

    var body: some View {
        GeometryReader { geo in
            let width = max(CGFloat(1.0), geo.size.width)
            ZStack {
                if showsLiveProgressBar {
                    TimelineView(.periodic(from: .now, by: 0.1)) { timeline in
                        let liveProgress = LottieTimelineMath.progress(
                            at: timeline.date,
                            anchorDate: anchorDate,
                            anchorProgress: anchorProgress,
                            speed: speed,
                            duration: duration,
                            loopMode: loopMode
                        )
                        trackCanvas(progress: liveProgress, showThumb: false)
                    }
                } else {
                    let staticP = min(max(manualProgress ?? anchorProgress, 0.0), 1.0)
                    trackCanvas(progress: staticP, showThumb: true)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let raw = Double(value.location.x / width)
                        let clamped = min(max(raw, 0.0), 1.0)
                        onScrub(clamped)
                    }
            )
        }
        .frame(height: 28)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("动效时间轴进度")
        .accessibilityValue(accessibilityPercentText)
        .accessibilityAdjustableAction { direction in
            let base = manualProgress ?? LottieTimelineMath.progress(
                at: Date(),
                anchorDate: anchorDate,
                anchorProgress: anchorProgress,
                speed: speed,
                duration: duration,
                loopMode: loopMode
            )
            switch direction {
            case .increment:
                onScrub(min(1.0, base + 0.05))
            case .decrement:
                onScrub(max(0.0, base - 0.05))
            @unknown default:
                break
            }
        }
    }

    private var accessibilityPercentText: String {
        if let p = manualProgress {
            return "\(Int((p * 100.0).rounded()))%"
        }
        return isPlaying ? "播放中" : "\(Int((anchorProgress * 100.0).rounded()))%"
    }

    private func trackCanvas(progress: Double, showThumb: Bool) -> some View {
        Canvas(opaque: false, colorMode: .nonLinear, rendersAsynchronously: true) { context, size in
            let trackHeight = CGFloat(3.5)
            let midY = size.height * CGFloat(0.5)
            let horizInset: CGFloat = showThumb ? CGFloat(7.0) : CGFloat(0.0)
            let usableWidth = max(CGFloat(1.0), size.width - horizInset * CGFloat(2.0))
            let clamped = CGFloat(min(max(progress, 0.0), 1.0))
            let fillW = usableWidth * clamped

            let bgRect = CGRect(
                x: horizInset,
                y: midY - trackHeight * CGFloat(0.5),
                width: usableWidth,
                height: trackHeight
            )
            let bgPath = Path(roundedRect: bgRect, cornerRadius: trackHeight * CGFloat(0.5))
            context.fill(bgPath, with: .color(trackColor))

            if fillW > CGFloat(0.5) {
                let fillRect = CGRect(
                    x: horizInset,
                    y: midY - trackHeight * CGFloat(0.5),
                    width: fillW,
                    height: trackHeight
                )
                let fillPath = Path(roundedRect: fillRect, cornerRadius: trackHeight * CGFloat(0.5))
                context.fill(fillPath, with: .color(accentColor))
            }

            if showThumb {
                let thumbDiameter = CGFloat(13.0)
                let thumbX = horizInset + fillW
                let thumbRect = CGRect(
                    x: thumbX - thumbDiameter * CGFloat(0.5),
                    y: midY - thumbDiameter * CGFloat(0.5),
                    width: thumbDiameter,
                    height: thumbDiameter
                )
                let thumbPath = Path(ellipseIn: thumbRect)
                context.fill(thumbPath, with: .color(accentColor))
                context.stroke(thumbPath, with: .color(knobOutlineColor), lineWidth: CGFloat(2.0))
            }
        }
    }
}

// MARK: - Editorial Interactive Lottie Plate Card

/// Full editorial motion plate designed for iPadOS 17.0+ with zero parent-view invalidation:
/// - `autoPlay: Bool = true` lets galleries opt out of simultaneous multi-card playback (`autoPlay: false`).
/// - Play/Pause, instant 120Hz tactile scrubbing, `±12f` frame stepping, speed pill (`0.5×`/`1×`/`1.5×`).
/// - Respects `@Environment(\.accessibilityReduceMotion)` while allowing explicit user Play/Scrub.
public struct LottieInteractivePlateView: View {
    public let name: String
    public let title: String
    public let subtitle: String
    public let concepts: [String]
    public let isDarkTheme: Bool
    public let autoPlay: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    @State private var isPlaying: Bool
    @State private var manualProgress: Double?
    @State private var playbackAnchorDate: Date = Date()
    @State private var playbackAnchorProgress: Double = 0.0
    @State private var userExplicitlyPlayed: Bool = false
    @State private var speedIndex: Int = 1
    @State private var isVisible: Bool = false
    @State private var compiledMeta: CompiledLottieAnimation?

    private static let speedOptions: [Double] = [0.5, 1.0, 1.5]

    public init(
        name: String,
        title: String,
        subtitle: String,
        concepts: [String] = [],
        isDarkTheme: Bool = false,
        autoPlay: Bool = true
    ) {
        self.name = name
        self.title = title
        self.subtitle = subtitle
        self.concepts = concepts
        self.isDarkTheme = isDarkTheme
        self.autoPlay = autoPlay

        let inferredLoop: LottieLoopMode = name.contains("seal") ? .playOnce : .loop
        let initialPreview = LottieAnimationView.representativeStaticProgress(for: name, loopMode: inferredLoop)
        _isPlaying = State(initialValue: autoPlay)
        _manualProgress = State(initialValue: autoPlay ? nil : initialPreview)
        _playbackAnchorProgress = State(initialValue: autoPlay ? 0.0 : initialPreview)
        _compiledMeta = State(initialValue: LottieCache.shared.cachedCompiledAnimation(named: name))
    }

    private var currentSpeed: Double {
        Self.speedOptions[speedIndex % Self.speedOptions.count]
    }

    private var speedLabel: String {
        switch currentSpeed {
        case 0.5: return "0.5×"
        case 1.5: return "1.5×"
        default: return "1×"
        }
    }

    private var loopMode: LottieLoopMode {
        name.contains("seal") ? .playOnce : .loop
    }

    private var effectivePlaying: Bool {
        guard isPlaying, manualProgress == nil else { return false }
        if reduceMotion && !userExplicitlyPlayed {
            return false
        }
        return true
    }

    private var aspectRatio: CGFloat {
        guard let meta = compiledMeta, meta.height > CGFloat(0.0) else {
            return CGFloat(16.0 / 9.0)
        }
        return meta.width / meta.height
    }

    private var frameStatusBadgeText: String {
        let total = Int((compiledMeta?.totalFrames ?? 240.0).rounded())
        if let p = manualProgress {
            let current = Int((min(max(p, 0.0), 1.0) * Double(total)).rounded())
            return String(format: "%03d / %03d", min(current, total), total)
        }
        if effectivePlaying {
            return "LIVE · \(speedLabel)"
        }
        let current = Int((min(max(playbackAnchorProgress, 0.0), 1.0) * Double(total)).rounded())
        return String(format: "%03d / %03d", min(current, total), total)
    }

    // Calibrated Editorial Monograph colors (self-contained so LottieEngine has zero external coupling)
    private var folioBackground: Color {
        isDarkTheme ? Color(.sRGB, red: 0.110, green: 0.118, blue: 0.137, opacity: 1.0)
                    : Color(.sRGB, red: 0.988, green: 0.984, blue: 0.973, opacity: 1.0)
    }

    private var linenSurface: Color {
        isDarkTheme ? Color(.sRGB, red: 0.141, green: 0.153, blue: 0.180, opacity: 1.0)
                    : Color(.sRGB, red: 0.929, green: 0.910, blue: 0.867, opacity: 1.0)
    }

    private var primaryInk: Color {
        isDarkTheme ? Color(.sRGB, red: 0.925, green: 0.918, blue: 0.894, opacity: 1.0)
                    : Color(.sRGB, red: 0.102, green: 0.106, blue: 0.118, opacity: 1.0)
    }

    private var secondaryInk: Color {
        isDarkTheme ? Color(.sRGB, red: 0.663, green: 0.682, blue: 0.722, opacity: 1.0)
                    : Color(.sRGB, red: 0.306, green: 0.325, blue: 0.369, opacity: 1.0)
    }

    private var accentColor: Color {
        isDarkTheme ? Color(.sRGB, red: 0.361, green: 0.663, blue: 0.612, opacity: 1.0)
                    : Color(.sRGB, red: 0.118, green: 0.353, blue: 0.314, opacity: 1.0)
    }

    private var hairlineColor: Color {
        let baseOpacity = colorSchemeContrast == .increased ? 1.0 : 0.75
        return isDarkTheme
            ? Color(.sRGB, red: 0.24, green: 0.26, blue: 0.31, opacity: baseOpacity)
            : Color(.sRGB, red: 0.82, green: 0.80, blue: 0.75, opacity: baseOpacity)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(primaryInk)

                    Text(subtitle)
                        .font(.system(.subheadline, design: .default))
                        .foregroundStyle(secondaryInk)
                }

                Spacer(minLength: 8)

                Text(frameStatusBadgeText)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(effectivePlaying ? accentColor : secondaryInk)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(linenSurface, in: Capsule())
                    .overlay(Capsule().strokeBorder(effectivePlaying ? accentColor.opacity(0.4) : hairlineColor, lineWidth: 1))
                    .accessibilityLabel("动效状态 \(frameStatusBadgeText)")
            }

            // Lottie Canvas Stage
            ZStack(alignment: .bottomTrailing) {
                LottieAnimationView(
                    name: name,
                    loopMode: loopMode,
                    speed: currentSpeed,
                    isPlaying: effectivePlaying,
                    isDarkTheme: isDarkTheme,
                    scrubProgress: manualProgress,
                    allowMotionOverride: userExplicitlyPlayed,
                    onFinished: {
                        if loopMode == .playOnce {
                            isPlaying = false
                            manualProgress = 1.0
                            playbackAnchorProgress = 1.0
                        }
                    }
                )
                .aspectRatio(aspectRatio, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 170, maxHeight: 340)
                .contentShape(Rectangle())
                .onTapGesture {
                    togglePlayback()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(title) 交互动效图板")
                .accessibilityValue(subtitle)
                .accessibilityHint(effectivePlaying ? "轻点以暂停动效" : "轻点以播放动效")

                if !effectivePlaying {
                    if reduceMotion && !userExplicitlyPlayed {
                        Label("减弱动态效果 · 可拖动进度条或点播放", systemImage: "hand.draw")
                            .font(.system(.caption2, design: .default))
                            .foregroundStyle(secondaryInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(folioBackground.opacity(0.92), in: Capsule())
                            .overlay(Capsule().strokeBorder(hairlineColor, lineWidth: 1))
                            .padding(10)
                    } else if !autoPlay && !userExplicitlyPlayed {
                        Label("轻点播放动效", systemImage: "play.fill")
                            .font(.system(.caption2, design: .default).weight(.medium))
                            .foregroundStyle(accentColor)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(folioBackground.opacity(0.92), in: Capsule())
                            .overlay(Capsule().strokeBorder(accentColor.opacity(0.35), lineWidth: 1))
                            .padding(10)
                            .allowsHitTesting(false)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(hairlineColor, lineWidth: 1)
            )

            // Playback & Scrubbing Controls
            HStack(spacing: 10) {
                Button(action: togglePlayback) {
                    Image(systemName: effectivePlaying ? "pause.fill" : "play.fill")
                        .font(.system(.callout, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .foregroundStyle(folioBackground)
                        .background(accentColor, in: Circle())
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel(effectivePlaying ? "暂停动效" : "播放动效")

                Button(action: { stepFrame(delta: -12.0) }) {
                    Image(systemName: "backward.frame.fill")
                        .font(.system(.subheadline, weight: .medium))
                        .frame(width: 34, height: 34)
                        .foregroundStyle(primaryInk)
                        .background(linenSurface, in: Circle())
                        .overlay(Circle().strokeBorder(hairlineColor, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("后退 12 帧")

                Button(action: { stepFrame(delta: 12.0) }) {
                    Image(systemName: "forward.frame.fill")
                        .font(.system(.subheadline, weight: .medium))
                        .frame(width: 34, height: 34)
                        .foregroundStyle(primaryInk)
                        .background(linenSurface, in: Circle())
                        .overlay(Circle().strokeBorder(hairlineColor, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("前进 12 帧")

                LottieIsolatedScrubberBar(
                    isPlaying: effectivePlaying,
                    isVisible: isVisible,
                    manualProgress: manualProgress,
                    anchorDate: playbackAnchorDate,
                    anchorProgress: playbackAnchorProgress,
                    speed: currentSpeed,
                    duration: compiledMeta?.duration ?? 4.0,
                    loopMode: loopMode,
                    accentColor: accentColor,
                    trackColor: hairlineColor.opacity(0.65),
                    knobOutlineColor: folioBackground,
                    onScrub: { newProgress in
                        isPlaying = false
                        manualProgress = newProgress
                        playbackAnchorProgress = newProgress
                        playbackAnchorDate = Date()
                    }
                )

                Button(action: cycleSpeed) {
                    Text(speedLabel)
                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                        .foregroundStyle(accentColor)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(linenSurface, in: Capsule())
                        .overlay(Capsule().strokeBorder(accentColor.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("播放倍速 \(speedLabel)")
                .accessibilityHint("轻点切换 0.5 倍、1 倍或 1.5 倍速度")
            }

            // Concept Tags
            if !concepts.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(concepts, id: \.self) { concept in
                            Text(concept)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(secondaryInk)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(linenSurface, in: Capsule())
                                .overlay(Capsule().strokeBorder(hairlineColor, lineWidth: 1))
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(folioBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(hairlineColor, lineWidth: 1)
        )
        .onAppear {
            isVisible = true
            if compiledMeta == nil {
                compiledMeta = LottieCache.shared.compiledAnimation(named: name)
            }
            if reduceMotion && !userExplicitlyPlayed {
                let preview = LottieAnimationView.representativeStaticProgress(for: name, loopMode: loopMode)
                isPlaying = false
                manualProgress = preview
                playbackAnchorProgress = preview
            } else if effectivePlaying {
                playbackAnchorDate = Date()
            }
        }
        .onDisappear {
            if effectivePlaying {
                playbackAnchorProgress = currentEstimatedProgress(at: Date())
                playbackAnchorDate = Date()
            }
            isVisible = false
        }
        .onChange(of: name) { _, newName in
            compiledMeta = LottieCache.shared.compiledAnimation(named: newName)
            let newLoop: LottieLoopMode = newName.contains("seal") ? .playOnce : .loop
            let shouldAuto = autoPlay && !reduceMotion
            userExplicitlyPlayed = false
            isPlaying = shouldAuto
            if shouldAuto {
                manualProgress = nil
                playbackAnchorProgress = 0.0
                playbackAnchorDate = Date()
            } else {
                let preview = LottieAnimationView.representativeStaticProgress(for: newName, loopMode: newLoop)
                manualProgress = preview
                playbackAnchorProgress = preview
                playbackAnchorDate = Date()
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func currentEstimatedProgress(at date: Date) -> Double {
        if let p = manualProgress {
            return min(max(p, 0.0), 1.0)
        }
        let dur = compiledMeta?.duration ?? 4.0
        return LottieTimelineMath.progress(
            at: date,
            anchorDate: playbackAnchorDate,
            anchorProgress: playbackAnchorProgress,
            speed: currentSpeed,
            duration: dur,
            loopMode: loopMode
        )
    }

    private func togglePlayback() {
        let now = Date()
        if effectivePlaying {
            let frozen = currentEstimatedProgress(at: now)
            isPlaying = false
            manualProgress = frozen
            playbackAnchorProgress = frozen
            playbackAnchorDate = now
        } else {
            userExplicitlyPlayed = true
            var startAt = manualProgress ?? playbackAnchorProgress
            if loopMode == .playOnce && startAt >= 0.995 {
                startAt = 0.0
            }
            playbackAnchorProgress = startAt
            playbackAnchorDate = now
            manualProgress = nil
            isPlaying = true
        }
    }

    private func stepFrame(delta: Double) {
        let now = Date()
        let base = currentEstimatedProgress(at: now)
        let total = max(1.0, compiledMeta?.totalFrames ?? 240.0)
        let next = base + (delta / total)

        let resolved: Double
        if loopMode == .playOnce {
            resolved = min(1.0, max(0.0, next))
        } else {
            var wrapped = next.truncatingRemainder(dividingBy: 1.0)
            if wrapped < 0.0 { wrapped += 1.0 }
            resolved = wrapped
        }

        isPlaying = false
        manualProgress = resolved
        playbackAnchorProgress = resolved
        playbackAnchorDate = now
    }

    private func cycleSpeed() {
        let now = Date()
        if effectivePlaying {
            playbackAnchorProgress = currentEstimatedProgress(at: now)
            playbackAnchorDate = now
        }
        speedIndex = (speedIndex + 1) % Self.speedOptions.count
    }
}

// MARK: - Optional Third-Party Lottie SPM Hook

public enum LottieEngineBackend: Sendable {
    /// True if Airbnb's `lottie-ios` Swift package is linked into the target.
    /// The app defaults to its zero-dependency native SwiftUI engine (`LottieAnimationView`).
    public static var isThirdPartyLottieLinked: Bool {
        #if canImport(Lottie)
        return true
        #else
        return false
        #endif
    }
}
