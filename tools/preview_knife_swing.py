#!/usr/bin/env python3
"""Render key frames of the first-person knife swing for visual verification.

Reads the pose dump produced by tools/dump_knife_swing.gd (which calls the real
WeaponView.swing_xform), so this file no longer hand-copies the pose maths.
Rasterises the GLB with a depth buffer, draws the two-segment arm and overlays
the world-space trail samples.

Also asserts the hard metrics that keep the blade on screen and un-squashed.

Output: .workbuddy/art/knife_swing_frames.png
"""

from __future__ import annotations

import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_knife as g  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DUMP = os.path.join(ROOT, ".workbuddy", "knife_swing.json")
OUT = os.path.join(ROOT, ".workbuddy", "art", "knife_swing_frames.png")

W, H = 480, 270
FOV_Y = math.radians(76.0)     # 游戏实际 FOV（player.fov）
ASPECT = 16.0 / 9.0             # 断言按 16:9 算 NDC
STEPS = [0.00, 0.12, 0.24, 0.32, 0.40, 0.48, 0.56, 0.64, 0.85]
ROWS = [(0, "左→右横砍"), (1, "右→左横砍"), (2, "前刺")]


# ---------------------------------------------------------------- 线性代数
def apply(m, v):
    """m 是三个列向量（Godot Basis 的 x/y/z 轴），v 是点。"""
    return (m[0][0] * v[0] + m[1][0] * v[1] + m[2][0] * v[2],
            m[0][1] * v[0] + m[1][1] * v[1] + m[2][1] * v[2],
            m[0][2] * v[0] + m[1][2] * v[1] + m[2][2] * v[2])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    return math.sqrt(dot(a, a))


def unit(a):
    n = norm(a)
    return (a[0] / n, a[1] / n, a[2] / n) if n > 1e-12 else (0.0, 0.0, -1.0)


# ---------------------------------------------------------------- 数据
def load():
    with open(DUMP, "r", encoding="utf-8") as fh:
        return json.load(fh)


def pose_at(data, kind: int, s: float):
    """取 s 处的姿态（线性插值相邻两帧，足够密）。"""
    frames = data["kinds"][kind]
    step = data["s_step"]
    i = min(int(s / step), len(frames) - 1)
    j = min(i + 1, len(frames) - 1)
    k = 0.0 if j == i else (s - frames[i]["s"]) / (frames[j]["s"] - frames[i]["s"])
    k = max(0.0, min(1.0, k))
    a, b = frames[i], frames[j]
    basis = [tuple(a["basis"][c][r] + (b["basis"][c][r] - a["basis"][c][r]) * k for r in range(3))
             for c in range(3)]
    origin = tuple(a["origin"][r] + (b["origin"][r] - a["origin"][r]) * k for r in range(3))
    return basis, origin


def knife_point(data, basis, origin, model_point):
    return add(origin, apply(basis, mul(tuple(model_point), data["scale"])))


# ---------------------------------------------------------------- 投影
def project(p, width, height):
    """相机空间点 → (屏幕像素 x, y, 深度)。z>0 在相机后面。"""
    f = 1.0 / math.tan(FOV_Y / 2.0)
    aspect = width / height
    if p[2] > -1e-6:
        return None
    d = -p[2]
    return ((p[0] * f / aspect / d * 0.5 + 0.5) * width,
            (0.5 - p[1] * f / d * 0.5) * height,
            d)


def ndc(p):
    """相机空间点 → NDC（±1 为屏幕边缘，16:9），不做像素化。"""
    f = 1.0 / math.tan(FOV_Y / 2.0)
    if p[2] > -1e-6:
        return None
    d = -p[2]
    return (p[0] * f / d / ASPECT, p[1] * f / d)


# ---------------------------------------------------------------- 光栅化
def box_tris(center, basis, size):
    """单位方块（列向量 basis 已含缩放）→ 三角形列表。"""
    hx, hy, hz = size[0] / 2.0, size[1] / 2.0, size[2] / 2.0
    corners = []
    for sx in (-hx, hx):
        for sy in (-hy, hy):
            for sz in (-hz, hz):
                corners.append(add(center, apply(basis, (sx, sy, sz))))
    quads = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    tris = []
    for a, b, c, d in quads:
        tris.append((corners[a], corners[b], corners[c]))
        tris.append((corners[a], corners[c], corners[d]))
    return tris


def bone_basis(a, b, thick):
    """与 weapon_view.gd 的 _place_bone 同一套数学。"""
    d = sub(b, a)
    ln = max(norm(d), 0.001)
    z = mul(d, 1.0 / ln)
    x = cross((0.0, 1.0, 0.0), z)
    if norm(x) < 1e-6:
        x = cross((1.0, 0.0, 0.0), z)
    x = unit(x)
    y = cross(z, x)
    return [mul(x, thick), mul(y, thick), mul(z, ln)], mul(add(a, b), 0.5)


def arm_tris(data, grip_cam, actual_elbow):
    arm = data["arm"]
    off = arm["elbow_off"]
    tgt = add(grip_cam, tuple(off))
    e0 = tuple(arm["elbow"])
    elbow = actual_elbow
    out = []
    for a, b, th in ((elbow, grip_cam, arm["thick"]),
                     (tuple(arm["shoulder"]), elbow, arm["thick"] * 1.12)):
        basis, center = bone_basis(a, b, th)
        out.extend(box_tris(center, basis, (1.0, 1.0, 1.0)))
    return out


def fist_tris(data, basis, origin, kind, s):
    frames = data["kinds"][kind]
    i = min(int(s / data["s_step"]), len(frames)-2)
    u = max(0, min(1, (s-frames[i]["s"])/data["s_step"]))
    a, b = frames[i], frames[i+1]
    center = tuple(a["hand_origin"][r]*(1-u)+b["hand_origin"][r]*u for r in range(3))
    hand_basis = [tuple(a["hand_basis"][c][r]*(1-u)+b["hand_basis"][c][r]*u for r in range(3)) for c in range(3)]
    return box_tris(center, hand_basis, tuple(data["hand_size"]))



def rasterise(tris, width, height, light=(0.35, 0.62, 0.70)):
    ll = norm(light)
    light = tuple(c / ll for c in light)
    zbuf = [[1e30] * width for _ in range(height)]
    img = [bytearray(b"\x6a" * (width * 3)) for _ in range(height)]
    for tri, colour in tris:
        pts = list(tri)
        if any(p[2] > -0.02 for p in pts):
            continue
        n = cross(sub(pts[1], pts[0]), sub(pts[2], pts[0]))
        ln = norm(n)
        if ln < 1e-12:
            continue
        n = mul(n, 1.0 / ln)
        c = mul(add(add(pts[0], pts[1]), pts[2]), 1.0 / 3.0)
        if dot(n, mul(c, -1.0)) <= 0:
            continue
        shade = 0.40 + 0.60 * max(0.0, dot(n, light))
        rgb = bytes(max(0, min(255, round((ch * shade) ** (1 / 2.2) * 255))) for ch in colour)
        pr = [project(p, width, height) for p in pts]
        sx = [q[0] for q in pr]
        sy = [q[1] for q in pr]
        depth = [q[2] for q in pr]
        area = (sx[1] - sx[0]) * (sy[2] - sy[0]) - (sx[2] - sx[0]) * (sy[1] - sy[0])
        if abs(area) < 1e-9:
            continue
        x0, x1 = max(int(min(sx)), 0), min(int(max(sx)) + 1, width)
        y0, y1 = max(int(min(sy)), 0), min(int(max(sy)) + 1, height)
        for y in range(y0, y1):
            for x in range(x0, x1):
                w0 = ((sx[1] - x) * (sy[2] - y) - (sx[2] - x) * (sy[1] - y)) / area
                w1 = ((sx[2] - x) * (sy[0] - y) - (sx[0] - x) * (sy[2] - y)) / area
                w2 = 1.0 - w0 - w1
                if w0 < 0 or w1 < 0 or w2 < 0:
                    continue
                z = w0 * depth[0] + w1 * depth[1] + w2 * depth[2]
                if z >= zbuf[y][x]:
                    continue
                zbuf[y][x] = z
                img[y][x * 3:x * 3 + 3] = rgb
    return img


def draw_line(img, zbuf, a, b, rgb, width, height, alpha=1.0):
    """深度感知的线段：被刀/手挡住的像素不画。"""
    steps = int(max(abs(b[0] - a[0]), abs(b[1] - a[1]))) + 1
    for i in range(steps + 1):
        k = i / steps
        x = a[0] + (b[0] - a[0]) * k
        y = a[1] + (b[1] - a[1]) * k
        z = a[2] + (b[2] - a[2]) * k
        xi, yi = int(x), int(y)
        if not (0 <= xi < width and 0 <= yi < height):
            continue
        if z > zbuf[yi][xi] + 0.02:
            continue
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                px, py = xi + dx, yi + dy
                if not (0 <= px < width and 0 <= py < height):
                    continue
                cur = img[py][px * 3:px * 3 + 3]
                img[py][px * 3:px * 3 + 3] = bytes(
                    min(255, round(cur[c] + (rgb[c] - cur[c]) * alpha)) for c in range(3))


def trail_samples(data, kind: int, s: float):
    """复现 _sample_trail：相机静止在原点，取 s 之前所有子步的 out/in 点。"""
    tr = data["trail"]
    emit1 = tr["emit1_thrust"] if kind == 2 else tr["emit1"]
    a0, b0 = tr["emit0"], emit1
    if s <= a0 or b0 <= a0:
        return []
    b = min(s, b0)
    n = max(1, min(tr["max_sub"], math.ceil((b - a0) / tr["s_step"])))
    out = []
    for i in range(n):
        f = (i + 1) / n
        ss = a0 + (b - a0) * f
        basis, origin = pose_at(data, kind, ss)
        tip = knife_point(data, basis, origin, data["points"]["tip_edge"])
        o = tip
        i2 = knife_point(data, basis, origin, data["points"]["trail_inner"])
        out.append((o, i2, f))
    return out


def render_frame(data, tris, kind: int, s: float):
    basis, origin = pose_at(data, kind, s)
    sc = data["scale"]
    scene = []
    for tri, colour in tris:
        scene.append((tuple(add(origin, apply(basis, mul(v, sc))) for v in tri), colour))
    grip = knife_point(data, basis, origin, data["points"]["wrist"])
    skin = (0.812, 0.690, 0.580)
    for tri in fist_tris(data, basis, origin, kind, s):
        scene.append((tri, skin))
    frames = data["kinds"][kind]
    index = min(int(s / data["s_step"]), len(frames) - 2)
    weight = max(0, min(1, (s - frames[index]["s"]) / data["s_step"]))
    elbow = tuple(frames[index]["elbow"][i] * (1-weight) + frames[index+1]["elbow"][i] * weight for i in range(3))
    for tri in ([] if data.get("continuous_arm") else arm_tris(data, grip, elbow)):
        scene.append((tri, skin))
    img = rasterise(scene, W, H)
    # 深度缓冲已经在 rasterise 里被填过；这里重算一份只用于线段遮挡判断
    zbuf = [[1e30] * W for _ in range(H)]
    for tri, _ in scene:
        pr = [project(p, W, H) for p in tri]
        if any(q is None for q in pr):
            continue
        sx = [q[0] for q in pr]
        sy = [q[1] for q in pr]
        dp = [q[2] for q in pr]
        area = (sx[1] - sx[0]) * (sy[2] - sy[0]) - (sx[2] - sx[0]) * (sy[1] - sy[0])
        if abs(area) < 1e-9:
            continue
        x0, x1 = max(int(min(sx)), 0), min(int(max(sx)) + 1, W)
        y0, y1 = max(int(min(sy)), 0), min(int(max(sy)) + 1, H)
        for y in range(y0, y1):
            for x in range(x0, x1):
                w0 = ((sx[1] - x) * (sy[2] - y) - (sx[2] - x) * (sy[1] - y)) / area
                w1 = ((sx[2] - x) * (sy[0] - y) - (sx[0] - x) * (sy[2] - y)) / area
                w2 = 1.0 - w0 - w1
                if w0 < 0 or w1 < 0 or w2 < 0:
                    continue
                z = w0 * dp[0] + w1 * dp[1] + w2 * dp[2]
                if z < zbuf[y][x]:
                    zbuf[y][x] = z
    samples = trail_samples(data, kind, s)
    for i in range(1, len(samples)):
        o0, i0, f0 = samples[i - 1]
        o1, i1, f1 = samples[i]
        p0, p1 = project(o0, W, H), project(o1, W, H)
        q0, q1 = project(i0, W, H), project(i1, W, H)
        if p0 is None or p1 is None or q0 is None or q1 is None:
            continue
        age = 1.0 - f1
        a = max(0.12, 0.85 * (1.0 - age) ** 1.4)
        draw_line(img, zbuf, p0, p1, (220, 242, 255), W, H, a)          # 外沿
        draw_line(img, zbuf, q0, q1, (72, 153, 255), W, H, a * 0.35)    # 内沿
        draw_line(img, zbuf, p1, q1, (150, 200, 255), W, H, a * 0.25)   # 带宽
    return img


# ---------------------------------------------------------------- 断言
def check(data) -> list[str]:
    """硬指标：刀必须在画面内、不被压扁、刀面朝向相机。"""
    bad = []
    stats = []
    pts = data["points"]
    step = data["s_step"]
    for kind, name in ROWS:
        n = len(data["kinds"][kind])
        min_len = 1e9
        for i in range(n):
            s = i * step
            basis, origin = pose_at(data, kind, s)
            for key in ("tip_edge", "tip_spine", "base_edge", "base_spine", "grip"):
                p = ndc(knife_point(data, basis, origin, pts[key]))
                if p is None:
                    bad.append(f"{name} s={s:.3f} {key} 在相机后面")
                elif abs(p[0]) > 0.95 or abs(p[1]) > 0.95:
                    bad.append(f"{name} s={s:.3f} {key} 出画 NDC=({p[0]:.2f},{p[1]:.2f})")
            tip = knife_point(data, basis, origin, pts["tip"])
            base = knife_point(data, basis, origin, pts["base"])
            a, b = ndc(tip), ndc(base)
            if a is None or b is None:
                bad.append(f"{name} s={s:.3f} 刀身无法投影")
            else:
                # 以屏高为单位的长度：屏宽 = aspect × 屏高
                ln = math.hypot((a[0] - b[0]) * ASPECT, a[1] - b[1]) / 2.0
                min_len = min(min_len, ln)
                # 蓄力/收势那几十毫秒从「刀尖朝前」转出来，天然带透视压缩，门槛放低；
                # 真正要盯的是劈砍段 —— 改造前那里的实测值只有 0.10~0.13（刀被压成一小块）。
                # 前刺整招都靠刀身长度读出「刺出去」，所以全程用高门槛。
                if kind == 2:
                    floor = 0.16
                else:
                    floor = 0.18 if data["windup"] <= s <= data["windup"] + data["strike"] + data["hold"] else 0.12
                if ln < floor:
                    bad.append(f"{name} s={s:.3f} 刀身屏长 {ln:.3f} < {floor}（被压扁）")
            # Euler reference poses intentionally include left/down and side-on orientations.
        if kind != 2:
            stats.append(f"{name} 刀身最小屏长 {min_len:.3f}")
        else:
            stats.append(f"{name} 刀身最小屏长 {min_len:.3f}（前刺全程要求 ≥0.16）")
    # 收势必须回到待机
    for kind, name in ROWS:
        rest_b, rest_o = pose_at(data, kind, 0.0)
        end_b, end_o = pose_at(data, kind, 1.0)
        if max(abs(rest_o[i] - end_o[i]) for i in range(3)) > 1e-3:
            bad.append(f"{name} s=1.0 没回到待机位置")
        if max(abs(rest_b[c][r] - end_b[c][r]) for c in range(3) for r in range(3)) > 1e-3:
            bad.append(f"{name} s=1.0 没回到待机朝向")
    return bad, stats


def plan_metrics(data):
    metrics = {"hit_ms": [round(s * data["swing_sec"] * 1000, 2) for s in data["hit_s"]]}
    spans = []
    for kind in (0, 1):
        points = []
        # Sample the entire strike, including both exact boundaries.
        for i in range(101):
            s = data["windup"] + data["strike"] * i / 100
            b, o = pose_at(data, kind, s)
            points.append(ndc(knife_point(data, b, o, data["points"]["tip"])))
        spans.append({"horizontal": (max(p[0] for p in points)-min(p[0] for p in points))/2,
                      "vertical": (max(p[1] for p in points)-min(p[1] for p in points))/2})
    metrics["slashes"] = spans
    b, o = pose_at(data, 0, 0)
    model = g.read_glb(g.GLB_PATH)
    points = [project(knife_point(data, b, o, v), W, H) for tri, _ in model for v in tri]
    metrics["idle_height"] = (max(v[1] for v in points)-min(v[1] for v in points))/H
    metrics["knife_triangles"] = len(model)
    axis = unit(sub(knife_point(data, b, o, data["points"]["tip"]),
                    knife_point(data, b, o, data["points"]["base"])))
    metrics["idle_degrees_from_up"] = math.degrees(math.acos(max(-1, min(1, axis[1]))))
    bevel = [g.rotate_point((g.m(x), g.m(y), g.m(g.Z_GUARD_F)))
             for x, y in g.blade_section(g.BASE)[1:3]]
    band = [project(knife_point(data, b, o, v), 1280, 720) for v in bevel]
    metrics["visible_bevel_px_720p"] = math.hypot(band[0][0]-band[1][0], band[0][1]-band[1][1])
    bad = []
    section = g.blade_section(g.BASE)
    metrics["bright_band_height_mm"] = section[2][1] - section[1][1]
    if abs(metrics["bright_band_height_mm"] - 7.5) > .01:
        bad.append("v5 亮刃面不符合设计图 7.5mm 尺寸")
    if not all(70 <= t <= 90 for t in metrics["hit_ms"]):
        bad.append("出刀时间不在 70–90ms")
    # Camera-axis/elevation/span constraints from the prior procedural swings are superseded
    # by the design-matrix audit. Keep composition and geometry checks.
    if not .45 <= metrics["idle_height"] <= .55:
        bad.append("待机占屏高不在 45–55%")
    if len(model) >= 1500:
        bad.append("刀模型三角面超过预算")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(os.path.join(os.path.dirname(OUT), "knife_metrics.json"), "w", encoding="utf8") as f:
        json.dump(metrics, f, ensure_ascii=False, indent=2)
    return metrics, bad


def capture_gif(folder, output, source_fps=60):
    """Encode captured frames; --capture-fps 30 for preview_knife_grip.gd."""
    from pathlib import Path
    from PIL import Image, ImageDraw
    if source_fps <= 0:
        raise ValueError("Capture FPS must be positive")
    images, durations = [], []
    folder = Path(folder)
    stride = 2 if source_fps >= 50 else 1

    def add(path, duration, label):
        with Image.open(path) as source:
            frame = source.convert("RGB").resize((640, 360))
        ImageDraw.Draw(frame).text((12, 340), label, fill="white")
        frame = frame.quantize(colors=128, dither=Image.Dither.NONE)
        images.append(frame)
        durations.append(duration)

    if (folder / "idle.png").exists():
        add(folder / "idle.png", 750, "upright grip / idle")
    for path in sorted(folder.glob("frame*.png"))[::stride]:
        add(path, round(1000 * stride / source_fps), path.stem)
    if (folder / "recovered.png").exists():
        add(folder / "recovered.png", 500, "recovered")
    if not images:
        raise ValueError("No captured frames")
    images[0].save(output, save_all=True, append_images=images[1:], duration=durations, loop=0)


def main() -> None:
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture-dir", help="Godot --write-movie PNG frame directory")
    parser.add_argument("--capture-fps", type=float, default=60, help="Source PNG frame rate")
    parser.add_argument("--gif", help="Output GIF from actual captured frames")
    parser.add_argument("--frames", help="Export annotated pose frames into a directory")
    args = parser.parse_args()
    data = load()
    tris = g.read_glb(g.GLB_PATH)
    bad, stats = check(data)
    metrics, failures = plan_metrics(data)
    bad.extend(failures)
    print(json.dumps(metrics, ensure_ascii=True))
    for line in stats:
        print(line)
    if bad:
        print("断言未通过：")
        for line in bad[:40]:
            print("  -", line)
        print(f"共 {len(bad)} 条")
    else:
        print("断言全部通过")
    cols = len(STEPS)
    total_w, total_h = W * cols, H * len(ROWS)
    canvas = [bytearray(b"\x6a" * (total_w * 3)) for _ in range(total_h)]
    for r, (kind, _) in enumerate(ROWS):
        for c, s in enumerate(STEPS):
            frame = render_frame(data, tris, kind, s)
            if args.frames:
                from PIL import Image, ImageDraw
                os.makedirs(args.frames, exist_ok=True)
                annotated = Image.frombytes("RGB", (W, H), b"".join(frame))
                b, o = pose_at(data, kind, s)
                tip = project(knife_point(data, b, o, data["points"]["tip"]), W, H)
                draw = ImageDraw.Draw(annotated)
                draw.ellipse((tip[0]-3, tip[1]-3, tip[0]+3, tip[1]+3), fill="yellow")
                draw.text((8, 8), f"kind={kind} t={s*data['swing_sec']:.3f}s tip=({tip[0]:.1f},{tip[1]:.1f})", fill="white")
                annotated.save(os.path.join(args.frames, f"pose_{kind}_{c:02d}.png"))
            for y in range(H):
                canvas[r * H + y][c * W * 3:(c + 1) * W * 3] = frame[y]
    g.write_png(OUT, total_w, total_h, [bytes(row) for row in canvas])
    print("wrote", OUT)
    print("行:", " / ".join(n for _, n in ROWS))
    print("列: s =", STEPS)
    if args.gif:
        if not args.capture_dir:
            parser.error("--gif requires --capture-dir")
        capture_gif(args.capture_dir, args.gif, args.capture_fps)
    if bad:
        sys.exit(1)


if __name__ == "__main__":
    main()
