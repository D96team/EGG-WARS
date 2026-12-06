#!/usr/bin/env python3
"""Render key frames of the first-person knife swing for visual verification.

Replicates the pose maths in scripts/weapon_view.gd (holder base transform +
swing poses) and rasterises the GLB with a depth buffer, so the swing can be
checked without running Godot.

Output: .workbuddy/art/knife_swing_frames.png
"""

from __future__ import annotations

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_knife as g  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, ".workbuddy", "art", "knife_swing_frames.png")

# Mirrors weapon_view.gd
BASE_POS = (0.050, -0.030, -0.010)
SCALE = 0.78
SWING_WINDUP = 0.24
SWING_STRIKE = 0.26
SWING_HOLD = 0.14
PIVOT_MODEL = (0.286, -0.147, -0.350)
PIVOT = tuple(c * SCALE for c in PIVOT_MODEL)
W, H = 340, 190
FOV_Y = math.radians(62.0)


def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def basis_yxz(rx: float, ry: float, rz: float):
    cy, sy = math.cos(ry), math.sin(ry)
    cx, sx = math.cos(rx), math.sin(rx)
    cz, sz = math.cos(rz), math.sin(rz)
    ry_m = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    rx_m = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    rz_m = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]
    return mat_mul(mat_mul(ry_m, rx_m), rz_m)


def apply(m, v):
    return tuple(sum(m[i][k] * v[k] for k in range(3)) for i in range(3))


def swing_pose(s: float, kind: int, direction: int):
    if kind == 2:
        w_pos, w_rot = (0.010, 0.030, 0.030), (0.14, -0.04, 0.22)
        s_pos, s_rot = (0.010, -0.015, -0.320), (-0.06, 0.06, 0.05)
    else:
        # 刀光弧在 dir=+1 时从左上扫到右下，起手侧取反，保持手与刀光同向
        sg = -float(direction)
        if sg < 0.0:
            w_pos, w_rot = (-0.200, 0.035, 0.010), (0.18, 1.10, -0.90)
            s_pos, s_rot = (-0.040, -0.020, -0.060), (-0.12, -0.95, 0.65)
        else:
            w_pos, w_rot = (0.020, 0.060, -0.020), (0.22, -0.80 * sg, 0.85 * sg)
            s_pos, s_rot = (-0.140, -0.020, -0.060), (-0.12, 1.05 * sg, -0.65 * sg)

    t_strike = SWING_WINDUP + SWING_STRIKE
    t_hold = t_strike + SWING_HOLD

    def lerp(a, b, k):
        return tuple(a[i] + (b[i] - a[i]) * k for i in range(3))

    if s < SWING_WINDUP:
        k = s / SWING_WINDUP
        k = 1.0 - (1.0 - k) ** 3
        return tuple(c * k for c in w_pos), tuple(c * k for c in w_rot)
    if s < t_strike:
        k = (s - SWING_WINDUP) / SWING_STRIKE
        k = k * k * (3.0 - 2.0 * k)
        return lerp(w_pos, s_pos, k), lerp(w_rot, s_rot, k)
    if s < t_hold:
        hk = (s - t_strike) / SWING_HOLD
        settle = 1.0 - 0.12 * hk
        return tuple(c * settle for c in s_pos), tuple(c * settle for c in s_rot)
    rk = (s - t_hold) / max(1.0 - t_hold, 0.001)
    rk = rk * rk * (3.0 - 2.0 * rk)
    zero = (0.0, 0.0, 0.0)
    return lerp(tuple(c * 0.88 for c in s_pos), zero, rk), lerp(tuple(c * 0.88 for c in s_rot), zero, rk)


def render_frame(tris, s: float, kind: int, direction: int, width: int, height: int):
    pos, rot = swing_pose(s, kind, direction)
    basis = basis_yxz(*rot)
    # 绕握柄支点旋转：等价于先平移到支点再转，位置补上 pivot - R*pivot
    rotated_pivot = apply(basis, PIVOT)
    pos = tuple(pos[i] + PIVOT[i] - rotated_pivot[i] for i in range(3))
    f = 1.0 / math.tan(FOV_Y / 2.0)
    aspect = width / height
    zbuf = [[1e30] * width for _ in range(height)]
    img = [bytearray(b"\x1b" * (width * 3)) for _ in range(height)]
    light = (0.35, 0.62, 0.70)
    ll = math.sqrt(sum(c * c for c in light))
    light = tuple(c / ll for c in light)

    for tri, colour in tris:
        pts = []
        for v in tri:
            scaled = tuple(c * SCALE for c in v)
            p = apply(basis, scaled)
            p = (p[0] + BASE_POS[0] + pos[0], p[1] + BASE_POS[1] + pos[1], p[2] + BASE_POS[2] + pos[2])
            pts.append(p)
        if any(p[2] > -0.02 for p in pts):
            continue
        ux, uy, uz = (pts[1][i] - pts[0][i] for i in range(3))
        vx, vy, vz = (pts[2][i] - pts[0][i] for i in range(3))
        nx = uy * vz - uz * vy
        ny = uz * vx - ux * vz
        nz = ux * vy - uy * vx
        ln = math.sqrt(nx * nx + ny * ny + nz * nz)
        if ln < 1e-12:
            continue
        nx, ny, nz = nx / ln, ny / ln, nz / ln
        cx = sum(p[0] for p in pts) / 3.0
        cy = sum(p[1] for p in pts) / 3.0
        cz = sum(p[2] for p in pts) / 3.0
        if nx * (-cx) + ny * (-cy) + nz * (-cz) <= 0:
            continue
        shade = 0.40 + 0.60 * max(0.0, nx * light[0] + ny * light[1] + nz * light[2])
        rgb = bytes(max(0, min(255, round((c * shade) ** (1 / 2.2) * 255))) for c in colour)
        sx = [(p[0] * f / aspect / -p[2] * 0.5 + 0.5) * width for p in pts]
        sy = [(0.5 - p[1] * f / -p[2] * 0.5) * height for p in pts]
        depth = [-p[2] for p in pts]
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


def main() -> None:
    tris = g.read_glb(g.GLB_PATH)
    steps = [0.06, 0.24, 0.37, 0.50, 0.58, 0.80]
    rows = [(0, 1), (1, -1), (2, -1)]
    cols = len(steps)
    total_w, total_h = W * cols, H * len(rows)
    canvas = [bytearray(b"\x1b" * (total_w * 3)) for _ in range(total_h)]
    for r, (kind, direction) in enumerate(rows):
        for c, s in enumerate(steps):
            frame = render_frame(tris, s, kind, direction, W, H)
            for y in range(H):
                canvas[r * H + y][c * W * 3:(c + 1) * W * 3] = frame[y]
    g.write_png(OUT, total_w, total_h, [bytes(row) for row in canvas])
    print("wrote", OUT)
    print("rows: 左→右横砍 / 右→左横砍 / 前刺；列: s =", steps)


if __name__ == "__main__":
    main()
