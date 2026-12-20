import CoreGraphics
import Foundation
import SwiftUI

// MARK: - Static Thread-Safe Bundle Cache

/// Caches both decoded `LottieAnimationData` and pre-compiled `CompiledLottieAnimation`
/// instances in memory so each bundled Lottie JSON file is parsed, color-adapted,
/// and geometry-compiled only once across the app lifetime.
public final class LottieCache: @unchecked Sendable {
    public static let shared = LottieCache()

    private let lock = NSLock()
    private var rawStorage: [String: LottieAnimationData] = [:]
    private var compiledStorage: [String: CompiledLottieAnimation] = [:]

    private init() {}

    /// Fast O(1) memory-only lookup for an already-compiled animation (no disk I/O).
    public func cachedCompiledAnimation(named name: String, in bundle: Bundle = .main) -> CompiledLottieAnimation? {
        let cleanName = name.hasSuffix(".json") ? String(name.dropLast(5)) : name
        let cacheKey = "\(bundle.bundlePath)::\(cleanName)"
        lock.lock()
        let hit = compiledStorage[cacheKey]
        lock.unlock()
        return hit
    }

    /// Loads, compiles, and caches a named Lottie animation for zero-allocation rendering.
    public func compiledAnimation(named name: String, in bundle: Bundle = .main) -> CompiledLottieAnimation? {
        let cleanName = name.hasSuffix(".json") ? String(name.dropLast(5)) : name
        let cacheKey = "\(bundle.bundlePath)::\(cleanName)"

        lock.lock()
        if let cached = compiledStorage[cacheKey] {
            lock.unlock()
            return cached
        }
        let existingRaw = rawStorage[cacheKey]
        lock.unlock()

        let decoded: LottieAnimationData
        if let existingRaw {
            decoded = existingRaw
        } else {
            guard let url = resolveURL(for: cleanName, in: bundle),
                  let data = try? Data(contentsOf: url),
                  let parsed = try? JSONDecoder().decode(LottieAnimationData.self, from: data)
            else {
                return nil
            }
            decoded = parsed
        }

        let compiled = CompiledLottieAnimation(from: decoded)

        lock.lock()
        rawStorage[cacheKey] = decoded
        compiledStorage[cacheKey] = compiled
        lock.unlock()
        return compiled
    }

    /// Loads and caches a named raw Lottie JSON animation from the given bundle.
    /// Searches `Lottie/`, `Resources/Lottie/`, and the bundle root automatically.
    public func animation(named name: String, in bundle: Bundle = .main) -> LottieAnimationData? {
        let cleanName = name.hasSuffix(".json") ? String(name.dropLast(5)) : name
        let cacheKey = "\(bundle.bundlePath)::\(cleanName)"

        lock.lock()
        if let cached = rawStorage[cacheKey] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard let url = resolveURL(for: cleanName, in: bundle),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(LottieAnimationData.self, from: data)
        else {
            return nil
        }

        let compiled = CompiledLottieAnimation(from: decoded)

        lock.lock()
        rawStorage[cacheKey] = decoded
        compiledStorage[cacheKey] = compiled
        lock.unlock()
        return decoded
    }

    /// Inserts a pre-decoded animation directly into the cache (useful for previews & tests).
    public func store(_ animation: LottieAnimationData, forKey key: String) {
        let compiled = CompiledLottieAnimation(from: animation)
        lock.lock()
        rawStorage[key] = animation
        compiledStorage[key] = compiled
        lock.unlock()
    }

    public func clear() {
        lock.lock()
        rawStorage.removeAll()
        compiledStorage.removeAll()
        lock.unlock()
    }

    private func resolveURL(for cleanName: String, in bundle: Bundle) -> URL? {
        if let url = bundle.url(forResource: cleanName, withExtension: "json", subdirectory: "Lottie") {
            return url
        }
        if let url = bundle.url(forResource: cleanName, withExtension: "json", subdirectory: "Resources/Lottie") {
            return url
        }
        return bundle.url(forResource: cleanName, withExtension: "json")
    }
}

// MARK: - Theme-Aware Editorial Color Adapter (Compile-Time Only)

/// Remaps Warm Paper Editorial Monograph palette colors inside Lottie JSONs
/// to their calibrated Deep Ink equivalents when `isDarkTheme == true`.
/// Called once at compile time inside `CompiledLottieAnimation` so rendering
/// performs zero per-frame RGB distance calculations.
public enum LottieThemeAdapter {
    private struct PalettePair {
        let paper: (Double, Double, Double)
        let ink: (Double, Double, Double)
    }

    private static let mappings: [PalettePair] = [
        // Botanical Pine #1E5A50 -> Seafoam #5CA99C
        PalettePair(paper: (0.118, 0.353, 0.314), ink: (0.361, 0.663, 0.612)),
        // Charcoal Ink #1A1B1E -> Warm Ivory #ECEAE4
        PalettePair(paper: (0.102, 0.106, 0.118), ink: (0.925, 0.918, 0.894)),
        // Graphite Secondary #4E535E -> Silvered Ash #A9AEB8
        PalettePair(paper: (0.306, 0.325, 0.369), ink: (0.663, 0.682, 0.722)),
        // Terracotta Pitfall #A85328 -> Warm Amber-Terracotta #DF8A5D
        PalettePair(paper: (0.659, 0.325, 0.157), ink: (0.875, 0.541, 0.365)),
        // Sage Verified #266A4A -> Luminous Sage #65B98E
        PalettePair(paper: (0.149, 0.416, 0.290), ink: (0.396, 0.725, 0.557)),
        // Pressed Linen Surface #EDE8DD -> Slate Linen #24272E
        PalettePair(paper: (0.929, 0.910, 0.867), ink: (0.141, 0.153, 0.180)),
        // Cotton Folio Surface #FCFBF8 -> Charcoal Folio #1C1E23
        PalettePair(paper: (0.988, 0.984, 0.973), ink: (0.110, 0.118, 0.137)),
        // Soft Pine Wash #E4EFEA -> Deep Pine Wash #1E3330
        PalettePair(paper: (0.894, 0.937, 0.918), ink: (0.118, 0.200, 0.188)),
        // Soft Terracotta Wash #F7EAE3 -> Deep Terracotta Wash #35231C
        PalettePair(paper: (0.969, 0.918, 0.890), ink: (0.208, 0.137, 0.110)),
        // Soft Sage Wash #E4F1EA -> Deep Sage Wash #1B3227
        PalettePair(paper: (0.894, 0.945, 0.918), ink: (0.106, 0.196, 0.153)),
        // Editorial Hairline #D8D3C8 -> Slate Hairline #323640
        PalettePair(paper: (0.847, 0.827, 0.784), ink: (0.196, 0.212, 0.251)),
    ]

    public static func adaptRGBA(_ rgba: [Double], isDarkTheme: Bool) -> (r: Double, g: Double, b: Double, a: Double) {
        let rawR = rgba.count > 0 ? rgba[0] : 0.0
        let rawG = rgba.count > 1 ? rgba[1] : 0.0
        let rawB = rgba.count > 2 ? rgba[2] : 0.0
        let rawA = rgba.count > 3 ? rgba[3] : 1.0

        let scale = (rawR > 1.0 || rawG > 1.0 || rawB > 1.0) ? 255.0 : 1.0
        let r = min(max(rawR / scale, 0.0), 1.0)
        let g = min(max(rawG / scale, 0.0), 1.0)
        let b = min(max(rawB / scale, 0.0), 1.0)
        let a = rawA > 1.0 ? min(rawA / 255.0, 1.0) : min(max(rawA, 0.0), 1.0)

        guard isDarkTheme else {
            return (r, g, b, a)
        }

        var bestIndex = -1
        var bestDistSq = Double.greatestFiniteMagnitude
        for (idx, pair) in mappings.enumerated() {
            let dr = r - pair.paper.0
            let dg = g - pair.paper.1
            let db = b - pair.paper.2
            let distSq = dr * dr + dg * dg + db * db
            if distSq < bestDistSq {
                bestDistSq = distSq
                bestIndex = idx
            }
        }

        if bestIndex >= 0 && bestDistSq < 0.012 {
            let ink = mappings[bestIndex].ink
            return (ink.0, ink.1, ink.2, a)
        }

        let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
        if lum > 0.72 {
            let factor = 0.18
            return (r * factor, g * factor, b * factor, a)
        } else if lum < 0.28 {
            return (min(1.0, r + 0.65), min(1.0, g + 0.65), min(1.0, b + 0.65), a)
        }
        return (min(1.0, r * 1.25), min(1.0, g * 1.25), min(1.0, b * 1.25), a)
    }
}

// MARK: - Pre-Compiled Zero-Allocation Representation

/// Pre-baked cubic-bezier easing coefficients with fast stack-only 3-step Newton-Raphson solver.
public struct CompiledCubicBezier: Sendable {
    let isLinear: Bool
    let ax: Double
    let bx: Double
    let cx: Double
    let ay: Double
    let by: Double
    let cy: Double

    init(x1: Double, y1: Double, x2: Double, y2: Double) {
        if abs(x1 - y1) < 1e-6 && abs(x2 - y2) < 1e-6 {
            self.isLinear = true
            self.ax = 0.0
            self.bx = 0.0
            self.cx = 0.0
            self.ay = 0.0
            self.by = 0.0
            self.cy = 0.0
        } else {
            self.isLinear = false
            let cxVal = 3.0 * x1
            let bxVal = 3.0 * (x2 - x1) - cxVal
            let axVal = 1.0 - cxVal - bxVal
            let cyVal = 3.0 * y1
            let byVal = 3.0 * (y2 - y1) - cyVal
            let ayVal = 1.0 - cyVal - byVal
            self.ax = axVal
            self.bx = bxVal
            self.cx = cxVal
            self.ay = ayVal
            self.by = byVal
            self.cy = cyVal
        }
    }

    @inline(__always)
    func solve(_ x: Double) -> Double {
        if x <= 0.0 { return 0.0 }
        if x >= 1.0 { return 1.0 }
        if isLinear { return x }

        // Fast 3-step Newton-Raphson path (converges to < 1e-5 for standard easing curves)
        var t = x
        var converged = false
        for _ in 0..<4 {
            let err = ((ax * t + bx) * t + cx) * t - x
            if abs(err) < 1e-5 {
                converged = true
                break
            }
            let d = (3.0 * ax * t + 2.0 * bx) * t + cx
            if abs(d) < 1e-6 { break }
            let next = t - err / d
            if next < 0.0 || next > 1.0 { break }
            t = next
        }

        if converged {
            return ((ay * t + by) * t + cy) * t
        }

        // Bisection fallback for extreme/flat tangents
        var lo = 0.0
        var hi = 1.0
        t = x
        for _ in 0..<12 {
            let err = ((ax * t + bx) * t + cx) * t - x
            if abs(err) < 1e-5 { break }
            if err < 0.0 {
                lo = t
            } else {
                hi = t
            }
            t = 0.5 * (lo + hi)
        }
        return ((ay * t + by) * t + cy) * t
    }
}

public struct CompiledRGBA: Sendable {
    let r: Double
    let g: Double
    let b: Double
    let a: Double

    @inline(__always)
    func toColor(opacityScale: Double = 1.0) -> Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: a * opacityScale)
    }

    @inline(__always)
    static func lerp(_ c0: CompiledRGBA, _ c1: CompiledRGBA, t: Double, opacityScale: Double) -> Color {
        Color(
            .sRGB,
            red: c0.r + (c1.r - c0.r) * t,
            green: c0.g + (c1.g - c0.g) * t,
            blue: c0.b + (c1.b - c0.b) * t,
            opacity: (c0.a + (c1.a - c0.a) * t) * opacityScale
        )
    }
}

struct CompiledScalarKeyframe: Sendable {
    let startTime: Double
    let endTime: Double
    let invDuration: Double
    let startValue: Double
    let endValue: Double
    let hold: Bool
    let bezier: CompiledCubicBezier?
}

struct CompiledScalar: Sendable {
    let isAnimated: Bool
    let staticValue: Double
    let keyframes: [CompiledScalarKeyframe]
    let firstTime: Double
    let lastTime: Double
    let lastValue: Double

    init(from prop: LottieAnimatedScalar) {
        guard prop.isAnimated, !prop.keyframes.isEmpty else {
            self.isAnimated = false
            self.staticValue = prop.staticValue
            self.keyframes = []
            self.firstTime = 0.0
            self.lastTime = 0.0
            self.lastValue = prop.staticValue
            return
        }

        let raw = prop.keyframes
        let firstVal = raw[0].startValue.first ?? prop.staticValue
        var compiled: [CompiledScalarKeyframe] = []
        if raw.count > 1 {
            compiled.reserveCapacity(raw.count - 1)
            for idx in 0..<(raw.count - 1) {
                let k0 = raw[idx]
                let k1 = raw[idx + 1]
                let sVal = k0.startValue.first ?? prop.staticValue
                let eVal = k0.endValue?.first ?? k1.startValue.first ?? sVal
                let dt = k1.time - k0.time
                let isHold = k0.hold || dt <= 1e-6 || abs(eVal - sVal) < 1e-7
                let bezier: CompiledCubicBezier?
                if !isHold, let o = k0.outTangent, let i = k0.inTangent {
                    bezier = CompiledCubicBezier(x1: o.x, y1: o.y, x2: i.x, y2: i.y)
                } else {
                    bezier = nil
                }
                compiled.append(CompiledScalarKeyframe(
                    startTime: k0.time,
                    endTime: k1.time,
                    invDuration: dt > 1e-6 ? (1.0 / dt) : 0.0,
                    startValue: sVal,
                    endValue: eVal,
                    hold: isHold,
                    bezier: bezier
                ))
            }
        }

        let lastKf = raw[raw.count - 1]
        let finalVal = lastKf.startValue.first ?? lastKf.endValue?.first ?? firstVal

        // Collapse degenerate keyframe tracks where every value is identical
        let allEqual = compiled.allSatisfy { abs($0.startValue - firstVal) < 1e-7 && abs($0.endValue - firstVal) < 1e-7 }
            && abs(finalVal - firstVal) < 1e-7

        if allEqual {
            self.isAnimated = false
            self.staticValue = firstVal
            self.keyframes = []
            self.firstTime = 0.0
            self.lastTime = 0.0
            self.lastValue = firstVal
        } else {
            self.isAnimated = true
            self.staticValue = firstVal
            self.keyframes = compiled
            self.firstTime = raw[0].time
            self.lastTime = lastKf.time
            self.lastValue = finalVal
        }
    }

    @inline(__always)
    func evaluate(at frame: Double) -> Double {
        if !isAnimated { return staticValue }
        if frame <= firstTime { return staticValue }
        if frame >= lastTime { return lastValue }
        for seg in keyframes {
            if frame <= seg.endTime {
                if seg.hold { return seg.startValue }
                let linear = min(max((frame - seg.startTime) * seg.invDuration, 0.0), 1.0)
                let t = seg.bezier?.solve(linear) ?? linear
                return seg.startValue + (seg.endValue - seg.startValue) * t
            }
        }
        return lastValue
    }
}

struct CompiledVec2Keyframe: Sendable {
    let startTime: Double
    let endTime: Double
    let invDuration: Double
    let startX: Double
    let startY: Double
    let endX: Double
    let endY: Double
    let hold: Bool
    let bezier: CompiledCubicBezier?
}

struct CompiledVec2: Sendable {
    let isAnimated: Bool
    let isSeparated: Bool
    let staticX: Double
    let staticY: Double
    let keyframes: [CompiledVec2Keyframe]
    let firstTime: Double
    let lastTime: Double
    let lastX: Double
    let lastY: Double
    let separatedX: CompiledScalar?
    let separatedY: CompiledScalar?

    init(from prop: LottieAnimatedVector) {
        if prop.isSeparated, let sx = prop.separatedX, let sy = prop.separatedY {
            let csx = CompiledScalar(from: sx)
            let csy = CompiledScalar(from: sy)
            self.isSeparated = true
            self.isAnimated = csx.isAnimated || csy.isAnimated
            self.staticX = csx.staticValue
            self.staticY = csy.staticValue
            self.keyframes = []
            self.firstTime = 0.0
            self.lastTime = 0.0
            self.lastX = csx.staticValue
            self.lastY = csy.staticValue
            self.separatedX = csx
            self.separatedY = csy
            return
        }

        self.isSeparated = false
        self.separatedX = nil
        self.separatedY = nil

        let defX = prop.staticValue.count > 0 ? prop.staticValue[0] : 0.0
        let defY = prop.staticValue.count > 1 ? prop.staticValue[1] : 0.0

        guard prop.isAnimated, !prop.keyframes.isEmpty else {
            self.isAnimated = false
            self.staticX = defX
            self.staticY = defY
            self.keyframes = []
            self.firstTime = 0.0
            self.lastTime = 0.0
            self.lastX = defX
            self.lastY = defY
            return
        }

        let raw = prop.keyframes
        let firstX = raw[0].startValue.count > 0 ? raw[0].startValue[0] : defX
        let firstY = raw[0].startValue.count > 1 ? raw[0].startValue[1] : defY

        var compiled: [CompiledVec2Keyframe] = []
        if raw.count > 1 {
            compiled.reserveCapacity(raw.count - 1)
            for idx in 0..<(raw.count - 1) {
                let k0 = raw[idx]
                let k1 = raw[idx + 1]
                let sx = k0.startValue.count > 0 ? k0.startValue[0] : defX
                let sy = k0.startValue.count > 1 ? k0.startValue[1] : defY
                let endSrc = (k0.endValue?.isEmpty == false) ? k0.endValue! : k1.startValue
                let ex = endSrc.count > 0 ? endSrc[0] : sx
                let ey = endSrc.count > 1 ? endSrc[1] : sy
                let dt = k1.time - k0.time
                let isHold = k0.hold || dt <= 1e-6 || (abs(ex - sx) < 1e-7 && abs(ey - sy) < 1e-7)
                let bezier: CompiledCubicBezier?
                if !isHold, let o = k0.outTangent, let i = k0.inTangent {
                    bezier = CompiledCubicBezier(x1: o.x, y1: o.y, x2: i.x, y2: i.y)
                } else {
                    bezier = nil
                }
                compiled.append(CompiledVec2Keyframe(
                    startTime: k0.time,
                    endTime: k1.time,
                    invDuration: dt > 1e-6 ? (1.0 / dt) : 0.0,
                    startX: sx,
                    startY: sy,
                    endX: ex,
                    endY: ey,
                    hold: isHold,
                    bezier: bezier
                ))
            }
        }

        let lastKf = raw[raw.count - 1]
        let lastSrc = lastKf.startValue.isEmpty ? (lastKf.endValue ?? prop.staticValue) : lastKf.startValue
        let endX = lastSrc.count > 0 ? lastSrc[0] : firstX
        let endY = lastSrc.count > 1 ? lastSrc[1] : firstY

        let allEqual = compiled.allSatisfy {
            abs($0.startX - firstX) < 1e-7 && abs($0.startY - firstY) < 1e-7
                && abs($0.endX - firstX) < 1e-7 && abs($0.endY - firstY) < 1e-7
        } && abs(endX - firstX) < 1e-7 && abs(endY - firstY) < 1e-7

        if allEqual {
            self.isAnimated = false
            self.staticX = firstX
            self.staticY = firstY
            self.keyframes = []
            self.firstTime = 0.0
            self.lastTime = 0.0
            self.lastX = firstX
            self.lastY = firstY
        } else {
            self.isAnimated = true
            self.staticX = firstX
            self.staticY = firstY
            self.keyframes = compiled
            self.firstTime = raw[0].time
            self.lastTime = lastKf.time
            self.lastX = endX
            self.lastY = endY
        }
    }

    @inline(__always)
    func evaluate(at frame: Double) -> (Double, Double) {
        if !isAnimated { return (staticX, staticY) }
        if isSeparated, let sx = separatedX, let sy = separatedY {
            return (sx.evaluate(at: frame), sy.evaluate(at: frame))
        }
        if frame <= firstTime { return (staticX, staticY) }
        if frame >= lastTime { return (lastX, lastY) }
        for seg in keyframes {
            if frame <= seg.endTime {
                if seg.hold { return (seg.startX, seg.startY) }
                let linear = min(max((frame - seg.startTime) * seg.invDuration, 0.0), 1.0)
                let t = seg.bezier?.solve(linear) ?? linear
                return (
                    seg.startX + (seg.endX - seg.startX) * t,
                    seg.startY + (seg.endY - seg.startY) * t
                )
            }
        }
        return (lastX, lastY)
    }

    @inline(__always)
    func evaluatePoint(at frame: Double) -> CGPoint {
        let v = evaluate(at: frame)
        return CGPoint(x: CGFloat(v.0), y: CGFloat(v.1))
    }
}

struct CompiledColorKeyframe: Sendable {
    let startTime: Double
    let endTime: Double
    let invDuration: Double
    let lightStart: CompiledRGBA
    let lightEnd: CompiledRGBA
    let darkStart: CompiledRGBA
    let darkEnd: CompiledRGBA
    let hold: Bool
    let bezier: CompiledCubicBezier?
}

struct CompiledColor: Sendable {
    let isAnimated: Bool
    let staticLightRGBA: CompiledRGBA
    let staticDarkRGBA: CompiledRGBA
    let lastLightRGBA: CompiledRGBA
    let lastDarkRGBA: CompiledRGBA
    let firstTime: Double
    let lastTime: Double
    let keyframes: [CompiledColorKeyframe]

    private static func makeRGBA(_ raw: [Double], isDarkTheme: Bool) -> CompiledRGBA {
        let c = LottieThemeAdapter.adaptRGBA(raw, isDarkTheme: isDarkTheme)
        return CompiledRGBA(r: c.r, g: c.g, b: c.b, a: c.a)
    }

    init(from prop: LottieAnimatedColor) {
        guard prop.isAnimated, !prop.keyframes.isEmpty else {
            let l = Self.makeRGBA(prop.staticValue, isDarkTheme: false)
            let d = Self.makeRGBA(prop.staticValue, isDarkTheme: true)
            self.isAnimated = false
            self.staticLightRGBA = l
            self.staticDarkRGBA = d
            self.lastLightRGBA = l
            self.lastDarkRGBA = d
            self.firstTime = 0.0
            self.lastTime = 0.0
            self.keyframes = []
            return
        }

        let raw = prop.keyframes
        let firstRaw = raw[0].startValue.isEmpty ? prop.staticValue : raw[0].startValue
        let firstL = Self.makeRGBA(firstRaw, isDarkTheme: false)
        let firstD = Self.makeRGBA(firstRaw, isDarkTheme: true)

        var compiled: [CompiledColorKeyframe] = []
        if raw.count > 1 {
            compiled.reserveCapacity(raw.count - 1)
            for idx in 0..<(raw.count - 1) {
                let k0 = raw[idx]
                let k1 = raw[idx + 1]
                let sRaw = k0.startValue.isEmpty ? prop.staticValue : k0.startValue
                let eRaw = (k0.endValue?.isEmpty == false) ? k0.endValue! : (k1.startValue.isEmpty ? sRaw : k1.startValue)
                let dt = k1.time - k0.time
                let isHold = k0.hold || dt <= 1e-6
                let bezier: CompiledCubicBezier?
                if !isHold, let o = k0.outTangent, let i = k0.inTangent {
                    bezier = CompiledCubicBezier(x1: o.x, y1: o.y, x2: i.x, y2: i.y)
                } else {
                    bezier = nil
                }
                compiled.append(CompiledColorKeyframe(
                    startTime: k0.time,
                    endTime: k1.time,
                    invDuration: dt > 1e-6 ? (1.0 / dt) : 0.0,
                    lightStart: Self.makeRGBA(sRaw, isDarkTheme: false),
                    lightEnd: Self.makeRGBA(eRaw, isDarkTheme: false),
                    darkStart: Self.makeRGBA(sRaw, isDarkTheme: true),
                    darkEnd: Self.makeRGBA(eRaw, isDarkTheme: true),
                    hold: isHold,
                    bezier: bezier
                ))
            }
        }

        let lastKf = raw[raw.count - 1]
        let lastRaw = lastKf.startValue.isEmpty ? (lastKf.endValue ?? prop.staticValue) : lastKf.startValue

        self.isAnimated = true
        self.staticLightRGBA = firstL
        self.staticDarkRGBA = firstD
        self.lastLightRGBA = Self.makeRGBA(lastRaw, isDarkTheme: false)
        self.lastDarkRGBA = Self.makeRGBA(lastRaw, isDarkTheme: true)
        self.firstTime = raw[0].time
        self.lastTime = lastKf.time
        self.keyframes = compiled
    }

    @inline(__always)
    func evaluate(at frame: Double, isDarkTheme: Bool, opacityScale: Double) -> Color {
        if !isAnimated {
            let base = isDarkTheme ? staticDarkRGBA : staticLightRGBA
            return base.toColor(opacityScale: opacityScale)
        }
        if frame <= firstTime {
            let base = isDarkTheme ? staticDarkRGBA : staticLightRGBA
            return base.toColor(opacityScale: opacityScale)
        }
        if frame >= lastTime {
            let base = isDarkTheme ? lastDarkRGBA : lastLightRGBA
            return base.toColor(opacityScale: opacityScale)
        }
        for seg in keyframes {
            if frame <= seg.endTime {
                let c0 = isDarkTheme ? seg.darkStart : seg.lightStart
                if seg.hold {
                    return c0.toColor(opacityScale: opacityScale)
                }
                let c1 = isDarkTheme ? seg.darkEnd : seg.lightEnd
                let linear = min(max((frame - seg.startTime) * seg.invDuration, 0.0), 1.0)
                let t = seg.bezier?.solve(linear) ?? linear
                return CompiledRGBA.lerp(c0, c1, t: t, opacityScale: opacityScale)
            }
        }
        let fallback = isDarkTheme ? lastDarkRGBA : lastLightRGBA
        return fallback.toColor(opacityScale: opacityScale)
    }
}

struct CompiledTransform {
    let isStaticMatrix: Bool
    let isIdentityMatrix: Bool
    let staticMatrix: CGAffineTransform
    let isOpacityStatic: Bool
    let staticOpacity: Double

    let opacity: CompiledScalar
    let position: CompiledVec2
    let anchorPoint: CompiledVec2
    let scale: CompiledVec2
    let rotation: CompiledScalar
    let skew: CompiledScalar?
    let skewAxis: CompiledScalar?

    init(from tr: LottieTransform) {
        let cOpacity = CompiledScalar(from: tr.opacity)
        let cPos = CompiledVec2(from: tr.position)
        let cAnchor = CompiledVec2(from: tr.anchorPoint)
        let cScale = CompiledVec2(from: tr.scale)
        let cRot = CompiledScalar(from: tr.rotation)
        let cSkew = tr.skew.map { CompiledScalar(from: $0) }
        let cSkewAxis = tr.skewAxis.map { CompiledScalar(from: $0) }

        self.opacity = cOpacity
        self.position = cPos
        self.anchorPoint = cAnchor
        self.scale = cScale
        self.rotation = cRot
        self.skew = cSkew
        self.skewAxis = cSkewAxis

        self.isOpacityStatic = !cOpacity.isAnimated
        self.staticOpacity = min(max(cOpacity.staticValue / 100.0, 0.0), 1.0)

        let matrixStatic = !cPos.isAnimated
            && !cAnchor.isAnimated
            && !cScale.isAnimated
            && !cRot.isAnimated
            && !(cSkew?.isAnimated ?? false)
            && !(cSkewAxis?.isAnimated ?? false)
        self.isStaticMatrix = matrixStatic

        if matrixStatic {
            let m = Self.composeMatrix(
                pos: (cPos.staticX, cPos.staticY),
                anchor: (cAnchor.staticX, cAnchor.staticY),
                scale: (cScale.staticX, cScale.staticY),
                rotationDeg: cRot.staticValue,
                skewDeg: cSkew?.staticValue ?? 0.0,
                skewAxisDeg: cSkewAxis?.staticValue ?? 0.0
            )
            self.staticMatrix = m
            self.isIdentityMatrix = m.isIdentity
        } else {
            self.staticMatrix = .identity
            self.isIdentityMatrix = false
        }
    }

    @inline(__always)
    func evaluateOpacity(at frame: Double) -> Double {
        if isOpacityStatic { return staticOpacity }
        return min(max(opacity.evaluate(at: frame) / 100.0, 0.0), 1.0)
    }

    @inline(__always)
    func evaluateMatrix(at frame: Double) -> CGAffineTransform {
        if isStaticMatrix { return staticMatrix }
        let pos = position.evaluate(at: frame)
        let anchor = anchorPoint.evaluate(at: frame)
        let scl = scale.evaluate(at: frame)
        let rotDeg = rotation.evaluate(at: frame)
        let skewDeg = skew?.evaluate(at: frame) ?? 0.0
        let skewAxisDeg = skewAxis?.evaluate(at: frame) ?? 0.0
        return Self.composeMatrix(
            pos: pos,
            anchor: anchor,
            scale: scl,
            rotationDeg: rotDeg,
            skewDeg: skewDeg,
            skewAxisDeg: skewAxisDeg
        )
    }

    @inline(__always)
    private static func composeMatrix(
        pos: (Double, Double),
        anchor: (Double, Double),
        scale: (Double, Double),
        rotationDeg: Double,
        skewDeg: Double,
        skewAxisDeg: Double
    ) -> CGAffineTransform {
        let sx = scale.0 / 100.0
        let sy = scale.1 / 100.0
        let rotationRad = rotationDeg * .pi / 180.0

        var matrix = CGAffineTransform.identity
        if abs(pos.0) > 1e-6 || abs(pos.1) > 1e-6 {
            matrix = matrix.translatedBy(x: CGFloat(pos.0), y: CGFloat(pos.1))
        }
        if abs(rotationRad) > 1e-6 {
            matrix = matrix.rotated(by: CGFloat(rotationRad))
        }
        if abs(skewDeg) > 1e-4 {
            let axisRad = skewAxisDeg * .pi / 180.0
            let skewTan = tan(-skewDeg * .pi / 180.0)
            if abs(axisRad) > 1e-6 {
                matrix = matrix.rotated(by: CGFloat(-axisRad))
            }
            let skewMatrix = CGAffineTransform(a: 1.0, b: 0.0, c: CGFloat(skewTan), d: 1.0, tx: 0.0, ty: 0.0)
            matrix = skewMatrix.concatenating(matrix)
            if abs(axisRad) > 1e-6 {
                matrix = matrix.rotated(by: CGFloat(axisRad))
            }
        }
        if abs(sx - 1.0) > 1e-6 || abs(sy - 1.0) > 1e-6 {
            matrix = matrix.scaledBy(x: CGFloat(sx), y: CGFloat(sy))
        }
        if abs(anchor.0) > 1e-6 || abs(anchor.1) > 1e-6 {
            matrix = matrix.translatedBy(x: CGFloat(-anchor.0), y: CGFloat(-anchor.1))
        }
        return matrix
    }
}

struct CompiledTrimPath {
    let isStatic: Bool
    let start: CompiledScalar
    let end: CompiledScalar
    let offset: CompiledScalar

    init(from tm: LottieTrimPath) {
        let cs = CompiledScalar(from: tm.start)
        let ce = CompiledScalar(from: tm.end)
        let co = CompiledScalar(from: tm.offset)
        self.start = cs
        self.end = ce
        self.offset = co
        self.isStatic = !cs.isAnimated && !ce.isAnimated && !co.isAnimated
    }

    @inline(__always)
    func apply(to path: Path, at frame: Double) -> Path {
        let rawS = min(max(start.evaluate(at: frame) / 100.0, 0.0), 1.0)
        let rawE = min(max(end.evaluate(at: frame) / 100.0, 0.0), 1.0)
        let s = min(rawS, rawE)
        let e = max(rawS, rawE)

        let span = e - s
        if span <= 1e-4 { return Path() }
        if span >= 0.9999 { return path }

        let offsetDeg = offset.evaluate(at: frame)
        let offsetNorm = (offsetDeg / 360.0).truncatingRemainder(dividingBy: 1.0)

        var trimStart = (s + offsetNorm).truncatingRemainder(dividingBy: 1.0)
        if trimStart < 0.0 { trimStart += 1.0 }
        trimStart = min(max(trimStart, 0.0), 1.0)
        let trimEnd = trimStart + span

        if trimEnd <= 1.0 {
            let clampedEnd = min(max(trimEnd, trimStart), 1.0)
            return path.trimmedPath(from: CGFloat(trimStart), to: CGFloat(clampedEnd))
        } else {
            var combined = trimStart < 1.0 ? path.trimmedPath(from: CGFloat(trimStart), to: CGFloat(1.0)) : Path()
            let wrappedEnd = min(max(trimEnd - 1.0, 0.0), 1.0)
            if wrappedEnd > 1e-4 {
                combined.addPath(path.trimmedPath(from: CGFloat(0.0), to: CGFloat(wrappedEnd)))
            }
            return combined
        }
    }
}

enum CompiledGeometry {
    case staticPath(Path)
    case dynamicRect(position: CompiledVec2, size: CompiledVec2, cornerRadius: CompiledScalar)
    case dynamicEllipse(position: CompiledVec2, size: CompiledVec2, direction: Int)
    case dynamicBezier(LottieAnimatedPath)

    var isStatic: Bool {
        if case .staticPath = self { return true }
        return false
    }

    @inline(__always)
    func evaluatePath(at frame: Double) -> Path {
        switch self {
        case .staticPath(let path):
            return path
        case .dynamicRect(let posProp, let sizeProp, let radiusProp):
            let center = posProp.evaluatePoint(at: frame)
            let sz = sizeProp.evaluate(at: frame)
            let w = CGFloat(max(0.0, sz.0))
            let h = CGFloat(max(0.0, sz.1))
            let rawR = CGFloat(max(0.0, radiusProp.evaluate(at: frame)))
            let r = min(rawR, min(w, h) * CGFloat(0.5))
            let cgRect = CGRect(x: center.x - w * CGFloat(0.5), y: center.y - h * CGFloat(0.5), width: w, height: h)
            if r > CGFloat(0.001) {
                return Path(roundedRect: cgRect, cornerRadius: r, style: .continuous)
            }
            return Path(cgRect)
        case .dynamicEllipse(let posProp, let sizeProp, let direction):
            let center = posProp.evaluatePoint(at: frame)
            let sz = sizeProp.evaluate(at: frame)
            return LottieEvaluator.buildEllipsePathFromValues(
                center: center,
                rx: CGFloat(max(0.0, sz.0 * 0.5)),
                ry: CGFloat(max(0.0, sz.1 * 0.5)),
                direction: direction
            )
        case .dynamicBezier(let animPath):
            let bezier = LottieEvaluator.evaluateBezierShape(animPath, at: frame)
            return LottieEvaluator.buildPath(from: bezier)
        }
    }
}

struct CompiledFill {
    let fillStyle: FillStyle
    let color: CompiledColor
    let opacity: CompiledScalar
    let staticLightColor: Color?
    let staticDarkColor: Color?
    let isStaticInvisible: Bool

    init(from fl: LottieFillStyle) {
        self.fillStyle = FillStyle(eoFill: fl.fillRule == 2, antialiased: true)
        let cColor = CompiledColor(from: fl.color)
        let cOpacity = CompiledScalar(from: fl.opacity)
        self.color = cColor
        self.opacity = cOpacity

        if !cOpacity.isAnimated {
            let op = min(max(cOpacity.staticValue / 100.0, 0.0), 1.0)
            self.isStaticInvisible = op <= 1e-4
            if !cColor.isAnimated {
                self.staticLightColor = cColor.staticLightRGBA.toColor(opacityScale: op)
                self.staticDarkColor = cColor.staticDarkRGBA.toColor(opacityScale: op)
            } else {
                self.staticLightColor = nil
                self.staticDarkColor = nil
            }
        } else {
            self.isStaticInvisible = false
            self.staticLightColor = nil
            self.staticDarkColor = nil
        }
    }

    @inline(__always)
    func resolveColor(at frame: Double, isDarkTheme: Bool) -> Color? {
        if isStaticInvisible { return nil }
        if let light = staticLightColor, let dark = staticDarkColor {
            return isDarkTheme ? dark : light
        }
        let op = min(max(opacity.evaluate(at: frame) / 100.0, 0.0), 1.0)
        guard op > 1e-4 else { return nil }
        return color.evaluate(at: frame, isDarkTheme: isDarkTheme, opacityScale: op)
    }
}

struct CompiledStrokeDash {
    let isOffset: Bool
    let value: CompiledScalar
}

struct CompiledStroke {
    let color: CompiledColor
    let opacity: CompiledScalar
    let width: CompiledScalar
    let lineCap: CGLineCap
    let lineJoin: CGLineJoin
    let miterLimit: CGFloat
    let dashes: [CompiledStrokeDash]
    let staticStrokeStyle: StrokeStyle?
    let staticLightColor: Color?
    let staticDarkColor: Color?
    let isStaticInvisible: Bool

    init(from st: LottieStrokeStyle) {
        let cColor = CompiledColor(from: st.color)
        let cOpacity = CompiledScalar(from: st.opacity)
        let cWidth = CompiledScalar(from: st.width)

        let cap: CGLineCap
        switch st.lineCap {
        case 1: cap = .butt
        case 3: cap = .square
        default: cap = .round
        }

        let join: CGLineJoin
        switch st.lineJoin {
        case 1: join = .miter
        case 3: join = .bevel
        default: join = .round
        }

        let compiledDashes: [CompiledStrokeDash] = (st.dashes ?? []).map {
            CompiledStrokeDash(isOffset: $0.type == "o", value: CompiledScalar(from: $0.value))
        }

        self.color = cColor
        self.opacity = cOpacity
        self.width = cWidth
        self.lineCap = cap
        self.lineJoin = join
        self.miterLimit = CGFloat(st.miterLimit)
        self.dashes = compiledDashes

        let opStatic = !cOpacity.isAnimated
        let opVal = min(max(cOpacity.staticValue / 100.0, 0.0), 1.0)
        let widthStatic = !cWidth.isAnimated
        let widthVal = max(0.0, cWidth.staticValue)
        let dashesStatic = compiledDashes.allSatisfy { !$0.value.isAnimated }

        self.isStaticInvisible = (opStatic && opVal <= 1e-4) || (widthStatic && widthVal <= 1e-4)

        if opStatic && !cColor.isAnimated && !self.isStaticInvisible {
            self.staticLightColor = cColor.staticLightRGBA.toColor(opacityScale: opVal)
            self.staticDarkColor = cColor.staticDarkRGBA.toColor(opacityScale: opVal)
        } else {
            self.staticLightColor = nil
            self.staticDarkColor = nil
        }

        if widthStatic && dashesStatic && widthVal > 1e-4 {
            var dashPattern: [CGFloat] = []
            var dashPhase: CGFloat = 0.0
            for item in compiledDashes {
                let v = CGFloat(max(0.0, item.value.staticValue))
                if item.isOffset {
                    dashPhase = v
                } else {
                    dashPattern.append(v)
                }
            }
            self.staticStrokeStyle = StrokeStyle(
                lineWidth: CGFloat(widthVal),
                lineCap: cap,
                lineJoin: join,
                miterLimit: CGFloat(st.miterLimit),
                dash: dashPattern,
                dashPhase: dashPhase
            )
        } else {
            self.staticStrokeStyle = nil
        }
    }

    @inline(__always)
    func resolveColor(at frame: Double, isDarkTheme: Bool) -> Color? {
        if isStaticInvisible { return nil }
        if let light = staticLightColor, let dark = staticDarkColor {
            return isDarkTheme ? dark : light
        }
        let op = min(max(opacity.evaluate(at: frame) / 100.0, 0.0), 1.0)
        guard op > 1e-4 else { return nil }
        return color.evaluate(at: frame, isDarkTheme: isDarkTheme, opacityScale: op)
    }

    @inline(__always)
    func resolveStrokeStyle(at frame: Double) -> StrokeStyle? {
        if let staticStrokeStyle { return staticStrokeStyle }
        let w = max(0.0, width.evaluate(at: frame))
        guard w > 1e-4 else { return nil }
        var dashPattern: [CGFloat] = []
        var dashPhase: CGFloat = 0.0
        if !dashes.isEmpty {
            dashPattern.reserveCapacity(dashes.count)
            for item in dashes {
                let v = CGFloat(max(0.0, item.value.evaluate(at: frame)))
                if item.isOffset {
                    dashPhase = v
                } else {
                    dashPattern.append(v)
                }
            }
        }
        return StrokeStyle(
            lineWidth: CGFloat(w),
            lineCap: lineCap,
            lineJoin: lineJoin,
            miterLimit: miterLimit,
            dash: dashPattern,
            dashPhase: dashPhase
        )
    }
}

indirect enum CompiledDrawCommand {
    case group(CompiledShapeGroup)
    case fill(CompiledFill)
    case stroke(CompiledStroke)
}

struct CompiledShapeGroup {
    let transform: CompiledTransform?
    let needsGroupLayer: Bool
    let staticPaths: [Path]?
    let geometries: [CompiledGeometry]
    let effectiveTrims: [CompiledTrimPath]
    let drawCommands: [CompiledDrawCommand]

    init(items: [LottieShapeItem], inheritedTrims: [CompiledTrimPath]) {
        var foundTransform: CompiledTransform?
        var localTrims: [CompiledTrimPath] = inheritedTrims
        var rawGeometries: [CompiledGeometry] = []

        for item in items {
            switch item {
            case .transform(let tr):
                foundTransform = CompiledTransform(from: tr)
            case .trim(let tm):
                if !tm.hidden {
                    localTrims.append(CompiledTrimPath(from: tm))
                }
            case .rect(let rc):
                guard !rc.hidden else { continue }
                let cPos = CompiledVec2(from: rc.position)
                let cSize = CompiledVec2(from: rc.size)
                let cRad = CompiledScalar(from: rc.cornerRadius)
                if !cPos.isAnimated && !cSize.isAnimated && !cRad.isAnimated {
                    let center = CGPoint(x: CGFloat(cPos.staticX), y: CGFloat(cPos.staticY))
                    let w = CGFloat(max(0.0, cSize.staticX))
                    let h = CGFloat(max(0.0, cSize.staticY))
                    let r = min(CGFloat(max(0.0, cRad.staticValue)), min(w, h) * CGFloat(0.5))
                    let cgRect = CGRect(x: center.x - w * CGFloat(0.5), y: center.y - h * CGFloat(0.5), width: w, height: h)
                    let p = r > CGFloat(0.001)
                        ? Path(roundedRect: cgRect, cornerRadius: r, style: .continuous)
                        : Path(cgRect)
                    rawGeometries.append(.staticPath(p))
                } else {
                    rawGeometries.append(.dynamicRect(position: cPos, size: cSize, cornerRadius: cRad))
                }
            case .ellipse(let el):
                guard !el.hidden else { continue }
                let cPos = CompiledVec2(from: el.position)
                let cSize = CompiledVec2(from: el.size)
                if !cPos.isAnimated && !cSize.isAnimated {
                    let center = CGPoint(x: CGFloat(cPos.staticX), y: CGFloat(cPos.staticY))
                    let p = LottieEvaluator.buildEllipsePathFromValues(
                        center: center,
                        rx: CGFloat(max(0.0, cSize.staticX * 0.5)),
                        ry: CGFloat(max(0.0, cSize.staticY * 0.5)),
                        direction: el.direction
                    )
                    rawGeometries.append(.staticPath(p))
                } else {
                    rawGeometries.append(.dynamicEllipse(position: cPos, size: cSize, direction: el.direction))
                }
            case .path(let sh):
                guard !sh.hidden else { continue }
                if !sh.path.isAnimated || sh.path.keyframes.isEmpty {
                    rawGeometries.append(.staticPath(LottieEvaluator.buildPath(from: sh.path.staticShape)))
                } else {
                    rawGeometries.append(.dynamicBezier(sh.path))
                }
            default:
                break
            }
        }

        self.transform = foundTransform
        if let tr = foundTransform {
            self.needsGroupLayer = !(tr.isIdentityMatrix && tr.isOpacityStatic && tr.staticOpacity >= 0.9999)
        } else {
            self.needsGroupLayer = false
        }

        // Pre-bake final trimmed geometry paths ONCE if all geometry & trims in this group are static!
        let allGeoStatic = rawGeometries.allSatisfy { $0.isStatic }
        let allTrimsStatic = localTrims.allSatisfy { $0.isStatic }
        if allGeoStatic && allTrimsStatic {
            var baked: [Path] = []
            baked.reserveCapacity(rawGeometries.count)
            for geo in rawGeometries {
                var p = geo.evaluatePath(at: 0.0)
                for trim in localTrims {
                    p = trim.apply(to: p, at: 0.0)
                }
                if !p.isEmpty {
                    baked.append(p)
                }
            }
            self.staticPaths = baked
            self.geometries = []
            self.effectiveTrims = []
        } else {
            self.staticPaths = nil
            self.geometries = rawGeometries
            self.effectiveTrims = localTrims
        }

        // Pre-order sub-groups and paints in exact bottom-to-top draw order
        var commands: [CompiledDrawCommand] = []
        commands.reserveCapacity(items.count)
        for item in items.reversed() {
            switch item {
            case .group(let gr):
                guard !gr.hidden else { continue }
                let compiledSub = CompiledShapeGroup(items: gr.items, inheritedTrims: localTrims)
                if !compiledSub.drawCommands.isEmpty {
                    commands.append(.group(compiledSub))
                }
            case .fill(let fl):
                guard !fl.hidden else { continue }
                let compiledFill = CompiledFill(from: fl)
                if !compiledFill.isStaticInvisible {
                    commands.append(.fill(compiledFill))
                }
            case .stroke(let st):
                guard !st.hidden else { continue }
                let compiledStroke = CompiledStroke(from: st)
                if !compiledStroke.isStaticInvisible {
                    commands.append(.stroke(compiledStroke))
                }
            default:
                break
            }
        }
        self.drawCommands = commands
    }
}

struct CompiledLayer {
    let inPoint: Double
    let outPoint: Double
    let transformIndex: Int
    let parentChain: [Int] // Pre-resolved ancestor indices in flat `allTransforms` (bottom-up: immediate parent first)
    let hasAnimatedWorldTransform: Bool
    let staticWorldTransform: CGAffineTransform
    let isIdentityWorldTransform: Bool
    let rootGroup: CompiledShapeGroup
}

/// Pre-compiled, immutable, thread-safe Lottie animation ready for 60/120fps Canvas rendering.
public final class CompiledLottieAnimation: @unchecked Sendable {
    public let width: CGFloat
    public let height: CGFloat
    public let inPoint: Double
    public let outPoint: Double
    public let totalFrames: Double
    public let frameRate: Double
    public let duration: Double
    public let name: String?

    let allTransforms: [CompiledTransform]
    let drawableLayers: [CompiledLayer]

    public init(from data: LottieAnimationData) {
        self.width = CGFloat(data.width)
        self.height = CGFloat(data.height)
        self.inPoint = data.inPoint
        self.outPoint = data.outPoint
        self.totalFrames = data.totalFrames
        self.frameRate = data.frameRate
        self.duration = data.duration
        self.name = data.name

        // 1. Build flat transform table & one-time `ind -> arrayIndex` map (ZERO runtime dictionaries!)
        var transforms: [CompiledTransform] = []
        transforms.reserveCapacity(data.layers.count)
        var indToArrayIndex: [Int: Int] = [:]
        indToArrayIndex.reserveCapacity(data.layers.count)

        for (arrayIdx, layer) in data.layers.enumerated() {
            transforms.append(CompiledTransform(from: layer.transform))
            if let ind = layer.index {
                indToArrayIndex[ind] = arrayIdx
            }
        }

        // 2. Pre-resolve acyclic parent chains in flat array index space
        var parentIndices: [Int?] = Array(repeating: nil, count: data.layers.count)
        for (arrayIdx, layer) in data.layers.enumerated() {
            if let pInd = layer.parentIndex, let pIdx = indToArrayIndex[pInd], pIdx != arrayIdx {
                parentIndices[arrayIdx] = pIdx
            }
        }

        // 3. Compile visible shape layers in bottom-to-top draw order (reversed from Bodymovin front-to-back)
        var drawables: [CompiledLayer] = []
        drawables.reserveCapacity(data.layers.count)

        for arrayIdx in stride(from: data.layers.count - 1, through: 0, by: -1) {
            let layer = data.layers[arrayIdx]
            guard !layer.hidden, layer.type == 4 else { continue }

            let rootGroup = CompiledShapeGroup(items: layer.shapes, inheritedTrims: [])
            guard !rootGroup.drawCommands.isEmpty else { continue }

            // Collect acyclic parent chain (immediate parent -> root ancestor)
            var chain: [Int] = []
            var visited = Set<Int>([arrayIdx])
            var cursor = parentIndices[arrayIdx]
            while let pIdx = cursor, !visited.contains(pIdx) {
                visited.insert(pIdx)
                chain.append(pIdx)
                cursor = parentIndices[pIdx]
            }

            let ownTransform = transforms[arrayIdx]
            let animatedWorld = !ownTransform.isStaticMatrix || chain.contains { !transforms[$0].isStaticMatrix }

            let staticWorld: CGAffineTransform
            if !animatedWorld {
                var matrix = ownTransform.staticMatrix
                for pIdx in chain {
                    let pm = transforms[pIdx].staticMatrix
                    if !pm.isIdentity {
                        matrix = matrix.concatenating(pm)
                    }
                }
                staticWorld = matrix
            } else {
                staticWorld = .identity
            }

            drawables.append(CompiledLayer(
                inPoint: layer.inPoint,
                outPoint: layer.outPoint,
                transformIndex: arrayIdx,
                parentChain: chain,
                hasAnimatedWorldTransform: animatedWorld,
                staticWorldTransform: staticWorld,
                isIdentityWorldTransform: !animatedWorld && staticWorld.isIdentity,
                rootGroup: rootGroup
            ))
        }

        self.allTransforms = transforms
        self.drawableLayers = drawables
    }
}

// MARK: - Core Evaluator & SwiftUI Canvas Renderer

public enum LottieEvaluator {

    // MARK: Cubic-Bezier Easing Solver (Public API Preserved)

    public static func solveCubicBezier(
        x: Double,
        x1: Double,
        y1: Double,
        x2: Double,
        y2: Double
    ) -> Double {
        CompiledCubicBezier(x1: x1, y1: y1, x2: x2, y2: y2).solve(x)
    }

    // MARK: Bezier Path Helpers

    public static func evaluateBezierShape(_ property: LottieAnimatedPath, at frame: Double) -> LottieBezierShape {
        guard property.isAnimated, !property.keyframes.isEmpty else {
            return property.staticShape
        }

        let kfs = property.keyframes
        if frame <= kfs[0].time {
            return kfs[0].startShape ?? property.staticShape
        }
        if let last = kfs.last, frame >= last.time {
            return last.startShape ?? last.endShape ?? property.staticShape
        }

        for idx in 0..<(kfs.count - 1) {
            let k0 = kfs[idx]
            let k1 = kfs[idx + 1]
            if frame >= k0.time && frame <= k1.time {
                guard let s0 = k0.startShape else { return property.staticShape }
                if k0.hold || k1.time <= k0.time { return s0 }
                guard let s1 = k0.endShape ?? k1.startShape,
                      s0.vertices.count == s1.vertices.count
                else {
                    return s0
                }
                let linear = min(max((frame - k0.time) / (k1.time - k0.time), 0.0), 1.0)
                let t: Double
                if let o = k0.outTangent, let i = k0.inTangent {
                    t = solveCubicBezier(x: linear, x1: o.x, y1: o.y, x2: i.x, y2: i.y)
                } else {
                    t = linear
                }
                return interpolateBezier(s0, s1, t: t)
            }
        }
        return property.staticShape
    }

    private static func interpolateBezier(_ a: LottieBezierShape, _ b: LottieBezierShape, t: Double) -> LottieBezierShape {
        func lerpPairs(_ lhs: [[Double]], _ rhs: [[Double]]) -> [[Double]] {
            let count = min(lhs.count, rhs.count)
            var result: [[Double]] = []
            result.reserveCapacity(count)
            for idx in 0..<count {
                let p0 = lhs[idx]
                let p1 = rhs[idx]
                let x0 = p0.count > 0 ? p0[0] : 0.0
                let y0 = p0.count > 1 ? p0[1] : 0.0
                let x1 = p1.count > 0 ? p1[0] : x0
                let y1 = p1.count > 1 ? p1[1] : y0
                result.append([x0 + (x1 - x0) * t, y0 + (y1 - y0) * t])
            }
            return result
        }
        return LottieBezierShape(
            closed: a.closed || b.closed,
            vertices: lerpPairs(a.vertices, b.vertices),
            inTangents: lerpPairs(a.inTangents, b.inTangents),
            outTangents: lerpPairs(a.outTangents, b.outTangents)
        )
    }

    public static func buildPath(from shape: LottieBezierShape) -> Path {
        var path = Path()
        let count = shape.vertices.count
        guard count > 0 else { return path }

        @inline(__always)
        func point(_ arr: [[Double]], _ idx: Int) -> CGPoint {
            guard idx < arr.count else { return .zero }
            let pair = arr[idx]
            let x = pair.count > 0 ? pair[0] : 0.0
            let y = pair.count > 1 ? pair[1] : 0.0
            return CGPoint(x: CGFloat(x), y: CGFloat(y))
        }

        path.move(to: point(shape.vertices, 0))

        let segmentCount = shape.closed ? count : (count - 1)
        for idx in 0..<segmentCount {
            let nextIdx = (idx + 1) % count
            let v0 = point(shape.vertices, idx)
            let v1 = point(shape.vertices, nextIdx)
            let outT = point(shape.outTangents, idx)
            let inT = point(shape.inTangents, nextIdx)

            let eps = CGFloat(1e-5)
            let isLinear = abs(outT.x) < eps && abs(outT.y) < eps && abs(inT.x) < eps && abs(inT.y) < eps
            if isLinear {
                path.addLine(to: v1)
            } else {
                let cp1 = CGPoint(x: v0.x + outT.x, y: v0.y + outT.y)
                let cp2 = CGPoint(x: v1.x + inT.x, y: v1.y + inT.y)
                path.addCurve(to: v1, control1: cp1, control2: cp2)
            }
        }

        if shape.closed {
            path.closeSubpath()
        }
        return path
    }

    /// Builds an ellipse starting at 12-o'clock clockwise via 4 cubic Beziers,
    /// matching Bodymovin's exact parameterization for predictable `tm` trim paths.
    static func buildEllipsePathFromValues(
        center: CGPoint,
        rx: CGFloat,
        ry: CGFloat,
        direction: Int
    ) -> Path {
        let kappa: CGFloat = 0.5522847498307936
        let ox = rx * kappa
        let oy = ry * kappa

        let top = CGPoint(x: center.x, y: center.y - ry)
        let right = CGPoint(x: center.x + rx, y: center.y)
        let bottom = CGPoint(x: center.x, y: center.y + ry)
        let left = CGPoint(x: center.x - rx, y: center.y)

        var path = Path()
        path.move(to: top)
        if direction == 3 {
            path.addCurve(to: left, control1: CGPoint(x: center.x - ox, y: top.y), control2: CGPoint(x: left.x, y: center.y - oy))
            path.addCurve(to: bottom, control1: CGPoint(x: left.x, y: center.y + oy), control2: CGPoint(x: center.x - ox, y: bottom.y))
            path.addCurve(to: right, control1: CGPoint(x: center.x + ox, y: bottom.y), control2: CGPoint(x: right.x, y: center.y + oy))
            path.addCurve(to: top, control1: CGPoint(x: right.x, y: center.y - oy), control2: CGPoint(x: center.x + ox, y: top.y))
        } else {
            path.addCurve(to: right, control1: CGPoint(x: center.x + ox, y: top.y), control2: CGPoint(x: right.x, y: center.y - oy))
            path.addCurve(to: bottom, control1: CGPoint(x: right.x, y: center.y + oy), control2: CGPoint(x: center.x + ox, y: bottom.y))
            path.addCurve(to: left, control1: CGPoint(x: center.x - ox, y: bottom.y), control2: CGPoint(x: left.x, y: center.y + oy))
            path.addCurve(to: top, control1: CGPoint(x: left.x, y: center.y - oy), control2: CGPoint(x: center.x - ox, y: top.y))
        }
        path.closeSubpath()
        return path
    }

    // MARK: Ultra-Fast Pre-Compiled Canvas Rendering

    /// Primary zero-allocation 60/120fps render path operating on `CompiledLottieAnimation`.
    public static func render(
        compiled: CompiledLottieAnimation,
        at frame: Double,
        in context: inout GraphicsContext,
        size: CGSize,
        isDarkTheme: Bool
    ) {
        guard compiled.width > CGFloat(0.0),
              compiled.height > CGFloat(0.0),
              size.width > CGFloat(0.0),
              size.height > CGFloat(0.0)
        else {
            return
        }

        let scaleX = size.width / compiled.width
        let scaleY = size.height / compiled.height
        let fitScale = min(scaleX, scaleY)
        let offsetX = (size.width - compiled.width * fitScale) * CGFloat(0.5)
        let offsetY = (size.height - compiled.height * fitScale) * CGFloat(0.5)

        let transforms = compiled.allTransforms

        context.drawLayer { rootCtx in
            rootCtx.translateBy(x: offsetX, y: offsetY)
            rootCtx.scaleBy(x: fitScale, y: fitScale)

            for layer in compiled.drawableLayers {
                let isAtFinalFrame = abs(frame - compiled.outPoint) < 1e-4 && layer.outPoint >= compiled.outPoint
                guard frame >= layer.inPoint && (frame < layer.outPoint || isAtFinalFrame) else { continue }

                let ownTransform = transforms[layer.transformIndex]
                let localOpacity = ownTransform.evaluateOpacity(at: frame)
                guard localOpacity > 1e-4 else { continue }

                let matrix: CGAffineTransform
                if !layer.hasAnimatedWorldTransform {
                    matrix = layer.staticWorldTransform
                } else {
                    var m = ownTransform.evaluateMatrix(at: frame)
                    for pIdx in layer.parentChain {
                        let pm = transforms[pIdx].evaluateMatrix(at: frame)
                        if !pm.isIdentity {
                            m = m.concatenating(pm)
                        }
                    }
                    matrix = m
                }

                if matrix.isIdentity && localOpacity >= 0.9999 {
                    renderCompiledGroup(
                        layer.rootGroup,
                        at: frame,
                        in: &rootCtx,
                        isDarkTheme: isDarkTheme
                    )
                } else {
                    rootCtx.drawLayer { layerCtx in
                        if localOpacity < 0.9999 {
                            layerCtx.opacity *= localOpacity
                        }
                        if !matrix.isIdentity {
                            layerCtx.concatenate(matrix)
                        }
                        renderCompiledGroup(
                            layer.rootGroup,
                            at: frame,
                            in: &layerCtx,
                            isDarkTheme: isDarkTheme
                        )
                    }
                }
            }
        }
    }

    /// Backwards-compatible convenience wrapper that compiles on demand.
    public static func render(
        animation: LottieAnimationData,
        at frame: Double,
        in context: inout GraphicsContext,
        size: CGSize,
        isDarkTheme: Bool
    ) {
        let compiled = CompiledLottieAnimation(from: animation)
        render(compiled: compiled, at: frame, in: &context, size: size, isDarkTheme: isDarkTheme)
    }

    private static func renderCompiledGroup(
        _ group: CompiledShapeGroup,
        at frame: Double,
        in context: inout GraphicsContext,
        isDarkTheme: Bool
    ) {
        if group.needsGroupLayer, let tr = group.transform {
            let groupOpacity = tr.evaluateOpacity(at: frame)
            guard groupOpacity > 1e-4 else { return }
            let matrix = tr.evaluateMatrix(at: frame)
            if matrix.isIdentity && groupOpacity >= 0.9999 {
                drawGroupContents(group, at: frame, in: &context, isDarkTheme: isDarkTheme)
            } else {
                context.drawLayer { groupCtx in
                    if groupOpacity < 0.9999 {
                        groupCtx.opacity *= groupOpacity
                    }
                    if !matrix.isIdentity {
                        groupCtx.concatenate(matrix)
                    }
                    drawGroupContents(group, at: frame, in: &groupCtx, isDarkTheme: isDarkTheme)
                }
            }
        } else {
            drawGroupContents(group, at: frame, in: &context, isDarkTheme: isDarkTheme)
        }
    }

    private static func drawGroupContents(
        _ group: CompiledShapeGroup,
        at frame: Double,
        in context: inout GraphicsContext,
        isDarkTheme: Bool
    ) {
        // Resolve geometry paths only once for this group (zero allocation when pre-baked static!)
        let paths: [Path]
        if let baked = group.staticPaths {
            paths = baked
        } else if group.geometries.isEmpty {
            paths = []
        } else {
            var dynamicPaths: [Path] = []
            dynamicPaths.reserveCapacity(group.geometries.count)
            for geo in group.geometries {
                var p = geo.evaluatePath(at: frame)
                if !group.effectiveTrims.isEmpty {
                    for trim in group.effectiveTrims {
                        p = trim.apply(to: p, at: frame)
                    }
                }
                if !p.isEmpty {
                    dynamicPaths.append(p)
                }
            }
            paths = dynamicPaths
        }

        for command in group.drawCommands {
            switch command {
            case .group(let subGroup):
                renderCompiledGroup(subGroup, at: frame, in: &context, isDarkTheme: isDarkTheme)

            case .fill(let fill):
                guard !paths.isEmpty,
                      let color = fill.resolveColor(at: frame, isDarkTheme: isDarkTheme)
                else { continue }
                let shading = GraphicsContext.Shading.color(color)
                for path in paths {
                    context.fill(path, with: shading, style: fill.fillStyle)
                }

            case .stroke(let stroke):
                guard !paths.isEmpty,
                      let color = stroke.resolveColor(at: frame, isDarkTheme: isDarkTheme),
                      let strokeStyle = stroke.resolveStrokeStyle(at: frame)
                else { continue }
                let shading = GraphicsContext.Shading.color(color)
                for path in paths {
                    context.stroke(path, with: shading, style: strokeStyle)
                }
            }
        }
    }
}
