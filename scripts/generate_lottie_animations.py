#!/usr/bin/env python3
"""
Generate 8 custom Bodymovin v5.7.4 Lottie JSON animations for the
Haskell Learning iPadOS app (Editorial Monograph Warm Paper / Deep Ink).

Every generated JSON strictly follows the Bodymovin v5.7.4 specification
using standard shape layers (ty: 4), cubic-bezier easing keyframes (o/i),
groups (gr), rectangles (rc), ellipses (el), bezier paths (sh), fills (fl),
strokes (st, including dashes), and trim paths (tm).
"""

import json
import math
import os
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parent
OUTPUT_DIR = REPO_ROOT / "HaskellLearning" / "Resources" / "Lottie"

# ============================================================================
# Editorial Monograph — Warm Paper Palette (remapped to Deep Ink at runtime)
# ============================================================================
PINE = [0.118, 0.353, 0.314, 1.0]            # #1E5A50 Botanical Pine Primary
CHARCOAL = [0.102, 0.106, 0.118, 1.0]        # #1A1B1E Charcoal Ink
GRAPHITE = [0.306, 0.325, 0.369, 1.0]        # #4E535E Graphite Secondary
TERRACOTTA = [0.659, 0.325, 0.157, 1.0]      # #A85328 Terracotta Pitfall/Redex
SAGE = [0.149, 0.416, 0.290, 1.0]            # #266A4A Sage Verified Accent
LINEN = [0.929, 0.910, 0.867, 1.0]           # #EDE8DD Pressed Linen Surface
FOLIO = [0.988, 0.984, 0.973, 1.0]           # #FCFBF8 Cotton Folio Surface

# Subtle Editorial Tints & Hairlines (registered in LottieThemeAdapter)
PINE_TINT = [0.894, 0.937, 0.918, 1.0]       # #E4EFEA Soft Pine Wash
TERRACOTTA_TINT = [0.969, 0.918, 0.890, 1.0] # #F7EAE3 Soft Terracotta Wash
SAGE_TINT = [0.894, 0.945, 0.918, 1.0]       # #E4F1EA Soft Sage Wash
HAIRLINE = [0.847, 0.827, 0.784, 1.0]        # #D8D3C8 Editorial Hairline

# Standard Cubic-Bezier Easing Presets (ox, oy, ix, iy)
EASE_SMOOTH = (0.42, 0.0, 0.20, 1.0)
EASE_OUT = (0.16, 0.0, 0.22, 1.0)
EASE_IN_OUT = (0.45, 0.0, 0.55, 1.0)
EASE_SNAPPY = (0.25, 0.0, 0.15, 1.0)
EASE_OVERSHOOT = (0.22, 0.0, 0.18, 1.22)
EASE_LINEAR = (0.33, 0.33, 0.67, 0.67)


def _r(val: float) -> float:
    return round(float(val), 4)


# ============================================================================
# Bodymovin v5.7.4 Builders
# ============================================================================
def static_scalar(v: float) -> Dict[str, Any]:
    return {"a": 0, "k": _r(v)}


def static_vec(x: float, y: float, z: Optional[float] = None) -> Dict[str, Any]:
    if z is None:
        return {"a": 0, "k": [_r(x), _r(y)]}
    return {"a": 0, "k": [_r(x), _r(y), _r(z)]}


def static_color(rgba: List[float]) -> Dict[str, Any]:
    return {"a": 0, "k": [_r(c) for c in rgba]}


def anim_scalar(keyframes: List[Tuple[float, float, Optional[Tuple[float, float, float, float]]]]) -> Dict[str, Any]:
    """keyframes: list of (frame, value, ease_tuple_or_None). Last keyframe ignores ease."""
    ks = []
    for idx, item in enumerate(keyframes):
        t, v = item[0], item[1]
        ease = item[2] if len(item) > 2 else EASE_IN_OUT
        kf: Dict[str, Any] = {"t": _r(t), "s": [_r(v)]}
        if idx < len(keyframes) - 1:
            if ease == "hold":
                kf["h"] = 1
            else:
                ox, oy, ix, iy = ease if ease else EASE_IN_OUT
                kf["o"] = {"x": [_r(ox)], "y": [_r(oy)]}
                kf["i"] = {"x": [_r(ix)], "y": [_r(iy)]}
        ks.append(kf)
    return {"a": 1, "k": ks}


def anim_vec2(keyframes: List[Tuple[float, Tuple[float, float], Optional[Any]]]) -> Dict[str, Any]:
    ks = []
    for idx, item in enumerate(keyframes):
        t, (x, y) = item[0], item[1]
        ease = item[2] if len(item) > 2 else EASE_IN_OUT
        kf: Dict[str, Any] = {"t": _r(t), "s": [_r(x), _r(y), 0]}
        if idx < len(keyframes) - 1:
            if ease == "hold":
                kf["h"] = 1
            else:
                ox, oy, ix, iy = ease if ease else EASE_IN_OUT
                kf["o"] = {"x": [_r(ox)], "y": [_r(oy)]}
                kf["i"] = {"x": [_r(ix)], "y": [_r(iy)]}
        ks.append(kf)
    return {"a": 1, "k": ks}


def anim_color(keyframes: List[Tuple[float, List[float], Optional[Any]]]) -> Dict[str, Any]:
    ks = []
    for idx, item in enumerate(keyframes):
        t, rgba = item[0], item[1]
        ease = item[2] if len(item) > 2 else EASE_IN_OUT
        kf: Dict[str, Any] = {"t": _r(t), "s": [_r(c) for c in rgba]}
        if idx < len(keyframes) - 1:
            if ease == "hold":
                kf["h"] = 1
            else:
                ox, oy, ix, iy = ease if ease else EASE_IN_OUT
                kf["o"] = {"x": [_r(ox)], "y": [_r(oy)]}
                kf["i"] = {"x": [_r(ix)], "y": [_r(iy)]}
        ks.append(kf)
    return {"a": 1, "k": ks}


def bezier_shape(
    vertices: List[Tuple[float, float]],
    in_tangents: Optional[List[Tuple[float, float]]] = None,
    out_tangents: Optional[List[Tuple[float, float]]] = None,
    closed: bool = False,
) -> Dict[str, Any]:
    n = len(vertices)
    ins = in_tangents if in_tangents is not None else [(0.0, 0.0)] * n
    outs = out_tangents if out_tangents is not None else [(0.0, 0.0)] * n
    return {
        "c": closed,
        "v": [[_r(x), _r(y)] for x, y in vertices],
        "i": [[_r(x), _r(y)] for x, y in ins],
        "o": [[_r(x), _r(y)] for x, y in outs],
    }


def shape_path(
    name: str,
    vertices: List[Tuple[float, float]],
    in_tangents: Optional[List[Tuple[float, float]]] = None,
    out_tangents: Optional[List[Tuple[float, float]]] = None,
    closed: bool = False,
) -> Dict[str, Any]:
    return {
        "ty": "sh",
        "d": 1,
        "nm": name,
        "ks": {"a": 0, "k": bezier_shape(vertices, in_tangents, out_tangents, closed)},
    }


def shape_rect(
    name: str,
    w: float,
    h: float,
    r: float = 0.0,
    cx: float = 0.0,
    cy: float = 0.0,
) -> Dict[str, Any]:
    return {
        "ty": "rc",
        "d": 1,
        "nm": name,
        "p": static_vec(cx, cy),
        "s": static_vec(w, h),
        "r": static_scalar(r),
    }


def shape_ellipse(
    name: str,
    w: float,
    h: Optional[float] = None,
    cx: float = 0.0,
    cy: float = 0.0,
) -> Dict[str, Any]:
    return {
        "ty": "el",
        "d": 1,
        "nm": name,
        "p": static_vec(cx, cy),
        "s": static_vec(w, w if h is None else h),
    }


def shape_fill(
    color: Any,
    opacity: Any = 100.0,
    name: str = "Fill",
) -> Dict[str, Any]:
    c_prop = color if isinstance(color, dict) else static_color(color)
    o_prop = opacity if isinstance(opacity, dict) else static_scalar(opacity)
    return {
        "ty": "fl",
        "nm": name,
        "c": c_prop,
        "o": o_prop,
        "r": 1,
    }


def shape_stroke(
    color: Any,
    width: Any = 2.5,
    opacity: Any = 100.0,
    lc: int = 2,
    lj: int = 2,
    dashes: Optional[Tuple[float, float]] = None,
    dash_offset: Optional[Any] = None,
    name: str = "Stroke",
) -> Dict[str, Any]:
    c_prop = color if isinstance(color, dict) else static_color(color)
    w_prop = width if isinstance(width, dict) else static_scalar(width)
    o_prop = opacity if isinstance(opacity, dict) else static_scalar(opacity)
    st: Dict[str, Any] = {
        "ty": "st",
        "nm": name,
        "c": c_prop,
        "o": o_prop,
        "w": w_prop,
        "lc": lc,
        "lj": lj,
        "ml": 4,
    }
    if dashes is not None:
        dash_len, gap_len = dashes
        d_arr = [
            {"n": "d", "nm": "dash", "v": static_scalar(dash_len)},
            {"n": "g", "nm": "gap", "v": static_scalar(gap_len)},
        ]
        if dash_offset is not None:
            off_prop = dash_offset if isinstance(dash_offset, dict) else static_scalar(dash_offset)
            d_arr.append({"n": "o", "nm": "offset", "v": off_prop})
        st["d"] = d_arr
    return st


def shape_trim(
    start: Any = 0.0,
    end: Any = 100.0,
    offset: Any = 0.0,
    name: str = "Trim Paths",
) -> Dict[str, Any]:
    return {
        "ty": "tm",
        "nm": name,
        "s": start if isinstance(start, dict) else static_scalar(start),
        "e": end if isinstance(end, dict) else static_scalar(end),
        "o": offset if isinstance(offset, dict) else static_scalar(offset),
        "m": 1,
    }


def shape_transform(
    p: Any = (0.0, 0.0),
    a: Any = (0.0, 0.0),
    s: Any = (100.0, 100.0),
    r: Any = 0.0,
    o: Any = 100.0,
) -> Dict[str, Any]:
    return {
        "ty": "tr",
        "nm": "Transform",
        "p": p if isinstance(p, dict) else static_vec(p[0], p[1]),
        "a": a if isinstance(a, dict) else static_vec(a[0], a[1]),
        "s": s if isinstance(s, dict) else static_vec(s[0], s[1]),
        "r": r if isinstance(r, dict) else static_scalar(r),
        "o": o if isinstance(o, dict) else static_scalar(o),
    }


def shape_group(
    name: str,
    items: List[Dict[str, Any]],
    tr: Optional[Dict[str, Any]] = None,
) -> Dict[str, Any]:
    """Note: in Bodymovin, earlier items draw ON TOP of later items, so put strokes before fills."""
    full_items = list(items) + [tr if tr is not None else shape_transform()]
    return {
        "ty": "gr",
        "nm": name,
        "it": full_items,
    }


def make_transform(
    p: Any = (0.0, 0.0),
    a: Any = (0.0, 0.0),
    s: Any = (100.0, 100.0),
    r: Any = 0.0,
    o: Any = 100.0,
) -> Dict[str, Any]:
    return {
        "o": o if isinstance(o, dict) else static_scalar(o),
        "r": r if isinstance(r, dict) else static_scalar(r),
        "p": p if isinstance(p, dict) else static_vec(p[0], p[1], 0),
        "a": a if isinstance(a, dict) else static_vec(a[0], a[1], 0),
        "s": s if isinstance(s, dict) else static_vec(s[0], s[1], 100),
    }


def make_shape_layer(
    ind: int,
    name: str,
    op: int,
    shapes: List[Dict[str, Any]],
    ks: Optional[Dict[str, Any]] = None,
    ip: int = 0,
    parent: Optional[int] = None,
) -> Dict[str, Any]:
    layer: Dict[str, Any] = {
        "ddd": 0,
        "ind": ind,
        "ty": 4,
        "nm": name,
        "sr": 1,
        "ks": ks if ks is not None else make_transform(),
        "ao": 0,
        "shapes": shapes,
        "ip": ip,
        "op": op,
        "st": 0,
        "bm": 0,
    }
    if parent is not None:
        layer["parent"] = parent
    return layer


def make_animation(name: str, w: int, h: int, op: int, layers: List[Dict[str, Any]], fr: int = 60) -> Dict[str, Any]:
    """Layers should be passed front-to-back (index 0 = topmost), matching Bodymovin spec."""
    return {
        "v": "5.7.4",
        "fr": fr,
        "ip": 0,
        "op": op,
        "w": w,
        "h": h,
        "nm": name,
        "ddd": 0,
        "assets": [],
        "layers": layers,
    }


def make_circle_arc_bezier(cx: float, cy: float, r: float, start_deg: float, end_deg: float, segments: int = 4) -> Tuple[List[Tuple[float, float]], List[Tuple[float, float]], List[Tuple[float, float]]]:
    """Approximate a circular arc with cubic Beziers for clean trim-path control."""
    verts = []
    ins = []
    outs = []
    total_rad = math.radians(end_deg - start_deg)
    step = total_rad / segments
    k = (4.0 / 3.0) * math.tan(step / 4.0)

    for i in range(segments + 1):
        ang = math.radians(start_deg) + i * step
        vx = cx + r * math.cos(ang)
        vy = cy + r * math.sin(ang)
        tx = -r * math.sin(ang) * k
        ty = r * math.cos(ang) * k
        verts.append((vx, vy))
        ins.append((0.0, 0.0) if i == 0 else (-tx, -ty))
        outs.append((0.0, 0.0) if i == segments else (tx, ty))
    return verts, ins, outs


def make_smooth_arch(x1: float, y1: float, x2: float, y2: float, arch_height: float) -> Tuple[List[Tuple[float, float]], List[Tuple[float, float]], List[Tuple[float, float]]]:
    """Cubic bezier arch between (x1,y1) and (x2,y2) peaking at arch_height above min(y1,y2)."""
    dx = x2 - x1
    verts = [(x1, y1), (x2, y2)]
    outs = [(dx * 0.12, -arch_height), (0.0, 0.0)]
    ins = [(0.0, 0.0), (-dx * 0.12, -arch_height)]
    return verts, ins, outs


def make_arrow_head_path(tip_x: float, tip_y: float, angle_deg: float, size: float = 8.0) -> Dict[str, Any]:
    rad = math.radians(angle_deg)
    spread = math.radians(28)
    p1 = (tip_x - size * math.cos(rad - spread), tip_y - size * math.sin(rad - spread))
    p2 = (tip_x, tip_y)
    p3 = (tip_x - size * math.cos(rad + spread), tip_y - size * math.sin(rad + spread))
    return shape_path("ArrowHead", [p1, p2, p3], closed=False)


# ============================================================================
# 1. fold_reduction_flow.json (640x360, 240 frames / 4s loop)
# ============================================================================
def build_fold_reduction_flow() -> Dict[str, Any]:
    op = 240
    layers: List[Dict[str, Any]] = []
    ind = 1

    xs = [110.0, 215.0, 320.0, 425.0]
    z_x = 535.0
    top_y = 112.0
    bot_y = 258.0

    # --- TOP TRACK (foldr): Right-associated nested Terracotta arches ---
    # Arches appear sequentially right-to-left: (425->535), (320->535), (215->535), (110->535)
    arch_specs = [
        (425.0, z_x, 30.0, 16, 48),
        (320.0, z_x, 52.0, 48, 84),
        (215.0, z_x, 72.0, 84, 120),
        (110.0, z_x, 90.0, 120, 158),
    ]
    for i, (x1, x2, h, t_start, t_end) in enumerate(arch_specs):
        v, ins, outs = make_smooth_arch(x1, top_y - 20, x2, top_y - 20, h)
        trim_e = anim_scalar([
            (0, 0, "hold"),
            (t_start, 0, EASE_SMOOTH),
            (t_end, 100, EASE_IN_OUT),
            (205, 100, EASE_SMOOTH),
            (232, 0, None),
        ])
        layers.append(make_shape_layer(
            ind=ind, name=f"Foldr Thunk Arch {i+1}", op=op,
            shapes=[
                shape_group(f"Arch{i+1}", [
                    shape_path(f"ArchPath{i+1}", v, ins, outs, closed=False),
                    shape_trim(start=0, end=trim_e),
                    shape_stroke(TERRACOTTA, 2.4, opacity=88 - i * 8, lc=2),
                ]),
            ],
        ))
        ind += 1

    # Deferred thunk warning badge pulsing at top right (foldr stack depth)
    stack_dot_scale = anim_vec2([
        (0, (70, 70), "hold"),
        (120, (70, 70), EASE_OVERSHOOT),
        (158, (118, 118), EASE_SMOOTH),
        (205, (100, 100), EASE_SMOOTH),
        (232, (70, 70), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Foldr Thunk Stack Indicator", op=op,
        ks=make_transform(p=(z_x, top_y), s=stack_dot_scale),
        shapes=[
            shape_group("FoldrCoreDot", [
                shape_ellipse("Core", 10),
                shape_fill(TERRACOTTA),
            ]),
            shape_group("FoldrBase", [
                shape_rect("BasePill", 64, 38, r=19),
                shape_stroke(TERRACOTTA, 2.5, dashes=(5, 4)),
                shape_fill(TERRACOTTA_TINT),
            ]),
        ],
    ))
    ind += 1

    # Top track 4 data nodes
    for i, nx in enumerate(xs):
        layers.append(make_shape_layer(
            ind=ind, name=f"Foldr Node {i+1}", op=op,
            ks=make_transform(p=(nx, top_y)),
            shapes=[
                shape_group(f"TopNodeDot{i+1}", [
                    shape_ellipse("Dot", 8),
                    shape_fill(GRAPHITE),
                ]),
                shape_group(f"TopNode{i+1}", [
                    shape_rect("Card", 44, 38, r=10),
                    shape_stroke(CHARCOAL, 2.0),
                    shape_fill(FOLIO),
                ]),
            ],
        ))
        ind += 1

    # --- BOTTOM TRACK (foldl'): Strict sliding accumulator -> Sage result pill ---
    # Celebratory Sage Halo at result pill (x = z_x, bot_y)
    halo_scale = anim_vec2([
        (0, (75, 75), "hold"),
        (155, (75, 75), EASE_OUT),
        (195, (132, 132), EASE_SMOOTH),
        (240, (132, 132), None),
    ])
    halo_op = anim_scalar([
        (0, 0, "hold"),
        (155, 0, "hold"),
        (158, 72, EASE_OUT),
        (200, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Foldl Verified Halo", op=op,
        ks=make_transform(p=(z_x, bot_y), s=halo_scale, o=halo_op),
        shapes=[
            shape_group("Halo", [
                shape_rect("HaloRect", 74, 46, r=23),
                shape_stroke(SAGE, 2.5),
            ]),
        ],
    ))
    ind += 1

    # Sage Verified Result Pill (morphs in when accumulator arrives at frame 155)
    res_op = anim_scalar([
        (0, 0, "hold"),
        (150, 0, EASE_SMOOTH),
        (165, 100, EASE_IN_OUT),
        (218, 100, EASE_SMOOTH),
        (235, 0, None),
    ])
    res_check_trim = anim_scalar([
        (0, 0, "hold"),
        (162, 0, EASE_OUT),
        (184, 100, EASE_IN_OUT),
        (218, 100, EASE_SMOOTH),
        (235, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Foldl Sage Result Pill", op=op,
        ks=make_transform(p=(z_x, bot_y), o=res_op),
        shapes=[
            shape_group("ResultCheck", [
                shape_path("Check", [(-10, 1), (-3, 8), (11, -7)], closed=False),
                shape_trim(start=0, end=res_check_trim),
                shape_stroke(SAGE, 3.2, lc=2, lj=2),
            ]),
            shape_group("ResultPill", [
                shape_rect("Pill", 72, 42, r=21),
                shape_stroke(SAGE, 2.8),
                shape_fill(SAGE_TINT),
            ]),
        ],
    ))
    ind += 1

    # Sliding strict Botanical Pine accumulator capsule
    acc_pos = anim_vec2([
        (0, (xs[0], bot_y), EASE_SMOOTH),
        (24, (xs[0], bot_y), EASE_SNAPPY),
        (52, (xs[1], bot_y), EASE_SMOOTH),
        (64, (xs[1], bot_y), EASE_SNAPPY),
        (92, (xs[2], bot_y), EASE_SMOOTH),
        (104, (xs[2], bot_y), EASE_SNAPPY),
        (132, (xs[3], bot_y), EASE_SMOOTH),
        (140, (xs[3], bot_y), EASE_SNAPPY),
        (160, (z_x, bot_y), EASE_SMOOTH),
        (220, (z_x, bot_y), EASE_SMOOTH),
        (240, (xs[0], bot_y), None),
    ])
    acc_op = anim_scalar([
        (0, 100, "hold"),
        (152, 100, EASE_SMOOTH),
        (164, 0, "hold"),
        (226, 0, EASE_SMOOTH),
        (238, 100, None),
    ])
    acc_scale = anim_vec2([
        (0, (100, 100), EASE_SMOOTH),
        (52, (108, 104), EASE_SMOOTH),
        (92, (112, 106), EASE_SMOOTH),
        (132, (116, 108), EASE_SMOOTH),
        (160, (100, 100), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Foldl Strict Accumulator", op=op,
        ks=make_transform(p=acc_pos, s=acc_scale, o=acc_op),
        shapes=[
            shape_group("AccCore", [
                shape_ellipse("CoreDot", 12),
                shape_fill(FOLIO),
            ]),
            shape_group("AccCapsule", [
                shape_rect("Capsule", 58, 42, r=21),
                shape_stroke(PINE, 2.5),
                shape_fill(PINE),
            ]),
        ],
    ))
    ind += 1

    # Bottom track trim-path strict arrows between nodes
    arrow_stops = [
        (xs[0] + 24, xs[1] - 24, 24, 52),
        (xs[1] + 24, xs[2] - 24, 64, 92),
        (xs[2] + 24, xs[3] - 24, 104, 132),
        (xs[3] + 24, z_x - 38, 140, 160),
    ]
    for i, (ax1, ax2, t1, t2) in enumerate(arrow_stops):
        arrow_trim = anim_scalar([
            (0, 0, "hold"),
            (t1, 0, EASE_SNAPPY),
            (t2, 100, EASE_IN_OUT),
            (215, 100, EASE_SMOOTH),
            (235, 0, None),
        ])
        layers.append(make_shape_layer(
            ind=ind, name=f"Foldl Arrow {i+1}", op=op,
            shapes=[
                shape_group(f"ArrowLine{i+1}", [
                    shape_path(f"Line{i+1}", [(ax1, bot_y), (ax2, bot_y)]),
                    shape_trim(start=0, end=arrow_trim),
                    shape_stroke(PINE, 2.8, lc=2),
                ]),
                shape_group(f"ArrowTip{i+1}", [
                    make_arrow_head_path(ax2, bot_y, 0.0, size=7.5),
                    shape_trim(start=0, end=arrow_trim),
                    shape_stroke(PINE, 2.4, lc=2, lj=2),
                ]),
            ],
        ))
        ind += 1

    # Bottom track 4 data nodes (dim cleanly once strictly consumed)
    consume_frames = [20, 56, 96, 136]
    for i, nx in enumerate(xs):
        cf = consume_frames[i]
        node_op = anim_scalar([
            (0, 100, "hold"),
            (cf, 100, EASE_SMOOTH),
            (cf + 16, 36, EASE_IN_OUT),
            (218, 36, EASE_SMOOTH),
            (235, 100, None),
        ])
        layers.append(make_shape_layer(
            ind=ind, name=f"Foldl Node {i+1}", op=op,
            ks=make_transform(p=(nx, bot_y), o=node_op),
            shapes=[
                shape_group(f"BotNodeDot{i+1}", [
                    shape_ellipse("Dot", 8),
                    shape_fill(PINE),
                ]),
                shape_group(f"BotNode{i+1}", [
                    shape_rect("Card", 44, 38, r=10),
                    shape_stroke(PINE, 2.0),
                    shape_fill(PINE_TINT),
                ]),
            ],
        ))
        ind += 1

    # Bottom track base placeholder pill at z_x
    layers.append(make_shape_layer(
        ind=ind, name="Foldl Result Slot", op=op,
        ks=make_transform(p=(z_x, bot_y)),
        shapes=[
            shape_group("ResultSlot", [
                shape_rect("Slot", 72, 42, r=21),
                shape_stroke(HAIRLINE, 1.8, dashes=(4, 4)),
                shape_fill(LINEN, opacity=55),
            ]),
        ],
    ))
    ind += 1

    # Editorial Background Frame & Lane Dividers
    layers.append(make_shape_layer(
        ind=ind, name="Editorial Plate Backdrop", op=op,
        shapes=[
            shape_group("TopTrackRail", [
                shape_path("TopRail", [(110, top_y), (z_x, top_y)]),
                shape_stroke(HAIRLINE, 1.5),
            ]),
            shape_group("BotTrackRail", [
                shape_path("BotRail", [(110, bot_y), (z_x, bot_y)]),
                shape_stroke(HAIRLINE, 1.5),
            ]),
            shape_group("CenterRule", [
                shape_path("Divider", [(44, 184), (596, 184)]),
                shape_stroke(HAIRLINE, 1.4, dashes=(6, 5)),
            ]),
            shape_group("TopLaneTag", [
                shape_rect("Tag1", 10, 34, r=5, cx=56, cy=top_y),
                shape_fill(TERRACOTTA, opacity=82),
            ]),
            shape_group("BotLaneTag", [
                shape_rect("Tag2", 10, 34, r=5, cx=56, cy=bot_y),
                shape_fill(PINE, opacity=88),
            ]),
            shape_group("CanvasPlate", [
                shape_rect("Plate", 616, 336, r=18, cx=320, cy=180),
                shape_stroke(HAIRLINE, 1.5),
                shape_fill(FOLIO),
            ]),
        ],
    ))

    return make_animation("fold_reduction_flow", 640, 360, op, layers)


# ============================================================================
# 3. functor_applicative_monad.json (640x360, 300 frames / 5s loop)
# ============================================================================
def build_functor_applicative_monad() -> Dict[str, Any]:
    op = 300
    layers: List[Dict[str, Any]] = []
    ind = 1

    c1, c2, c3 = 118.0, 320.0, 522.0
    cy = 186.0

    # --- STAGE INDICATOR BAR (bottom progress) ---
    indicator_x = anim_vec2([
        (0, (c1, 318), EASE_SMOOTH),
        (85, (c1, 318), EASE_SNAPPY),
        (108, (c2, 318), EASE_SMOOTH),
        (185, (c2, 318), EASE_SNAPPY),
        (208, (c3, 318), EASE_SMOOTH),
        (285, (c3, 318), EASE_SMOOTH),
        (300, (c1, 318), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage Active Pill", op=op,
        ks=make_transform(p=indicator_x),
        shapes=[
            shape_group("StagePill", [
                shape_rect("Pill", 72, 6, r=3),
                shape_fill(PINE),
            ]),
        ],
    ))
    ind += 1

    # --- STAGE 1: FUNCTOR (fmap) — frames 0..95 ---
    # Function dot descending into Just frame along curved arc
    fmap_dot_pos = anim_vec2([
        (0, (c1 - 44, 78), EASE_SMOOTH),
        (18, (c1 - 24, 90), EASE_SNAPPY),
        (52, (c1, cy), EASE_SMOOTH),
        (78, (c1, cy), EASE_SMOOTH),
        (98, (c1 + 42, 92), None),
    ])
    fmap_dot_op = anim_scalar([
        (0, 0, EASE_SMOOTH),
        (14, 100, "hold"),
        (50, 100, EASE_SMOOTH),
        (68, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage1 Fmap Function Dot", op=op,
        ks=make_transform(p=fmap_dot_pos, o=fmap_dot_op),
        shapes=[
            shape_group("FuncDot", [
                shape_ellipse("Dot", 18),
                shape_stroke(FOLIO, 2.0),
                shape_fill(TERRACOTTA),
            ]),
        ],
    ))
    ind += 1

    # Curved lift rail for fmap
    fmap_rail_trim = anim_scalar([
        (0, 0, EASE_SMOOTH),
        (46, 100, "hold"),
        (72, 100, EASE_SMOOTH),
        (94, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage1 Fmap Arc", op=op,
        shapes=[
            shape_group("FmapArc", [
                shape_path(
                    "Arc",
                    [(c1 - 44, 78), (c1, cy - 22)],
                    in_tangents=[(0, 0), (-36, -34)],
                    out_tangents=[(28, -4), (0, 0)],
                ),
                shape_trim(start=0, end=fmap_rail_trim),
                shape_stroke(TERRACOTTA, 2.2, dashes=(5, 4), lc=2),
            ]),
        ],
    ))
    ind += 1

    # Stage 1 Value Dot inside Just frame (morphs color Charcoal -> Pine on arrival)
    s1_val_color = anim_color([
        (0, CHARCOAL, "hold"),
        (48, CHARCOAL, EASE_SMOOTH),
        (62, PINE, "hold"),
        (265, PINE, EASE_SMOOTH),
        (292, CHARCOAL, None),
    ])
    s1_val_scale = anim_vec2([
        (0, (100, 100), "hold"),
        (48, (100, 100), EASE_OVERSHOOT),
        (62, (132, 132), EASE_SMOOTH),
        (80, (108, 108), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage1 Functor Box", op=op,
        ks=make_transform(p=(c1, cy)),
        shapes=[
            shape_group("InnerVal", [
                shape_ellipse("ValDot", 24),
                shape_fill(s1_val_color),
            ], tr=shape_transform(s=s1_val_scale)),
            shape_group("JustFrame", [
                shape_rect("Frame", 92, 92, r=20),
                shape_stroke(PINE, 2.8),
                shape_fill(PINE_TINT, opacity=65),
            ]),
        ],
    ))
    ind += 1

    # --- STAGE 2: APPLICATIVE (<*>) — frames 95..195 ---
    # Two contextual frames converging along curved bezier rails
    app_rail_trim = anim_scalar([
        (0, 0, "hold"),
        (95, 0, EASE_SMOOTH),
        (145, 100, "hold"),
        (260, 100, EASE_SMOOTH),
        (292, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage2 Applicative Rails", op=op,
        shapes=[
            shape_group("UpperRail", [
                shape_path("Up", [(c2 - 58, cy - 62), (c2, cy)],
                           in_tangents=[(0, 0), (-32, -26)], out_tangents=[(26, 0), (0, 0)]),
                shape_trim(start=0, end=app_rail_trim),
                shape_stroke(TERRACOTTA, 2.2, lc=2),
            ]),
            shape_group("LowerRail", [
                shape_path("Low", [(c2 - 58, cy + 62), (c2, cy)],
                           in_tangents=[(0, 0), (-32, 26)], out_tangents=[(26, 0), (0, 0)]),
                shape_trim(start=0, end=app_rail_trim),
                shape_stroke(PINE, 2.2, lc=2),
            ]),
        ],
    ))
    ind += 1

    # Top Applicative Box (function diamond in context) sliding into center
    app_top_pos = anim_vec2([
        (0, (c2 - 58, cy - 62), "hold"),
        (102, (c2 - 58, cy - 62), EASE_SMOOTH),
        (152, (c2, cy), "hold"),
        (265, (c2, cy), EASE_SMOOTH),
        (295, (c2 - 58, cy - 62), None),
    ])
    app_top_op = anim_scalar([
        (0, 88, "hold"),
        (146, 88, EASE_SMOOTH),
        (160, 0, "hold"),
        (275, 0, EASE_SMOOTH),
        (295, 88, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage2 Top Context", op=op,
        ks=make_transform(p=app_top_pos, o=app_top_op),
        shapes=[
            shape_group("FuncDiamond", [
                shape_rect("Diamond", 16, 16, r=3),
                shape_fill(TERRACOTTA),
            ], tr=shape_transform(r=45)),
            shape_group("TopBox", [
                shape_rect("Box", 54, 54, r=14),
                shape_stroke(TERRACOTTA, 2.4),
                shape_fill(TERRACOTTA_TINT, opacity=80),
            ]),
        ],
    ))
    ind += 1

    # Bottom Applicative Box (value dot in context) sliding into center
    app_bot_pos = anim_vec2([
        (0, (c2 - 58, cy + 62), "hold"),
        (102, (c2 - 58, cy + 62), EASE_SMOOTH),
        (152, (c2, cy), "hold"),
        (265, (c2, cy), EASE_SMOOTH),
        (295, (c2 - 58, cy + 62), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage2 Bottom Context", op=op,
        ks=make_transform(p=app_bot_pos, o=app_top_op),
        shapes=[
            shape_group("ValCircle", [
                shape_ellipse("Circ", 18),
                shape_fill(PINE),
            ]),
            shape_group("BotBox", [
                shape_rect("Box", 54, 54, r=14),
                shape_stroke(PINE, 2.4),
                shape_fill(PINE_TINT, opacity=80),
            ]),
        ],
    ))
    ind += 1

    # Merged Applicative Frame appearing at center (c2, cy)
    merged_scale = anim_vec2([
        (0, (68, 68), "hold"),
        (146, (68, 68), EASE_OVERSHOOT),
        (170, (105, 105), EASE_SMOOTH),
        (188, (100, 100), "hold"),
        (268, (100, 100), EASE_SMOOTH),
        (292, (68, 68), None),
    ])
    merged_op = anim_scalar([
        (0, 0, "hold"),
        (146, 0, EASE_SMOOTH),
        (160, 100, "hold"),
        (268, 100, EASE_SMOOTH),
        (290, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage2 Merged Frame", op=op,
        ks=make_transform(p=(c2, cy), s=merged_scale, o=merged_op),
        shapes=[
            shape_group("MergedCore", [
                shape_ellipse("Core", 24),
                shape_stroke(TERRACOTTA, 3.0),
                shape_fill(PINE),
            ]),
            shape_group("MergedBox", [
                shape_rect("Frame", 96, 96, r=22),
                shape_stroke(PINE, 3.0),
                shape_fill(PINE_TINT, opacity=82),
            ]),
        ],
    ))
    ind += 1

    # --- STAGE 3: MONAD (>>= / join) — frames 195..300 ---
    # Outer redundant nested shell that contracts & flattens into the single Sage container!
    outer_shell_scale = anim_vec2([
        (0, (100, 100), "hold"),
        (205, (100, 100), EASE_SMOOTH),
        (246, (74, 74), "hold"),
        (285, (74, 74), EASE_SMOOTH),
        (300, (100, 100), None),
    ])
    outer_shell_op = anim_scalar([
        (0, 92, "hold"),
        (210, 92, EASE_SMOOTH),
        (246, 0, "hold"),
        (284, 0, EASE_SMOOTH),
        (299, 92, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage3 Outer Nested Shell", op=op,
        ks=make_transform(p=(c3, cy), s=outer_shell_scale, o=outer_shell_op),
        shapes=[
            shape_group("OuterNested", [
                shape_rect("OuterBox", 128, 128, r=28),
                shape_stroke(TERRACOTTA, 2.5, dashes=(6, 5)),
                shape_fill(TERRACOTTA_TINT, opacity=35),
            ]),
        ],
    ))
    ind += 1

    # Inner Sage Flattened Container (cleanly locks into verified Sage state)
    s3_stroke_color = anim_color([
        (0, PINE, "hold"),
        (218, PINE, EASE_SMOOTH),
        (248, SAGE, "hold"),
        (284, SAGE, EASE_SMOOTH),
        (299, PINE, None),
    ])
    s3_fill_color = anim_color([
        (0, PINE_TINT, "hold"),
        (218, PINE_TINT, EASE_SMOOTH),
        (248, SAGE_TINT, "hold"),
        (284, SAGE_TINT, EASE_SMOOTH),
        (299, PINE_TINT, None),
    ])
    s3_scale = anim_vec2([
        (0, (86, 86), "hold"),
        (218, (86, 86), EASE_OVERSHOOT),
        (250, (104, 104), EASE_SMOOTH),
        (268, (100, 100), "hold"),
        (286, (100, 100), EASE_SMOOTH),
        (300, (86, 86), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage3 Flattened Sage Container", op=op,
        ks=make_transform(p=(c3, cy), s=s3_scale),
        shapes=[
            shape_group("SageCore", [
                shape_ellipse("Core", 26),
                shape_fill(s3_stroke_color),
            ]),
            shape_group("FlattenedBox", [
                shape_rect("Box", 96, 96, r=22),
                shape_stroke(s3_stroke_color, 3.0),
                shape_fill(s3_fill_color, opacity=85),
            ]),
        ],
    ))
    ind += 1

    # Stage 3 Verified Halo Ripple
    s3_halo_scale = anim_vec2([
        (0, (80, 80), "hold"),
        (242, (80, 80), EASE_OUT),
        (278, (132, 132), None),
    ])
    s3_halo_op = anim_scalar([
        (0, 0, "hold"),
        (242, 0, "hold"),
        (245, 70, EASE_OUT),
        (280, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Stage3 Verified Ripple", op=op,
        ks=make_transform(p=(c3, cy), s=s3_halo_scale, o=s3_halo_op),
        shapes=[
            shape_group("Halo", [
                shape_rect("Ring", 98, 98, r=24),
                shape_stroke(SAGE, 2.2),
            ]),
        ],
    ))
    ind += 1

    # Connecting Stage Flow Arrows (Stage 1 -> Stage 2 -> Stage 3)
    layers.append(make_shape_layer(
        ind=ind, name="Editorial Stage Connectors", op=op,
        shapes=[
            shape_group("Conn1", [
                shape_path("Arrow1", [(184, cy), (222, cy)]),
                shape_stroke(HAIRLINE, 2.0, lc=2),
            ]),
            shape_group("Conn1Tip", [
                make_arrow_head_path(222, cy, 0.0, size=6.5),
                shape_stroke(HAIRLINE, 2.0, lc=2, lj=2),
            ]),
            shape_group("Conn2", [
                shape_path("Arrow2", [(388, cy), (426, cy)]),
                shape_stroke(HAIRLINE, 2.0, lc=2),
            ]),
            shape_group("Conn2Tip", [
                make_arrow_head_path(426, cy, 0.0, size=6.5),
                shape_stroke(HAIRLINE, 2.0, lc=2, lj=2),
            ]),
            shape_group("StageTrackBg", [
                shape_rect("Track", 480, 6, r=3, cx=320, cy=318),
                shape_fill(LINEN),
            ]),
            shape_group("Backdrop", [
                shape_rect("Plate", 616, 336, r=18, cx=320, cy=180),
                shape_stroke(HAIRLINE, 1.5),
                shape_fill(FOLIO),
            ]),
        ],
    ))

    return make_animation("functor_applicative_monad", 640, 360, op, layers)


# ============================================================================
# 4. lazy_thunk_sharing.json (640x360, 240 frames / 4s loop)
# ============================================================================
def build_lazy_thunk_sharing() -> Dict[str, Any]:
    op = 240
    layers: List[Dict[str, Any]] = []
    ind = 1

    root_p = (320.0, 74.0)
    shared_p = (320.0, 248.0)

    left_edge_v = [(296, 86), (190, 152), (254, 232)]
    left_edge_i = [(0, 0), (14, -44), (-38, -28)]
    left_edge_o = [(-44, 14), (-14, 44), (0, 0)]

    right_edge_v = [(344, 86), (450, 152), (386, 232)]
    right_edge_i = [(0, 0), (-14, -44), (38, -28)]
    right_edge_o = [(44, 14), (14, 44), (0, 0)]

    # Layer 1: Root '*' Multiplication Operator Node (pulses Sage when both refs return)
    root_stroke = anim_color([
        (0, CHARCOAL, "hold"),
        (160, CHARCOAL, EASE_SMOOTH),
        (178, SAGE, "hold"),
        (216, SAGE, EASE_SMOOTH),
        (236, CHARCOAL, None),
    ])
    root_scale = anim_vec2([
        (0, (100, 100), "hold"),
        (164, (100, 100), EASE_OVERSHOOT),
        (182, (112, 112), EASE_SMOOTH),
        (206, (100, 100), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Root Multiply Node", op=op,
        ks=make_transform(p=root_p, s=root_scale),
        shapes=[
            # Crisp geometric '*' star glyph (3 intersecting lines)
            shape_group("StarA", [
                shape_path("L1", [(0, -10), (0, 10)]),
                shape_stroke(root_stroke, 2.8, lc=2),
            ]),
            shape_group("StarB", [
                shape_path("L2", [(-8.6, -5), (8.6, 5)]),
                shape_stroke(root_stroke, 2.8, lc=2),
            ]),
            shape_group("StarC", [
                shape_path("L3", [(-8.6, 5), (8.6, -5)]),
                shape_stroke(root_stroke, 2.8, lc=2),
            ]),
            shape_group("RootCircle", [
                shape_ellipse("Ring", 58),
                shape_stroke(root_stroke, 2.8),
                shape_fill(FOLIO),
            ]),
        ],
    ))
    ind += 1

    # Layer 2: Evaluation Demand Pulse traveling DOWN left pointer edge (frames 22..72)
    demand_s = anim_scalar([
        (0, 0, "hold"),
        (22, 0, EASE_SMOOTH),
        (56, 70, EASE_SMOOTH),
        (76, 100, None),
    ])
    demand_e = anim_scalar([
        (0, 0, "hold"),
        (22, 0, EASE_SMOOTH),
        (46, 85, EASE_SMOOTH),
        (70, 100, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Demand Pulse Down Left", op=op,
        shapes=[
            shape_group("DemandSignal", [
                shape_path("LeftPath", left_edge_v, left_edge_i, left_edge_o),
                shape_trim(start=demand_s, end=demand_e),
                shape_stroke(TERRACOTTA, 4.2, lc=2),
            ]),
        ],
    ))
    ind += 1

    # Layer 3: Dual Shared Return Pulses illuminating BOTH pointers simultaneously! (frames 124..216)
    shared_ret_trim = anim_scalar([
        (0, 100, "hold"),
        (124, 100, EASE_SMOOTH),
        (168, 0, "hold"),
        (214, 0, EASE_SMOOTH),
        (234, 100, None),
    ])
    shared_ret_op = anim_scalar([
        (0, 0, "hold"),
        (122, 0, "hold"),
        (126, 100, "hold"),
        (212, 100, EASE_SMOOTH),
        (232, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Shared Return Highlights", op=op,
        ks=make_transform(o=shared_ret_op),
        shapes=[
            shape_group("LeftShared", [
                shape_path("LeftPath", left_edge_v, left_edge_i, left_edge_o),
                shape_trim(start=shared_ret_trim, end=100),
                shape_stroke(SAGE, 3.6, lc=2),
            ]),
            shape_group("RightShared", [
                shape_path("RightPath", right_edge_v, right_edge_i, right_edge_o),
                shape_trim(start=shared_ret_trim, end=100),
                shape_stroke(SAGE, 3.6, lc=2),
            ]),
        ],
    ))
    ind += 1

    # Layer 4: Shared Node — Evaluated Solid Botanical Pine Value (WHNF = 5)
    whnf_op = anim_scalar([
        (0, 0, "hold"),
        (92, 0, EASE_SMOOTH),
        (114, 100, "hold"),
        (212, 100, EASE_SMOOTH),
        (234, 0, None),
    ])
    whnf_scale = anim_vec2([
        (0, (84, 84), "hold"),
        (92, (84, 84), EASE_OVERSHOOT),
        (116, (106, 106), EASE_SMOOTH),
        (134, (100, 100), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Evaluated WHNF Node", op=op,
        ks=make_transform(p=shared_p, s=whnf_scale, o=whnf_op),
        shapes=[
            shape_group("WhnfValueCore", [
                shape_ellipse("ValDot", 22),
                shape_stroke(FOLIO, 2.5),
                shape_fill(SAGE),
            ]),
            shape_group("WhnfPill", [
                shape_rect("Pill", 124, 62, r=31),
                shape_stroke(PINE, 3.2),
                shape_fill(PINE_TINT),
            ]),
        ],
    ))
    ind += 1

    # Layer 5: Shared Node — Terracotta Dashed Thunk (2 + 3) collapsing inward on evaluation!
    thunk_op = anim_scalar([
        (0, 100, "hold"),
        (88, 100, EASE_SMOOTH),
        (108, 0, "hold"),
        (218, 0, EASE_SMOOTH),
        (236, 100, None),
    ])
    op1_pos = anim_vec2([
        (0, (-28, 0), "hold"),
        (72, (-28, 0), EASE_SNAPPY),
        (98, (0, 0), "hold"),
        (220, (0, 0), EASE_SMOOTH),
        (236, (-28, 0), None),
    ])
    op2_pos = anim_vec2([
        (0, (28, 0), "hold"),
        (72, (28, 0), EASE_SNAPPY),
        (98, (0, 0), "hold"),
        (220, (0, 0), EASE_SMOOTH),
        (236, (28, 0), None),
    ])
    dash_scroll = anim_scalar([(0, 0, EASE_LINEAR), (240, 48, None)])
    layers.append(make_shape_layer(
        ind=ind, name="Terracotta Dashed Thunk", op=op,
        ks=make_transform(p=shared_p, o=thunk_op),
        shapes=[
            shape_group("OperandLeft", [
                shape_ellipse("Op1", 16),
                shape_fill(TERRACOTTA),
            ], tr=shape_transform(p=op1_pos)),
            shape_group("OperandRight", [
                shape_ellipse("Op2", 16),
                shape_fill(TERRACOTTA),
            ], tr=shape_transform(p=op2_pos)),
            shape_group("PlusHoriz", [
                shape_path("H", [(-6, 0), (6, 0)]),
                shape_stroke(CHARCOAL, 2.2, lc=2),
            ]),
            shape_group("PlusVert", [
                shape_path("V", [(0, -6), (0, 6)]),
                shape_stroke(CHARCOAL, 2.2, lc=2),
            ]),
            shape_group("DashedThunkShell", [
                shape_rect("Shell", 136, 68, r=34),
                shape_stroke(TERRACOTTA, 2.8, dashes=(7, 5), dash_offset=dash_scroll),
                shape_fill(TERRACOTTA_TINT),
            ]),
        ],
    ))
    ind += 1

    # Layer 6: Evaluation Ripple Burst at Shared Node (frames 82..126)
    rip_scale = anim_vec2([
        (0, (70, 70), "hold"),
        (82, (70, 70), EASE_OUT),
        (126, (148, 148), None),
    ])
    rip_op = anim_scalar([
        (0, 0, "hold"),
        (82, 0, "hold"),
        (86, 75, EASE_OUT),
        (126, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Evaluation Ripple", op=op,
        ks=make_transform(p=shared_p, s=rip_scale, o=rip_op),
        shapes=[
            shape_group("Ripple", [
                shape_rect("Ring", 132, 66, r=33),
                shape_stroke(PINE, 2.4),
            ]),
        ],
    ))
    ind += 1

    # Layer 7: Base DAG Pointer Edges & Backdrop
    layers.append(make_shape_layer(
        ind=ind, name="DAG Base Edges and Backdrop", op=op,
        shapes=[
            shape_group("LeftBaseEdge", [
                shape_path("LBase", left_edge_v, left_edge_i, left_edge_o),
                shape_stroke(GRAPHITE, 2.2, opacity=65, lc=2),
            ]),
            shape_group("RightBaseEdge", [
                shape_path("RBase", right_edge_v, right_edge_i, right_edge_o),
                shape_stroke(GRAPHITE, 2.2, opacity=65, lc=2),
            ]),
            shape_group("LeftArrowTip", [
                make_arrow_head_path(254, 232, 34.0, size=7.5),
                shape_stroke(GRAPHITE, 2.0, opacity=70, lc=2, lj=2),
            ]),
            shape_group("RightArrowTip", [
                make_arrow_head_path(386, 232, 146.0, size=7.5),
                shape_stroke(GRAPHITE, 2.0, opacity=70, lc=2, lj=2),
            ]),
            shape_group("HeapZone", [
                shape_rect("HeapBg", 230, 114, r=18, cx=320, cy=248),
                shape_stroke(HAIRLINE, 1.4, dashes=(5, 5)),
                shape_fill(LINEN, opacity=45),
            ]),
            shape_group("Plate", [
                shape_rect("Backdrop", 616, 336, r=18, cx=320, cy=180),
                shape_stroke(HAIRLINE, 1.5),
                shape_fill(FOLIO),
            ]),
        ],
    ))

    return make_animation("lazy_thunk_sharing", 640, 360, op, layers)


# ============================================================================
# 5. zipper_tree_focus.json (640x360, 240 frames / 4s loop)
# ============================================================================
def build_zipper_tree_focus() -> Dict[str, Any]:
    op = 240
    layers: List[Dict[str, Any]] = []
    ind = 1

    # Balanced binary tree coordinates (left-center canvas)
    n_root = (232.0, 78.0)
    n_l = (142.0, 174.0)
    n_r = (322.0, 174.0)
    n_ll = (92.0, 274.0)
    n_lr = (192.0, 274.0)
    n_rl = (272.0, 274.0)
    n_rr = (372.0, 274.0)

    # Layer 1: Botanical Pine Focus Halo gliding Root -> Left -> Right Grandchild -> Left -> Root
    focus_pos = anim_vec2([
        (0, n_root, "hold"),
        (22, n_root, EASE_SMOOTH),
        (58, n_l, "hold"),
        (78, n_l, EASE_SMOOTH),
        (114, n_lr, "hold"),
        (146, n_lr, EASE_SMOOTH),
        (178, n_l, "hold"),
        (194, n_l, EASE_SMOOTH),
        (226, n_root, None),
    ])
    focus_pulse = anim_vec2([
        (0, (100, 100), EASE_SMOOTH),
        (60, (108, 108), EASE_SMOOTH),
        (126, (114, 114), EASE_SMOOTH),
        (180, (104, 104), EASE_SMOOTH),
        (240, (100, 100), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Zipper Focus Ring", op=op,
        ks=make_transform(p=focus_pos),
        shapes=[
            shape_group("OuterFocusPulse", [
                shape_ellipse("PulseRing", 62),
                shape_stroke(PINE, 1.8, opacity=45, dashes=(4, 4)),
            ], tr=shape_transform(s=focus_pulse)),
            shape_group("MainFocusRing", [
                shape_ellipse("FocusRing", 48),
                shape_stroke(PINE, 3.2),
            ]),
        ],
    ))
    ind += 1

    # Layer 2: Breadcrumb Pill #1 (LeftCrumb) appearing when moving Root -> L
    crumb1_pos = anim_vec2([
        (0, (578, 134), "hold"),
        (28, (578, 134), EASE_SNAPPY),
        (58, (526, 134), "hold"),
        (194, (526, 134), EASE_SMOOTH),
        (222, (578, 134), None),
    ])
    crumb1_op = anim_scalar([
        (0, 0, "hold"),
        (28, 0, EASE_SMOOTH),
        (54, 100, "hold"),
        (196, 100, EASE_SMOOTH),
        (220, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Breadcrumb Pill 1 LeftCrumb", op=op,
        ks=make_transform(p=crumb1_pos, o=crumb1_op),
        shapes=[
            shape_group("Crumb1Bar", [
                shape_rect("Bar", 44, 5, r=2.5, cx=8, cy=-6),
                shape_fill(CHARCOAL, opacity=75),
            ]),
            shape_group("Crumb1Sub", [
                shape_rect("Sub", 30, 4, r=2, cx=1, cy=6),
                shape_fill(GRAPHITE, opacity=65),
            ]),
            shape_group("Crumb1Dot", [
                shape_ellipse("Dot", 12, cx=-34, cy=0),
                shape_fill(TERRACOTTA),
            ]),
            shape_group("Crumb1Card", [
                shape_rect("Card", 106, 44, r=12),
                shape_stroke(TERRACOTTA, 2.0),
                shape_fill(TERRACOTTA_TINT),
            ]),
        ],
    ))
    ind += 1

    # Layer 3: Breadcrumb Pill #2 (RightCrumb) appearing when moving L -> LR
    crumb2_pos = anim_vec2([
        (0, (578, 194), "hold"),
        (84, (578, 194), EASE_SNAPPY),
        (114, (526, 194), "hold"),
        (146, (526, 194), EASE_SMOOTH),
        (174, (578, 194), None),
    ])
    crumb2_op = anim_scalar([
        (0, 0, "hold"),
        (84, 0, EASE_SMOOTH),
        (110, 100, "hold"),
        (148, 100, EASE_SMOOTH),
        (172, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Breadcrumb Pill 2 RightCrumb", op=op,
        ks=make_transform(p=crumb2_pos, o=crumb2_op),
        shapes=[
            shape_group("Crumb2Bar", [
                shape_rect("Bar", 44, 5, r=2.5, cx=8, cy=-6),
                shape_fill(CHARCOAL, opacity=75),
            ]),
            shape_group("Crumb2Sub", [
                shape_rect("Sub", 34, 4, r=2, cx=3, cy=6),
                shape_fill(GRAPHITE, opacity=65),
            ]),
            shape_group("Crumb2Dot", [
                shape_ellipse("Dot", 12, cx=-34, cy=0),
                shape_fill(PINE),
            ]),
            shape_group("Crumb2Card", [
                shape_rect("Card", 106, 44, r=12),
                shape_stroke(PINE, 2.0),
                shape_fill(PINE_TINT),
            ]),
        ],
    ))
    ind += 1

    # Layer 4: LR Local O(1) Modification Highlight (Sage pulse at frames 116..148)
    lr_mod_op = anim_scalar([
        (0, 0, "hold"),
        (116, 0, EASE_SMOOTH),
        (128, 100, "hold"),
        (146, 100, EASE_SMOOTH),
        (164, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Focus Local Update Highlight", op=op,
        ks=make_transform(p=n_lr, o=lr_mod_op),
        shapes=[
            shape_group("SageNode", [
                shape_ellipse("Node", 34),
                shape_stroke(SAGE, 2.8),
                shape_fill(SAGE_TINT),
            ]),
        ],
    ))
    ind += 1

    # Layer 5: Tree Nodes (7 balanced nodes)
    all_nodes = [
        ("Root", n_root, PINE),
        ("Left", n_l, CHARCOAL),
        ("Right", n_r, GRAPHITE),
        ("LL", n_ll, GRAPHITE),
        ("LR", n_lr, CHARCOAL),
        ("RL", n_rl, GRAPHITE),
        ("RR", n_rr, GRAPHITE),
    ]
    node_groups = []
    for nm, (nx, ny), col in all_nodes:
        node_groups.append(shape_group(f"Node_{nm}", [
            shape_ellipse("InnerDot", 10, cx=nx, cy=ny),
            shape_fill(col),
        ]))
        node_groups.append(shape_group(f"NodeRing_{nm}", [
            shape_ellipse("Disc", 34, cx=nx, cy=ny),
            shape_stroke(col, 2.2),
            shape_fill(FOLIO),
        ]))
    layers.append(make_shape_layer(ind=ind, name="Binary Tree Nodes", op=op, shapes=node_groups))
    ind += 1

    # Layer 6: Active Animated Focus Edges (Root->L and L->LR)
    e1_trim = anim_scalar([
        (0, 0, "hold"),
        (22, 0, EASE_SMOOTH),
        (56, 100, "hold"),
        (194, 100, EASE_SMOOTH),
        (224, 0, None),
    ])
    e2_trim = anim_scalar([
        (0, 0, "hold"),
        (78, 0, EASE_SMOOTH),
        (112, 100, "hold"),
        (146, 100, EASE_SMOOTH),
        (176, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Active Traversal Edges", op=op,
        shapes=[
            shape_group("EdgeRootToL", [
                shape_path("RL", [n_root, n_l]),
                shape_trim(start=0, end=e1_trim),
                shape_stroke(PINE, 3.4, lc=2),
            ]),
            shape_group("EdgeLToLR", [
                shape_path("LLR", [n_l, n_lr]),
                shape_trim(start=0, end=e2_trim),
                shape_stroke(PINE, 3.4, lc=2),
            ]),
        ],
    ))
    ind += 1

    # Layer 7: Static Tree Edges + Breadcrumb Trail Margin Panel + Backdrop
    tree_edges = [
        (n_root, n_l), (n_root, n_r),
        (n_l, n_ll), (n_l, n_lr),
        (n_r, n_rl), (n_r, n_rr),
    ]
    edge_groups = [
        shape_group(f"TreeEdge{i+1}", [
            shape_path(f"E{i+1}", [p1, p2]),
            shape_stroke(HAIRLINE, 2.2, lc=2),
        ])
        for i, (p1, p2) in enumerate(tree_edges)
    ]
    edge_groups.extend([
        shape_group("MarginHeaderBar", [
            shape_rect("Header", 68, 6, r=3, cx=526, cy=74),
            shape_fill(GRAPHITE, opacity=45),
        ]),
        shape_group("BreadcrumbPanel", [
            shape_rect("Panel", 142, 268, r=14, cx=526, cy=180),
            shape_stroke(HAIRLINE, 1.4, dashes=(5, 4)),
            shape_fill(LINEN, opacity=55),
        ]),
        shape_group("Plate", [
            shape_rect("Backdrop", 616, 336, r=18, cx=320, cy=180),
            shape_stroke(HAIRLINE, 1.5),
            shape_fill(FOLIO),
        ]),
    ])
    layers.append(make_shape_layer(ind=ind, name="Tree Structure and Margin", op=op, shapes=edge_groups))

    return make_animation("zipper_tree_focus", 640, 360, op, layers)


# ============================================================================
# 6. typeclass_constellation.json (640x360, 240 frames / 4s loop)
# ============================================================================
def build_typeclass_constellation() -> Dict[str, Any]:
    op = 240
    layers: List[Dict[str, Any]] = []
    ind = 1

    # Lattice nodes:
    # Cluster 1: Eq -> Ord
    p_eq = (112.0, 108.0)
    p_ord = (242.0, 108.0)
    # Cluster 2: Semigroup -> Monoid
    p_semi = (112.0, 252.0)
    p_mon = (242.0, 252.0)
    # Cluster 3: Functor -> Applicative -> Monad
    p_func = (376.0, 92.0)
    p_app = (468.0, 180.0)
    p_monad = (552.0, 268.0)

    # Pulse arrival halos on subclass nodes (Ord, Monoid, Applicative, Monad)
    pulse_nodes = [
        ("OrdHalo", p_ord, 52, 92, PINE),
        ("MonoidHalo", p_mon, 82, 122, PINE),
        ("ApplicativeHalo", p_app, 114, 154, TERRACOTTA),
        ("MonadHalo", p_monad, 166, 212, SAGE),
    ]
    for nm, pos, t0, t1, col in pulse_nodes:
        h_scale = anim_vec2([
            (0, (80, 80), "hold"),
            (t0, (80, 80), EASE_OUT),
            (t1, (152, 152), None),
        ])
        h_op = anim_scalar([
            (0, 0, "hold"),
            (t0, 0, "hold"),
            (t0 + 4, 72, EASE_OUT),
            (t1, 0, None),
        ])
        layers.append(make_shape_layer(
            ind=ind, name=nm, op=op,
            ks=make_transform(p=pos, s=h_scale, o=h_op),
            shapes=[
                shape_group(nm, [
                    shape_ellipse("Ring", 46),
                    shape_stroke(col, 2.2),
                ]),
            ],
        ))
        ind += 1

    # Lattice Nodes (front layer over edges)
    node_specs = [
        ("Eq", p_eq, CHARCOAL, FOLIO, 22),
        ("Ord", p_ord, PINE, PINE_TINT, 24),
        ("Semigroup", p_semi, CHARCOAL, FOLIO, 22),
        ("Monoid", p_mon, PINE, PINE_TINT, 24),
        ("Functor", p_func, PINE, PINE_TINT, 24),
        ("Applicative", p_app, TERRACOTTA, TERRACOTTA_TINT, 26),
        ("Monad", p_monad, SAGE, SAGE_TINT, 28),
    ]
    node_shapes = []
    for nm, (nx, ny), st_col, fl_col, rad in node_specs:
        node_shapes.append(shape_group(f"Core_{nm}", [
            shape_ellipse("Dot", rad * 0.45, cx=nx, cy=ny),
            shape_fill(st_col),
        ]))
        node_shapes.append(shape_group(f"Node_{nm}", [
            shape_ellipse("Disc", rad * 2.0, cx=nx, cy=ny),
            shape_stroke(st_col, 2.6),
            shape_fill(fl_col),
        ]))
    layers.append(make_shape_layer(ind=ind, name="Typeclass Lattice Nodes", op=op, shapes=node_shapes))
    ind += 1

    # Animated Signal Pulses along Superclass Edges (trim-path travelling segments)
    edge_pulses = [
        ("EqToOrd", p_eq, p_ord, 12, 56, PINE),
        ("SemiToMon", p_semi, p_mon, 42, 86, PINE),
        ("FuncToApp", p_func, p_app, 70, 118, TERRACOTTA),
        ("AppToMonad", p_app, p_monad, 122, 170, SAGE),
    ]
    for nm, p1, p2, t_start, t_end, col in edge_pulses:
        tm_s = anim_scalar([
            (0, 0, "hold"),
            (t_start + 12, 0, EASE_SMOOTH),
            (t_end + 14, 100, None),
        ])
        tm_e = anim_scalar([
            (0, 0, "hold"),
            (t_start, 0, EASE_SMOOTH),
            (t_end, 100, None),
        ])
        layers.append(make_shape_layer(
            ind=ind, name=f"Pulse_{nm}", op=op,
            shapes=[
                shape_group(f"Sig_{nm}", [
                    shape_path(f"P_{nm}", [p1, p2]),
                    shape_trim(start=tm_s, end=tm_e),
                    shape_stroke(col, 4.2, lc=2),
                ]),
            ],
        ))
        ind += 1

    # Static Superclass Lattice Edges + Subtle Cluster Regions + Backdrop
    base_edges = [
        ("EqOrd", p_eq, p_ord),
        ("SemiMon", p_semi, p_mon),
        ("FuncApp", p_func, p_app),
        ("AppMonad", p_app, p_monad),
    ]
    bg_shapes = []
    for nm, p1, p2 in base_edges:
        bg_shapes.append(shape_group(f"BaseEdge_{nm}", [
            shape_path(f"BE_{nm}", [p1, p2]),
            shape_stroke(GRAPHITE, 2.2, opacity=58, lc=2),
        ]))

    # Subtle curved companion bridge from Monoid -> Applicative (dashed editorial arc)
    bg_shapes.append(shape_group("MonoidToApplicativeBridge", [
        shape_path(
            "Bridge",
            [p_mon, p_app],
            in_tangents=[(0, 0), (-75, 42)],
            out_tangents=[(75, -10), (0, 0)],
        ),
        shape_stroke(HAIRLINE, 1.6, dashes=(5, 5), lc=2),
    ]))

    # Subtle cluster frames
    bg_shapes.extend([
        shape_group("OrderCluster", [
            shape_rect("OrderBox", 224, 104, r=16, cx=177, cy=108),
            shape_stroke(HAIRLINE, 1.3, dashes=(4, 4)),
            shape_fill(LINEN, opacity=45),
        ]),
        shape_group("AlgebraCluster", [
            shape_rect("AlgebraBox", 224, 104, r=16, cx=177, cy=252),
            shape_stroke(HAIRLINE, 1.3, dashes=(4, 4)),
            shape_fill(LINEN, opacity=45),
        ]),
        shape_group("ComputationCluster", [
            shape_rect("CompBox", 274, 266, r=18, cx=464, cy=180),
            shape_stroke(HAIRLINE, 1.3, dashes=(4, 4)),
            shape_fill(PINE_TINT, opacity=30),
        ]),
        shape_group("Plate", [
            shape_rect("Backdrop", 616, 336, r=18, cx=320, cy=180),
            shape_stroke(HAIRLINE, 1.5),
            shape_fill(FOLIO),
        ]),
    ])
    layers.append(make_shape_layer(ind=ind, name="Lattice Structure and Clusters", op=op, shapes=bg_shapes))

    return make_animation("typeclass_constellation", 640, 360, op, layers)


# ============================================================================
# 7. chapter_complete_seal.json (240x240, 90 frames / 1.5s play-once)
# ============================================================================
def build_chapter_complete_seal() -> Dict[str, Any]:
    op = 90
    layers: List[Dict[str, Any]] = []
    ind = 1

    # Layer 1: 8 Subtle Radial Ink Ticks bursting outward (frames 44..84)
    tick_s = anim_scalar([
        (0, 0, "hold"),
        (52, 0, EASE_OUT),
        (84, 34, None),
    ])
    tick_e = anim_scalar([
        (0, 0, "hold"),
        (44, 0, EASE_SNAPPY),
        (74, 100, None),
    ])
    tick_op = anim_scalar([
        (0, 0, "hold"),
        (44, 0, "hold"),
        (48, 90, EASE_SMOOTH),
        (86, 55, None),
    ])
    tick_groups = []
    for k in range(8):
        ang = math.radians(k * 45.0)
        p1 = (120 + 91 * math.cos(ang), 120 + 91 * math.sin(ang))
        p2 = (120 + 109 * math.cos(ang), 120 + 109 * math.sin(ang))
        col = PINE if k % 2 == 0 else TERRACOTTA
        tick_groups.append(shape_group(f"RadialTick{k+1}", [
            shape_path(f"Tick{k+1}", [p1, p2]),
            shape_trim(start=tick_s, end=tick_e),
            shape_stroke(col, 2.6, lc=2),
        ]))
    layers.append(make_shape_layer(
        ind=ind, name="Radial Ink Ticks", op=op,
        ks=make_transform(o=tick_op),
        shapes=tick_groups,
    ))
    ind += 1

    # Layer 2: Crisp Center Checkmark Stroke-Draw (frames 28..58)
    check_trim = anim_scalar([
        (0, 0, "hold"),
        (28, 0, EASE_SNAPPY),
        (58, 100, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Seal Checkmark", op=op,
        shapes=[
            shape_group("Checkmark", [
                shape_path("CheckPath", [(86, 122), (109, 146), (156, 94)]),
                shape_trim(start=0, end=check_trim),
                shape_stroke(SAGE, 7.5, lc=2, lj=2),
            ]),
        ],
    ))
    ind += 1

    # Layer 3: Outer Botanical Pine Seal Ring (trim-path draw frames 6..42)
    outer_trim = anim_scalar([
        (0, 0, "hold"),
        (6, 0, EASE_SMOOTH),
        (42, 100, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Outer Botanical Seal Ring", op=op,
        ks=make_transform(p=(120, 120)),
        shapes=[
            shape_group("OuterRing", [
                shape_ellipse("Ring", 162),
                shape_trim(start=0, end=outer_trim, offset=-90),
                shape_stroke(PINE, 4.5, lc=2),
            ]),
        ],
    ))
    ind += 1

    # Layer 4: Inner Fine Editorial Hairline Ring (counter-drawn frames 14..48)
    inner_trim = anim_scalar([
        (0, 0, "hold"),
        (14, 0, EASE_SMOOTH),
        (48, 100, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Inner Hairline Ring", op=op,
        ks=make_transform(p=(120, 120)),
        shapes=[
            shape_group("InnerRing", [
                shape_ellipse("Ring", 138),
                shape_trim(start=0, end=inner_trim, offset=90),
                shape_stroke(GRAPHITE, 1.5, opacity=55, dashes=(4, 4), lc=2),
            ]),
        ],
    ))
    ind += 1

    # Layer 5 (Bottom): Soft Sage-Tinted Seal Disc scaling in with crisp settle
    disc_scale = anim_vec2([
        (0, (35, 35), EASE_OVERSHOOT),
        (24, (104, 104), EASE_SMOOTH),
        (38, (100, 100), None),
    ])
    disc_op = anim_scalar([
        (0, 0, EASE_OUT),
        (18, 100, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Seal Surface Disc", op=op,
        ks=make_transform(p=(120, 120), s=disc_scale, o=disc_op),
        shapes=[
            shape_group("SealDisc", [
                shape_ellipse("Disc", 156),
                shape_fill(SAGE_TINT),
            ]),
        ],
    ))

    return make_animation("chapter_complete_seal", 240, 240, op, layers)


# ============================================================================
# 7. state_monad_threading.json (640x360, 240 frames / 4s loop)
# Visual choreography of State s a threading immutable state pills s0 -> s1 -> s2
# through pure function nodes while emitting outputs (a, s1) and (b, s2) along
# smooth trim-path connectors.
# ============================================================================
def build_state_monad_threading() -> Dict[str, Any]:
    op = 240
    layers: List[Dict[str, Any]] = []
    ind = 1

    spine_y = 128.0
    out_y = 252.0
    s0_x = 92.0
    f1_x = 232.0
    s1_x = 330.0
    f2_x = 428.0
    s2_x = 548.0

    # --- Layer 1: Bottom Timeline Phase Bar ---
    phase_x = anim_vec2([
        (0, (s0_x, 318), EASE_SMOOTH),
        (16, (s0_x, 318), EASE_SNAPPY),
        (56, (f1_x, 318), EASE_SMOOTH),
        (82, (s1_x, 318), EASE_SMOOTH),
        (114, (s1_x, 318), EASE_SNAPPY),
        (148, (f2_x, 318), EASE_SMOOTH),
        (184, (s2_x, 318), "hold"),
        (220, (s2_x, 318), EASE_SMOOTH),
        (240, (s0_x, 318), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="State Threading Phase Pill", op=op,
        ks=make_transform(p=phase_x),
        shapes=[
            shape_group("PhasePill", [
                shape_rect("Pill", 64, 6, r=3),
                shape_fill(PINE),
            ]),
        ],
    ))
    ind += 1

    # --- Layer 2: Final Verified Halo at (b, s2) Pair Badge ---
    pair_halo_scale = anim_vec2([
        (0, (74, 74), "hold"),
        (186, (74, 74), EASE_OUT),
        (222, (132, 132), None),
    ])
    pair_halo_op = anim_scalar([
        (0, 0, "hold"),
        (186, 0, "hold"),
        (190, 72, EASE_OUT),
        (224, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Final Tuple Verified Halo", op=op,
        ks=make_transform(p=(s2_x, out_y), s=pair_halo_scale, o=pair_halo_op),
        shapes=[
            shape_group("TupleHalo", [
                shape_rect("HaloRect", 82, 48, r=24),
                shape_stroke(SAGE, 2.4),
            ]),
        ],
    ))
    ind += 1

    # --- Layer 3: Final Emitted Tuple (b, s2) Sage Capsule ---
    pair_op = anim_scalar([
        (0, 0, "hold"),
        (178, 0, EASE_SMOOTH),
        (192, 100, "hold"),
        (222, 100, EASE_SMOOTH),
        (236, 0, None),
    ])
    pair_scale = anim_vec2([
        (0, (82, 82), "hold"),
        (178, (82, 82), EASE_OVERSHOOT),
        (196, (104, 104), EASE_SMOOTH),
        (210, (100, 100), None),
    ])
    pair_check_trim = anim_scalar([
        (0, 0, "hold"),
        (190, 0, EASE_SNAPPY),
        (210, 100, "hold"),
        (224, 100, EASE_SMOOTH),
        (236, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Final Verified Tuple Pill", op=op,
        ks=make_transform(p=(s2_x, out_y), s=pair_scale, o=pair_op),
        shapes=[
            shape_group("PairDotLeft", [
                shape_ellipse("ValDot", 13, cx=-18, cy=0),
                shape_fill(TERRACOTTA),
            ]),
            shape_group("PairDotRight", [
                shape_ellipse("StateDot", 13, cx=2, cy=0),
                shape_fill(SAGE),
            ]),
            shape_group("PairCheck", [
                shape_path("Check", [(15, 1), (20, 6), (29, -5)], closed=False),
                shape_trim(start=0, end=pair_check_trim),
                shape_stroke(SAGE, 2.6, lc=2, lj=2),
            ]),
            shape_group("PairCapsule", [
                shape_rect("Pill", 78, 42, r=21),
                shape_stroke(SAGE, 2.6),
                shape_fill(SAGE_TINT),
            ]),
        ],
    ))
    ind += 1

    # --- Layer 4: Traveling Immutable State Pill (s0 -> s1 -> s2) ---
    pill_pos = anim_vec2([
        (0, (s0_x, spine_y), EASE_SMOOTH),
        (16, (s0_x, spine_y), EASE_SNAPPY),
        (52, (f1_x, spine_y), EASE_SMOOTH),
        (68, (f1_x, spine_y), EASE_SNAPPY),
        (100, (s1_x, spine_y), EASE_SMOOTH),
        (114, (s1_x, spine_y), EASE_SNAPPY),
        (146, (f2_x, spine_y), EASE_SMOOTH),
        (162, (f2_x, spine_y), EASE_SNAPPY),
        (190, (s2_x, spine_y), "hold"),
        (222, (s2_x, spine_y), EASE_SMOOTH),
        (240, (s0_x, spine_y), None),
    ])
    pill_color = anim_color([
        (0, PINE, "hold"),
        (54, PINE, EASE_SMOOTH),
        (70, TERRACOTTA, "hold"),
        (148, TERRACOTTA, EASE_SMOOTH),
        (164, SAGE, "hold"),
        (222, SAGE, EASE_SMOOTH),
        (238, PINE, None),
    ])
    pill_scale = anim_vec2([
        (0, (100, 100), "hold"),
        (48, (100, 100), EASE_OVERSHOOT),
        (60, (114, 108), EASE_SMOOTH),
        (74, (100, 100), "hold"),
        (142, (100, 100), EASE_OVERSHOOT),
        (154, (114, 108), EASE_SMOOTH),
        (168, (100, 100), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Threaded State Pill", op=op,
        ks=make_transform(p=pill_pos, s=pill_scale),
        shapes=[
            shape_group("StateCore", [
                shape_ellipse("Core", 11),
                shape_fill(FOLIO),
            ]),
            shape_group("StateCapsule", [
                shape_rect("Capsule", 56, 36, r=18),
                shape_stroke(FOLIO, 2.0),
                shape_fill(pill_color),
            ]),
        ],
    ))
    ind += 1

    # --- Layer 5: Emitted Output Token a (drops from f1 -> (a, s1) slot) ---
    out_a_pos = anim_vec2([
        (0, (f1_x, spine_y + 24), "hold"),
        (58, (f1_x, spine_y + 24), EASE_SNAPPY),
        (94, (f1_x, out_y), "hold"),
        (220, (f1_x, out_y), EASE_SMOOTH),
        (236, (f1_x, spine_y + 24), None),
    ])
    out_a_op = anim_scalar([
        (0, 0, "hold"),
        (56, 0, EASE_OUT),
        (66, 100, "hold"),
        (220, 100, EASE_SMOOTH),
        (234, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Emitted Output a", op=op,
        ks=make_transform(p=out_a_pos, o=out_a_op),
        shapes=[
            shape_group("OutputADot", [
                shape_ellipse("DotA", 18),
                shape_stroke(FOLIO, 2.2),
                shape_fill(TERRACOTTA),
            ]),
        ],
    ))
    ind += 1

    # --- Layer 6: Emitted Output Token b (drops from f2 -> (b, s2) slot) ---
    out_b_pos = anim_vec2([
        (0, (f2_x, spine_y + 24), "hold"),
        (152, (f2_x, spine_y + 24), EASE_SNAPPY),
        (184, (f2_x, out_y), "hold"),
        (220, (f2_x, out_y), EASE_SMOOTH),
        (236, (f2_x, spine_y + 24), None),
    ])
    out_b_op = anim_scalar([
        (0, 0, "hold"),
        (150, 0, EASE_OUT),
        (160, 100, "hold"),
        (220, 100, EASE_SMOOTH),
        (234, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Emitted Output b", op=op,
        ks=make_transform(p=out_b_pos, o=out_b_op),
        shapes=[
            shape_group("OutputBDot", [
                shape_ellipse("DotB", 18),
                shape_stroke(FOLIO, 2.2),
                shape_fill(SAGE),
            ]),
        ],
    ))
    ind += 1

    # --- Layer 7: Pure Function Node f1 (pulses & rotates diamond on state pass) ---
    f1_scale = anim_vec2([
        (0, (100, 100), "hold"),
        (46, (100, 100), EASE_OVERSHOOT),
        (60, (109, 109), EASE_SMOOTH),
        (76, (100, 100), None),
    ])
    f1_rot = anim_scalar([
        (0, 45, "hold"),
        (48, 45, EASE_SMOOTH),
        (72, 135, "hold"),
        (224, 135, EASE_SMOOTH),
        (240, 45, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Pure Function Node f1", op=op,
        ks=make_transform(p=(f1_x, spine_y), s=f1_scale),
        shapes=[
            shape_group("F1Diamond", [
                shape_rect("Diamond", 18, 18, r=4),
                shape_fill(PINE),
            ], tr=shape_transform(r=f1_rot)),
            shape_group("F1Card", [
                shape_rect("Card", 72, 54, r=14),
                shape_stroke(CHARCOAL, 2.2),
                shape_fill(PINE_TINT, opacity=82),
            ]),
        ],
    ))
    ind += 1

    # --- Layer 8: Pure Function Node f2 (pulses & rotates diamond on state pass) ---
    f2_scale = anim_vec2([
        (0, (100, 100), "hold"),
        (140, (100, 100), EASE_OVERSHOOT),
        (154, (109, 109), EASE_SMOOTH),
        (170, (100, 100), None),
    ])
    f2_rot = anim_scalar([
        (0, 45, "hold"),
        (142, 45, EASE_SMOOTH),
        (166, 135, "hold"),
        (224, 135, EASE_SMOOTH),
        (240, 45, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Pure Function Node f2", op=op,
        ks=make_transform(p=(f2_x, spine_y), s=f2_scale),
        shapes=[
            shape_group("F2Diamond", [
                shape_rect("Diamond", 18, 18, r=4),
                shape_fill(TERRACOTTA),
            ], tr=shape_transform(r=f2_rot)),
            shape_group("F2Card", [
                shape_rect("Card", 72, 54, r=14),
                shape_stroke(CHARCOAL, 2.2),
                shape_fill(TERRACOTTA_TINT, opacity=82),
            ]),
        ],
    ))
    ind += 1

    # --- Layer 9: Smooth Trim-Path Spine & Output Drop Connectors ---
    spine_segments = [
        (s0_x + 30, f1_x - 40, 16, 52, PINE),
        (f1_x + 40, s1_x - 30, 68, 100, TERRACOTTA),
        (s1_x + 30, f2_x - 40, 114, 146, TERRACOTTA),
        (f2_x + 40, s2_x - 38, 162, 190, SAGE),
    ]
    spine_arrow_groups = []
    for i, (ax1, ax2, t1, t2, col) in enumerate(spine_segments):
        seg_trim = anim_scalar([
            (0, 0, "hold"),
            (t1, 0, EASE_SNAPPY),
            (t2, 100, "hold"),
            (220, 100, EASE_SMOOTH),
            (236, 0, None),
        ])
        spine_arrow_groups.append(shape_group(f"SpineArrow{i+1}", [
            shape_path(f"Line{i+1}", [(ax1, spine_y), (ax2, spine_y)]),
            make_arrow_head_path(ax2, spine_y, 0.0, size=7.0),
            shape_trim(start=0, end=seg_trim),
            shape_stroke(col, 2.5, lc=2, lj=2),
        ]))
    layers.append(make_shape_layer(
        ind=ind, name="State Spine Arrows", op=op,
        shapes=spine_arrow_groups,
    ))
    ind += 1

    # Output drop connectors from f1 -> out_a, f2 -> out_b, and s2 -> final tuple
    drop_specs = [
        ("EmitA", [(f1_x, spine_y + 28), (f1_x, out_y - 22)], (f1_x, out_y - 22), 90.0, 56, 94, TERRACOTTA),
        ("EmitB", [(f2_x, spine_y + 28), (f2_x, out_y - 22)], (f2_x, out_y - 22), 90.0, 150, 184, SAGE),
        ("JoinState", [(s2_x, spine_y + 22), (s2_x, out_y - 24)], (s2_x, out_y - 24), 90.0, 174, 196, SAGE),
        ("JoinOutput", [(f2_x + 38, out_y), (s2_x - 42, out_y)], (s2_x - 42, out_y), 0.0, 176, 196, SAGE),
    ]
    drop_groups = []
    for label, pts, tip, ang, t1, t2, col in drop_specs:
        d_trim = anim_scalar([
            (0, 0, "hold"),
            (t1, 0, EASE_SMOOTH),
            (t2, 100, "hold"),
            (220, 100, EASE_SMOOTH),
            (236, 0, None),
        ])
        drop_groups.append(shape_group(f"Drop_{label}", [
            shape_path(f"Path_{label}", pts),
            make_arrow_head_path(tip[0], tip[1], ang, size=6.8),
            shape_trim(start=0, end=d_trim),
            shape_stroke(col, 2.3, dashes=(5, 4) if label.startswith("Emit") else None, lc=2, lj=2),
        ]))
    layers.append(make_shape_layer(
        ind=ind, name="Output Drop Connectors", op=op,
        shapes=drop_groups,
    ))
    ind += 1

    # --- Layer: Waypoint & Output Receiver Slots ---
    layers.append(make_shape_layer(
        ind=ind, name="State & Output Slots", op=op,
        shapes=[
            shape_group("S0Slot", [
                shape_rect("S0", 60, 38, r=19, cx=s0_x, cy=spine_y),
                shape_stroke(PINE, 1.8, opacity=55, dashes=(4, 4)),
                shape_fill(PINE_TINT, opacity=45),
            ]),
            shape_group("S1Slot", [
                shape_rect("S1", 56, 36, r=18, cx=s1_x, cy=spine_y),
                shape_stroke(TERRACOTTA, 1.8, opacity=55, dashes=(4, 4)),
                shape_fill(TERRACOTTA_TINT, opacity=45),
            ]),
            shape_group("S2Slot", [
                shape_rect("S2", 64, 40, r=20, cx=s2_x, cy=spine_y),
                shape_stroke(SAGE, 1.8, opacity=65, dashes=(4, 4)),
                shape_fill(SAGE_TINT, opacity=45),
            ]),
            shape_group("OutASlot", [
                shape_rect("OutA", 72, 40, r=20, cx=f1_x, cy=out_y),
                shape_stroke(HAIRLINE, 1.8),
                shape_fill(LINEN, opacity=70),
            ]),
            shape_group("OutBSlot", [
                shape_rect("OutB", 72, 40, r=20, cx=f2_x, cy=out_y),
                shape_stroke(HAIRLINE, 1.8),
                shape_fill(LINEN, opacity=70),
            ]),
            shape_group("FinalPairSlot", [
                shape_rect("PairSlot", 78, 42, r=21, cx=s2_x, cy=out_y),
                shape_stroke(HAIRLINE, 1.8, dashes=(4, 4)),
                shape_fill(LINEN, opacity=55),
            ]),
        ],
    ))
    ind += 1

    # --- Bottom Layer: Editorial Plate Backdrop & Rails ---
    layers.append(make_shape_layer(
        ind=ind, name="Editorial Plate Backdrop", op=op,
        shapes=[
            shape_group("SpineRail", [
                shape_path("Rail", [(s0_x, spine_y), (s2_x, spine_y)]),
                shape_stroke(HAIRLINE, 1.5),
            ]),
            shape_group("LaneDivider", [
                shape_path("Divider", [(44, 194), (596, 194)]),
                shape_stroke(HAIRLINE, 1.4, dashes=(6, 5)),
            ]),
            shape_group("ProgressRail", [
                shape_path("PRail", [(s0_x, 318), (s2_x, 318)]),
                shape_stroke(HAIRLINE, 2.0, lc=2),
            ]),
            shape_group("StateLaneTag", [
                shape_rect("Tag1", 10, 34, r=5, cx=46, cy=spine_y),
                shape_fill(PINE, opacity=88),
            ]),
            shape_group("OutputLaneTag", [
                shape_rect("Tag2", 10, 34, r=5, cx=46, cy=out_y),
                shape_fill(TERRACOTTA, opacity=82),
            ]),
            shape_group("CanvasPlate", [
                shape_rect("Plate", 616, 336, r=18, cx=320, cy=180),
                shape_stroke(HAIRLINE, 1.5),
                shape_fill(FOLIO),
            ]),
        ],
    ))

    return make_animation("state_monad_threading", 640, 360, op, layers)


# ============================================================================
# 8. functor_fusion_pipeline.json (640x360, 240 frames / 4s loop)
# Visual comparison of two-pass (fmap f . fmap g) allocating an intermediate
# list box collapsing smoothly into a single fused pass fmap (f . g) with
# zero intermediate allocation.
# ============================================================================
def build_functor_fusion_pipeline() -> Dict[str, Any]:
    op = 240
    layers: List[Dict[str, Any]] = []
    ind = 1

    top_y = 104.0
    bot_y = 258.0
    in_x = 114.0
    g_top_x = 228.0
    mid_x = 340.0
    f_top_x = 452.0
    out_x = 556.0

    # --- TOP LANE (Two-Pass fmap f . fmap g) ---
    # Allocation warning halo pulsing around the intermediate list box
    alloc_halo_scale = anim_vec2([
        (0, (84, 84), "hold"),
        (54, (84, 84), EASE_OUT),
        (92, (128, 128), None),
    ])
    alloc_halo_op = anim_scalar([
        (0, 0, "hold"),
        (54, 0, "hold"),
        (58, 76, EASE_OUT),
        (94, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Intermediate Allocation Warning Halo", op=op,
        ks=make_transform(p=(mid_x, top_y), s=alloc_halo_scale, o=alloc_halo_op),
        shapes=[
            shape_group("AllocHalo", [
                shape_rect("Halo", 92, 56, r=16),
                shape_stroke(TERRACOTTA, 2.4, dashes=(5, 4)),
            ]),
        ],
    ))
    ind += 1

    # Top Lane 3 Traveling Elements: Input -> g -> Intermediate Box -> f -> Output
    offsets = [-20.0, 0.0, 20.0]
    for i, dx in enumerate(offsets):
        stagger = i * 6
        tok_pos = anim_vec2([
            (0, (in_x + dx, top_y), "hold"),
            (10 + stagger, (in_x + dx, top_y), EASE_SMOOTH),
            (32 + stagger, (g_top_x, top_y), EASE_SMOOTH),
            (54 + stagger, (mid_x + dx, top_y), "hold"),
            (74 + stagger, (mid_x + dx, top_y), EASE_SMOOTH),
            (96 + stagger, (f_top_x, top_y), EASE_SMOOTH),
            (118 + stagger, (out_x + dx, top_y), "hold"),
            (220, (out_x + dx, top_y), EASE_SMOOTH),
            (238, (in_x + dx, top_y), None),
        ])
        tok_col = anim_color([
            (0, CHARCOAL, "hold"),
            (28 + stagger, CHARCOAL, EASE_SMOOTH),
            (38 + stagger, PINE, "hold"),
            (92 + stagger, PINE, EASE_SMOOTH),
            (102 + stagger, TERRACOTTA, "hold"),
            (220, TERRACOTTA, EASE_SMOOTH),
            (238, CHARCOAL, None),
        ])
        layers.append(make_shape_layer(
            ind=ind, name=f"TwoPass Token {i+1}", op=op,
            ks=make_transform(p=tok_pos),
            shapes=[
                shape_group(f"TopTok{i+1}", [
                    shape_ellipse("Dot", 13),
                    shape_stroke(FOLIO, 1.8),
                    shape_fill(tok_col),
                ]),
            ],
        ))
        ind += 1

    # Top Lane Intermediate Allocated List Box (fills in on pass 1)
    mid_box_scale = anim_vec2([
        (0, (94, 94), "hold"),
        (50, (94, 94), EASE_OVERSHOOT),
        (66, (108, 108), EASE_SMOOTH),
        (82, (100, 100), "hold"),
        (220, (100, 100), EASE_SMOOTH),
        (236, (94, 94), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="TwoPass Intermediate List Box", op=op,
        ks=make_transform(p=(mid_x, top_y), s=mid_box_scale),
        shapes=[
            shape_group("MidListBox", [
                shape_rect("MidBox", 84, 48, r=14),
                shape_stroke(TERRACOTTA, 2.5, dashes=(5, 4)),
                shape_fill(TERRACOTTA_TINT, opacity=85),
            ]),
        ],
    ))
    ind += 1

    # Top Lane g & f Transform Nodes + Input/Output Boxes
    layers.append(make_shape_layer(
        ind=ind, name="TwoPass Static Boxes", op=op,
        shapes=[
            shape_group("TopGDiamond", [
                shape_rect("GDia", 14, 14, r=3),
                shape_fill(PINE),
            ], tr=shape_transform(p=(g_top_x, top_y), r=45)),
            shape_group("TopGCard", [
                shape_rect("GCard", 48, 44, r=12, cx=g_top_x, cy=top_y),
                shape_stroke(PINE, 2.2),
                shape_fill(PINE_TINT, opacity=80),
            ]),
            shape_group("TopFDiamond", [
                shape_rect("FDia", 14, 14, r=3),
                shape_fill(TERRACOTTA),
            ], tr=shape_transform(p=(f_top_x, top_y), r=45)),
            shape_group("TopFCard", [
                shape_rect("FCard", 48, 44, r=12, cx=f_top_x, cy=top_y),
                shape_stroke(TERRACOTTA, 2.2),
                shape_fill(TERRACOTTA_TINT, opacity=80),
            ]),
            shape_group("TopInputBox", [
                shape_rect("InBox", 76, 46, r=14, cx=in_x, cy=top_y),
                shape_stroke(CHARCOAL, 2.0),
                shape_fill(FOLIO),
            ]),
            shape_group("TopOutputBox", [
                shape_rect("OutBox", 76, 46, r=14, cx=out_x, cy=top_y),
                shape_stroke(GRAPHITE, 2.0),
                shape_fill(LINEN, opacity=70),
            ]),
        ],
    ))
    ind += 1

    # Top Lane Two-Pass Trim Arrows
    top_arrows = [
        (in_x + 40, g_top_x - 27, 10, 34, PINE),
        (g_top_x + 27, mid_x - 45, 34, 58, PINE),
        (mid_x + 45, f_top_x - 27, 74, 98, TERRACOTTA),
        (f_top_x + 27, out_x - 40, 98, 122, TERRACOTTA),
    ]
    top_arrow_groups = []
    for i, (ax1, ax2, t1, t2, col) in enumerate(top_arrows):
        a_trim = anim_scalar([
            (0, 0, "hold"),
            (t1, 0, EASE_SNAPPY),
            (t2, 100, "hold"),
            (220, 100, EASE_SMOOTH),
            (236, 0, None),
        ])
        top_arrow_groups.append(shape_group(f"TopArrow{i+1}", [
            shape_path(f"Line{i+1}", [(ax1, top_y), (ax2, top_y)]),
            make_arrow_head_path(ax2, top_y, 0.0, size=6.5),
            shape_trim(start=0, end=a_trim),
            shape_stroke(col, 2.3, lc=2, lj=2),
        ]))
    layers.append(make_shape_layer(
        ind=ind, name="TwoPass Arrows", op=op,
        shapes=top_arrow_groups,
    ))
    ind += 1

    # --- BOTTOM LANE (Fused Single-Pass fmap (f . g)) ---
    # Celebratory Sage Verified Halo at Fused Output Box
    fused_out_halo_scale = anim_vec2([
        (0, (80, 80), "hold"),
        (184, (80, 80), EASE_OUT),
        (220, (130, 130), None),
    ])
    fused_out_halo_op = anim_scalar([
        (0, 0, "hold"),
        (184, 0, "hold"),
        (188, 72, EASE_OUT),
        (222, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Fused Output Verified Halo", op=op,
        ks=make_transform(p=(out_x, bot_y), s=fused_out_halo_scale, o=fused_out_halo_op),
        shapes=[
            shape_group("FusedOutHalo", [
                shape_rect("Halo", 84, 52, r=16),
                shape_stroke(SAGE, 2.5),
            ]),
        ],
    ))
    ind += 1

    # Bottom Lane 3 Traveling Elements: ONE swift direct pass Input -> (f . g) -> Output!
    for i, dx in enumerate(offsets):
        stagger = i * 6
        ftok_pos = anim_vec2([
            (0, (in_x + dx, bot_y), "hold"),
            (136 + stagger, (in_x + dx, bot_y), EASE_SNAPPY),
            (162 + stagger, (mid_x, bot_y), EASE_SNAPPY),
            (186 + stagger, (out_x + dx, bot_y), "hold"),
            (220, (out_x + dx, bot_y), EASE_SMOOTH),
            (238, (in_x + dx, bot_y), None),
        ])
        ftok_col = anim_color([
            (0, CHARCOAL, "hold"),
            (154 + stagger, CHARCOAL, EASE_SMOOTH),
            (168 + stagger, SAGE, "hold"),
            (220, SAGE, EASE_SMOOTH),
            (238, CHARCOAL, None),
        ])
        layers.append(make_shape_layer(
            ind=ind, name=f"Fused Token {i+1}", op=op,
            ks=make_transform(p=ftok_pos),
            shapes=[
                shape_group(f"BotTok{i+1}", [
                    shape_ellipse("Dot", 13),
                    shape_stroke(FOLIO, 1.8),
                    shape_fill(ftok_col),
                ]),
            ],
        ))
        ind += 1

    # Fusion Ripple Halo when g and f lock into (f . g) at center (mid_x, bot_y)
    fuse_halo_scale = anim_vec2([
        (0, (76, 76), "hold"),
        (114, (76, 76), EASE_OUT),
        (150, (132, 132), None),
    ])
    fuse_halo_op = anim_scalar([
        (0, 0, "hold"),
        (114, 0, "hold"),
        (118, 70, EASE_OUT),
        (152, 0, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Fusion Lock Halo", op=op,
        ks=make_transform(p=(mid_x, bot_y), s=fuse_halo_scale, o=fuse_halo_op),
        shapes=[
            shape_group("FuseHalo", [
                shape_rect("Halo", 116, 58, r=29),
                shape_stroke(SAGE, 2.4),
            ]),
        ],
    ))
    ind += 1

    # Unified Fused Capsule (f . g) morphing in as g & f merge (frames 112..130)
    fused_cap_op = anim_scalar([
        (0, 0, "hold"),
        (110, 0, EASE_SMOOTH),
        (124, 100, "hold"),
        (220, 100, EASE_SMOOTH),
        (236, 0, None),
    ])
    fused_cap_scale = anim_vec2([
        (0, (84, 84), "hold"),
        (110, (84, 84), EASE_OVERSHOOT),
        (128, (105, 105), EASE_SMOOTH),
        (140, (100, 100), None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Fused Capsule (f . g)", op=op,
        ks=make_transform(p=(mid_x, bot_y), s=fused_cap_scale, o=fused_cap_op),
        shapes=[
            shape_group("FusedGDiamond", [
                shape_rect("GDia", 14, 14, r=3),
                shape_fill(PINE),
            ], tr=shape_transform(p=(-24, 0), r=45)),
            shape_group("CompositionDot", [
                shape_ellipse("Dot", 7),
                shape_fill(SAGE),
            ]),
            shape_group("FusedFDiamond", [
                shape_rect("FDia", 14, 14, r=3),
                shape_fill(TERRACOTTA),
            ], tr=shape_transform(p=(24, 0), r=45)),
            shape_group("FusedPill", [
                shape_rect("Pill", 106, 50, r=25),
                shape_stroke(SAGE, 2.8),
                shape_fill(SAGE_TINT, opacity=90),
            ]),
        ],
    ))
    ind += 1

    # Sliding pre-fusion g and f halves gliding inward to collapse the ghost box!
    pre_g_pos = anim_vec2([
        (0, (246, bot_y), "hold"),
        (84, (246, bot_y), EASE_SMOOTH),
        (118, (mid_x - 24, bot_y), "hold"),
        (224, (mid_x - 24, bot_y), EASE_SMOOTH),
        (238, (246, bot_y), None),
    ])
    pre_f_pos = anim_vec2([
        (0, (434, bot_y), "hold"),
        (84, (434, bot_y), EASE_SMOOTH),
        (118, (mid_x + 24, bot_y), "hold"),
        (224, (mid_x + 24, bot_y), EASE_SMOOTH),
        (238, (434, bot_y), None),
    ])
    pre_gf_op = anim_scalar([
        (0, 100, "hold"),
        (110, 100, EASE_SMOOTH),
        (122, 0, "hold"),
        (224, 0, EASE_SMOOTH),
        (238, 100, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Pre-Fusion g Node", op=op,
        ks=make_transform(p=pre_g_pos, o=pre_gf_op),
        shapes=[
            shape_group("PreGDia", [
                shape_rect("Dia", 14, 14, r=3),
                shape_fill(PINE),
            ], tr=shape_transform(r=45)),
            shape_group("PreGBox", [
                shape_rect("Box", 48, 44, r=12),
                shape_stroke(PINE, 2.2),
                shape_fill(PINE_TINT, opacity=82),
            ]),
        ],
    ))
    ind += 1

    layers.append(make_shape_layer(
        ind=ind, name="Pre-Fusion f Node", op=op,
        ks=make_transform(p=pre_f_pos, o=pre_gf_op),
        shapes=[
            shape_group("PreFDia", [
                shape_rect("Dia", 14, 14, r=3),
                shape_fill(TERRACOTTA),
            ], tr=shape_transform(r=45)),
            shape_group("PreFBox", [
                shape_rect("Box", 48, 44, r=12),
                shape_stroke(TERRACOTTA, 2.2),
                shape_fill(TERRACOTTA_TINT, opacity=82),
            ]),
        ],
    ))
    ind += 1

    # Ghost Intermediate Box that collapses & disappears (zero allocation!)
    ghost_scale = anim_vec2([
        (0, (100, 100), "hold"),
        (84, (100, 100), EASE_SNAPPY),
        (114, (10, 10), "hold"),
        (224, (10, 10), EASE_SMOOTH),
        (238, (100, 100), None),
    ])
    ghost_op = anim_scalar([
        (0, 58, "hold"),
        (84, 58, EASE_SMOOTH),
        (110, 0, "hold"),
        (224, 0, EASE_SMOOTH),
        (238, 58, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Eliminated Ghost Intermediate Box", op=op,
        ks=make_transform(p=(mid_x, bot_y), s=ghost_scale, o=ghost_op),
        shapes=[
            shape_group("GhostBox", [
                shape_rect("Box", 76, 44, r=13),
                shape_stroke(GRAPHITE, 1.8, dashes=(4, 4)),
                shape_fill(LINEN, opacity=50),
            ]),
        ],
    ))
    ind += 1

    # Single-Pass Pipeline Trim Arrows (Input -> Fused Capsule -> Sage Output)
    bot_arrows = [
        (in_x + 40, mid_x - 58, 134, 160, PINE),
        (mid_x + 58, out_x - 40, 160, 188, SAGE),
    ]
    bot_arrow_groups = []
    for i, (ax1, ax2, t1, t2, col) in enumerate(bot_arrows):
        ba_trim = anim_scalar([
            (0, 0, "hold"),
            (t1, 0, EASE_SNAPPY),
            (t2, 100, "hold"),
            (220, 100, EASE_SMOOTH),
            (236, 0, None),
        ])
        bot_arrow_groups.append(shape_group(f"BotArrow{i+1}", [
            shape_path(f"Line{i+1}", [(ax1, bot_y), (ax2, bot_y)]),
            make_arrow_head_path(ax2, bot_y, 0.0, size=7.2),
            shape_trim(start=0, end=ba_trim),
            shape_stroke(col, 2.6, lc=2, lj=2),
        ]))
    layers.append(make_shape_layer(
        ind=ind, name="Fused Pass Arrows", op=op,
        shapes=bot_arrow_groups,
    ))
    ind += 1

    # Bottom Lane Input & Sage Verified Output Boxes
    bot_out_stroke = anim_color([
        (0, HAIRLINE, "hold"),
        (178, HAIRLINE, EASE_SMOOTH),
        (192, SAGE, "hold"),
        (220, SAGE, EASE_SMOOTH),
        (236, HAIRLINE, None),
    ])
    bot_out_fill = anim_color([
        (0, LINEN, "hold"),
        (178, LINEN, EASE_SMOOTH),
        (192, SAGE_TINT, "hold"),
        (220, SAGE_TINT, EASE_SMOOTH),
        (236, LINEN, None),
    ])
    layers.append(make_shape_layer(
        ind=ind, name="Fused Lane Endpoints", op=op,
        shapes=[
            shape_group("BotInputBox", [
                shape_rect("InBox", 76, 46, r=14, cx=in_x, cy=bot_y),
                shape_stroke(PINE, 2.0),
                shape_fill(PINE_TINT, opacity=65),
            ]),
            shape_group("BotOutputBox", [
                shape_rect("OutBox", 76, 46, r=14, cx=out_x, cy=bot_y),
                shape_stroke(bot_out_stroke, 2.4),
                shape_fill(bot_out_fill, opacity=85),
            ]),
        ],
    ))
    ind += 1

    # --- Bottom Layer: Editorial Plate Backdrop & Comparison Rails ---
    layers.append(make_shape_layer(
        ind=ind, name="Editorial Plate Backdrop", op=op,
        shapes=[
            shape_group("TopRail", [
                shape_path("Rail1", [(in_x, top_y), (out_x, top_y)]),
                shape_stroke(HAIRLINE, 1.5),
            ]),
            shape_group("BotRail", [
                shape_path("Rail2", [(in_x, bot_y), (out_x, bot_y)]),
                shape_stroke(HAIRLINE, 1.5),
            ]),
            shape_group("CenterDivider", [
                shape_path("Divider", [(44, 180), (596, 180)]),
                shape_stroke(HAIRLINE, 1.4, dashes=(6, 5)),
            ]),
            shape_group("TopLaneTag", [
                shape_rect("TagTop", 10, 34, r=5, cx=48, cy=top_y),
                shape_fill(TERRACOTTA, opacity=82),
            ]),
            shape_group("BotLaneTag", [
                shape_rect("TagBot", 10, 34, r=5, cx=48, cy=bot_y),
                shape_fill(SAGE, opacity=88),
            ]),
            shape_group("CanvasPlate", [
                shape_rect("Plate", 616, 336, r=18, cx=320, cy=180),
                shape_stroke(HAIRLINE, 1.5),
                shape_fill(FOLIO),
            ]),
        ],
    ))

    return make_animation("functor_fusion_pipeline", 640, 360, op, layers)


# ============================================================================
# Main Generator
# ============================================================================
def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    # Ensure removed spinning entry icon JSON is cleaned up
    stale_masthead = OUTPUT_DIR / "lambda_masthead_pulse.json"
    if stale_masthead.exists():
        stale_masthead.unlink()

    builders = [
        ("fold_reduction_flow.json", build_fold_reduction_flow),
        ("functor_applicative_monad.json", build_functor_applicative_monad),
        ("lazy_thunk_sharing.json", build_lazy_thunk_sharing),
        ("zipper_tree_focus.json", build_zipper_tree_focus),
        ("typeclass_constellation.json", build_typeclass_constellation),
        ("chapter_complete_seal.json", build_chapter_complete_seal),
        ("state_monad_threading.json", build_state_monad_threading),
        ("functor_fusion_pipeline.json", build_functor_fusion_pipeline),
    ]

    for filename, builder in builders:
        data = builder()
        out_path = OUTPUT_DIR / filename
        with out_path.open("w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
        size_kb = out_path.stat().st_size / 1024.0
        print(f"Generated {filename:34s} | {data['w']}x{data['h']} | {data['op']:3d}f @ {data['fr']}fps | {len(data['layers']):2d} layers | {size_kb:.1f} KB")


if __name__ == "__main__":
    main()

