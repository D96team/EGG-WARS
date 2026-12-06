#!/usr/bin/env python3
"""Generate the EGG WARS v3 knife GLB from the optimized design sheet.

All geometry is authored in millimetres in the same holder-local frame as the
previous knife.glb: X is blade thickness / guard width, Y is blade height,
Z runs from the blunt tip (-762 mm) to the pommel (-245 mm).

Outputs:
  assets/dungeon_props/knife.glb          - glTF 2.0 binary, hard-edge low poly
  assets/dungeon_props/knife__albedo.png  - palette sheet (kept in sync)
  .workbuddy/art/knife_v3_render.png      - depth-buffered orthographic previews
"""

from __future__ import annotations

import json
import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GLB_PATH = os.path.join(ROOT, "assets", "dungeon_props", "knife.glb")
ALBEDO_PATH = os.path.join(ROOT, "assets", "dungeon_props", "knife__albedo.png")
PREVIEW_PATH = os.path.join(ROOT, ".workbuddy", "art", "knife_v3_render.png")

# ---------------------------------------------------------------------------
# Coordinate frame and key dimensions (mm)
# ---------------------------------------------------------------------------
X0 = 270.0                 # blade / grip centre line
Y_BLADE = -120.0           # blade and grip axis
Z_TIP = -762.0
Z_GUARD_F = -445.0         # guard front
Z_GUARD_B = -415.0         # guard back
Z_COLLAR_B = -395.0
Z_GRIP_B = -275.0
Z_POMMEL_B = -245.0

# Blade: blunt tip -> guard. Height 18 -> 74 mm, thickness 12 -> 24 mm.
TIP = {"t": 12.0, "ylo": -127.0, "yhi": -109.4, "bevel": 3.0}
BASE = {"t": 24.0, "ylo": -156.5, "yhi": -82.4, "bevel": 13.0}
EDGE_H = 3.0               # 3 mm flat cutting-edge plane
EDGE_T = 1.5               # half-width of that plane in X
SPINE_C = 2.0              # 2 mm spine chamfer / highlight

GUARD_W = 166.0            # preserved
GUARD_H = (BASE["yhi"] - BASE["ylo"]) + 28.0   # 14 mm beyond each blade edge
GUARD_Y = (BASE["yhi"] + BASE["ylo"]) / 2.0

COLLAR_W, COLLAR_H = 60.0, 62.0
GRIP_W, GRIP_H = 56.0, 58.0
PALM_W, PALM_H = 60.0, 62.0
RIB_W, RIB_H = 62.0, 64.0   # 3 mm proud of the 56x58 core
POMMEL_W, POMMEL_H = 64.0, 66.0

# Linear base colours. Flat shades, no gradient: the palette from the sheet.
MATERIALS = {
    "main":     ((0.045, 0.052, 0.065), 0.15, 0.72),  # #1B1E24
    "bevel":    ((0.090, 0.105, 0.130), 0.18, 0.66),  # #2C313A
    "shadow":   ((0.012, 0.016, 0.024), 0.10, 0.80),  # #101318
    "bright":   ((0.420, 0.480, 0.560), 0.35, 0.38),  # #AEB9C6
    "rust":     ((0.100, 0.045, 0.018), 0.10, 0.85),  # #6E4B31
}
MAT_ORDER = ["main", "bevel", "shadow", "bright", "rust"]

BY_MAT: dict[str, dict] = {k: {"v": [], "n": [], "i": []} for k in MATERIALS}


def m(v: float) -> float:
    return v / 1000.0


def emit(mat: str, pts: list[tuple[float, float, float]], tris: list[tuple[int, int, int]]) -> None:
    """Append a hard-edged patch with face normals computed from winding."""
    bucket = BY_MAT[mat]
    base = len(bucket["v"])
    normals: list[tuple[float, float, float]] = [(0.0, 0.0, 0.0) for _ in pts]
    for a, b, c in tris:
        ax, ay, az = pts[a]
        bx, by, bz = pts[b]
        cx, cy, cz = pts[c]
        ux, uy, uz = bx - ax, by - ay, bz - az
        vx, vy, vz = cx - ax, cy - ay, cz - az
        nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
        ln = math.sqrt(nx * nx + ny * ny + nz * nz)
        if ln < 1e-12:
            continue
        nx, ny, nz = nx / ln, ny / ln, nz / ln
        for idx in (a, b, c):
            ox, oy, oz = normals[idx]
            normals[idx] = (ox + nx, oy + ny, oz + nz)
        bucket["i"].extend((base + a, base + b, base + c))
    for (x, y, z), (nx, ny, nz) in zip(pts, normals):
        ln = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
        bucket["v"].append((x, y, z))
        bucket["n"].append((nx / ln, ny / ln, nz / ln))


def extrusion(
    poly0: list[tuple[float, float]],
    poly1: list[tuple[float, float]],
    z0: float,
    z1: float,
    side_mats: list[str],
    cap0_mat: str,
    cap1_mat: str,
) -> None:
    """Loft two CCW (viewed from +Z) XY polygons; emits flat shaded faces."""
    n = len(poly0)
    for i in range(n):
        j = (i + 1) % n
        pts = [
            (m(poly0[i][0]), m(poly0[i][1]), m(z0)),
            (m(poly0[j][0]), m(poly0[j][1]), m(z0)),
            (m(poly1[j][0]), m(poly1[j][1]), m(z1)),
            (m(poly1[i][0]), m(poly1[i][1]), m(z1)),
        ]
        emit(side_mats[i], pts, [(0, 1, 2), (0, 2, 3)])
    # Front cap faces -Z, rear cap faces +Z.
    emit(cap0_mat, [(m(x), m(y), m(z0)) for x, y in poly0],
         [(0, i + 1, i) for i in range(1, n - 1)])
    emit(cap1_mat, [(m(x), m(y), m(z1)) for x, y in poly1],
         [(0, i, i + 1) for i in range(1, n - 1)])


def octagon(cx: float, cy: float, w: float, h: float, chamfer: float) -> list[tuple[float, float]]:
    x0, x1 = cx - w / 2.0, cx + w / 2.0
    y0, y1 = cy - h / 2.0, cy + h / 2.0
    c = chamfer
    return [
        (x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c),
        (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c),
    ]


def oct_mats(top: str = "bright", bottom: str = "shadow", body: str = "main") -> list[str]:
    # Edge order of octagon(): bottom, BR chamfer, right, TR chamfer,
    # top, TL chamfer, left, BL chamfer.
    return [bottom, body, body, body, top, body, body, body]


def box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: str) -> None:
    poly = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    extrusion(poly, poly, z0, z1, [mat] * 4, mat, mat)


def blade_section(sec: dict) -> list[tuple[float, float]]:
    t, ylo, yhi, bh = sec["t"], sec["ylo"], sec["yhi"], sec["bevel"]
    edge_top = ylo + EDGE_H
    bevel_top = edge_top + bh
    return [
        (X0 - EDGE_T, ylo), (X0 + EDGE_T, ylo),
        (X0 + t / 2.0, bevel_top), (X0 + t / 2.0, yhi - SPINE_C),
        (X0 + t / 2.0 - SPINE_C, yhi), (X0 - t / 2.0 + SPINE_C, yhi),
        (X0 - t / 2.0, yhi - SPINE_C), (X0 - t / 2.0, bevel_top),
    ]


BLADE_EDGE_MATS = ["bright", "bevel", "main", "bright", "main", "bright", "main", "bevel"]

# ---------------------------------------------------------------------------
# Build the knife
# ---------------------------------------------------------------------------

# 1. Single-edge tapered blade, blunt 18 mm tip, 3 mm edge plane.
extrusion(blade_section(TIP), blade_section(BASE), Z_TIP, Z_GUARD_F,
          BLADE_EDGE_MATS, "bright", "main")

# 2. Finger notch at the blade root: shallow recessed rectangles on both faces.
for sx in (-1.0, 1.0):
    x_inner = X0 + sx * (BASE["t"] / 2.0 - 0.2)
    x_outer = X0 + sx * (BASE["t"] / 2.0 + 0.6)
    box(min(x_inner, x_outer), max(x_inner, x_outer),
        BASE["ylo"] + 1.0, BASE["ylo"] + 23.0, Z_GUARD_F, Z_GUARD_F + 12.0, "shadow")

# 3. Symmetrical chamfered guard: 166 mm wide, 30 mm thick, 14 mm past each edge.
guard_poly = octagon(X0, GUARD_Y, GUARD_W, GUARD_H, 8.0)
extrusion(guard_poly, guard_poly, Z_GUARD_F, Z_GUARD_B,
          oct_mats("bright", "shadow", "main"), "main", "main")
box(X0 - GUARD_W / 2.0 + 8.0, X0 + GUARD_W / 2.0 - 8.0,
    GUARD_Y + GUARD_H / 2.0, GUARD_Y + GUARD_H / 2.0 + 5.0,
    Z_GUARD_F + 2.0, Z_GUARD_B - 2.0, "bright")

# 4. Collar / ferrule: 20 mm, 60x62 octagon.
collar_poly = octagon(X0, Y_BLADE, COLLAR_W, COLLAR_H, 7.0)
extrusion(collar_poly, collar_poly, Z_GUARD_B, Z_COLLAR_B,
          oct_mats("bright", "shadow", "bevel"), "bevel", "bevel")

# 5. Grip: 56x58 octagon with 9 mm chamfers, 60x62 palm swell in the middle.
grip_poly = octagon(X0, Y_BLADE, GRIP_W, GRIP_H, 9.0)
extrusion(grip_poly, grip_poly, Z_COLLAR_B, Z_GRIP_B,
          oct_mats("main", "shadow", "main"), "main", "main")
palm_poly = octagon(X0, Y_BLADE, PALM_W, PALM_H, 9.0)
extrusion(palm_poly, palm_poly, -365.0, -305.0,
          oct_mats("bevel", "shadow", "bevel"), "bevel", "bevel")

# 6. Five raised ribs, 6 mm long, 22 mm apart, 3 mm proud of the core.
for zc in (-385.0, -363.0, -341.0, -319.0, -297.0):
    rib_poly = octagon(X0, Y_BLADE, RIB_W, RIB_H, 10.0)
    extrusion(rib_poly, rib_poly, zc - 3.0, zc + 3.0,
              oct_mats("shadow", "shadow", "shadow"), "shadow", "shadow")

# 7. Coaxial flared pommel: 64x66, chamfered, 30 mm long.
pommel_poly = octagon(X0, Y_BLADE, POMMEL_W, POMMEL_H, 10.0)
extrusion(pommel_poly, pommel_poly, Z_GRIP_B, Z_POMMEL_B,
          oct_mats("bright", "shadow", "main"), "main", "main")

# 8. Tiny rust accents (<10% of surface): collar joint and one rib groove.
box(X0 + 26.0, X0 + 30.0, Y_BLADE + 18.0, Y_BLADE + 21.0,
    -414.0, -410.0, "rust")
box(X0 - 30.0, X0 - 26.0, Y_BLADE - 21.0, Y_BLADE - 18.0,
    -340.0, -336.0, "rust")


# ---------------------------------------------------------------------------
# Preserve the in-game 11 degree presentation by rotating the *whole* knife.
# The old GLB faked this with stair-stepped parts; here every part is coaxial
# and the complete assembly is rotated about its midpoint instead.
# ---------------------------------------------------------------------------
THETA = math.atan2(52.0, 517.0)   # +5.75 deg about Y: X grows toward the pommel
PHI = math.atan2(91.0, 517.0)     # +9.98 deg about X: Y drops toward the pommel
PIVOT = (m(X0), m(Y_BLADE), m((Z_TIP + Z_POMMEL_B) / 2.0))


def rotate_point(p: tuple[float, float, float], vector: bool = False) -> tuple[float, float, float]:
    x, y, z = p
    if not vector:
        x -= PIVOT[0]
        y -= PIVOT[1]
        z -= PIVOT[2]
    ct, st = math.cos(THETA), math.sin(THETA)
    cp, sp = math.cos(PHI), math.sin(PHI)
    x1 = ct * x + st * z
    y1 = y
    z1 = -st * x + ct * z
    x2 = x1
    y2 = cp * y1 - sp * z1
    z2 = sp * y1 + cp * z1
    if not vector:
        x2 += PIVOT[0]
        y2 += PIVOT[1]
        z2 += PIVOT[2]
    return x2, y2, z2


def apply_overall_rotation() -> None:
    for bucket in BY_MAT.values():
        bucket["v"] = [rotate_point(p) for p in bucket["v"]]
        bucket["n"] = [rotate_point(n, vector=True) for n in bucket["n"]]


apply_overall_rotation()


# ---------------------------------------------------------------------------
# glTF 2.0 / GLB export
# ---------------------------------------------------------------------------
def build_glb() -> bytes:
    gltf: dict = {
        "asset": {"generator": "EGG WARS knife v3 generator", "version": "2.0"},
        "extensionsUsed": ["GODOT_single_root"],
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": "Knife", "children": [1]}, {"name": "Blade", "mesh": 0}],
        "meshes": [{"name": "Blade", "primitives": []}],
        "materials": [],
        "bufferViews": [],
        "accessors": [],
        "buffers": [],
    }
    blob = bytearray()
    prims = []

    def add_view(data: bytes, target: int) -> int:
        while len(blob) % 4:
            blob.append(0)
        off = len(blob)
        blob.extend(data)
        gltf["bufferViews"].append({
            "buffer": 0, "byteOffset": off, "byteLength": len(data), "target": target
        })
        return len(gltf["bufferViews"]) - 1

    for name in MAT_ORDER:
        colour, metallic, roughness = MATERIALS[name]
        gltf["materials"].append({
            "name": name,
            "pbrMetallicRoughness": {
                "baseColorFactor": [colour[0], colour[1], colour[2], 1.0],
                "metallicFactor": metallic,
                "roughnessFactor": roughness,
            },
        })
        bucket = BY_MAT[name]
        if not bucket["v"]:
            continue
        pos = b"".join(struct.pack("<fff", *p) for p in bucket["v"])
        nrm = b"".join(struct.pack("<fff", *n) for n in bucket["n"])
        ind = b"".join(struct.pack("<H", i) for i in bucket["i"])
        pv = add_view(pos, 34962)
        nv = add_view(nrm, 34962)
        iv = add_view(ind, 34963)
        xs = [p[0] for p in bucket["v"]]
        ys = [p[1] for p in bucket["v"]]
        zs = [p[2] for p in bucket["v"]]
        gltf["accessors"].append({"bufferView": pv, "componentType": 5126,
                                  "count": len(bucket["v"]), "type": "VEC3",
                                  "min": [min(xs), min(ys), min(zs)],
                                  "max": [max(xs), max(ys), max(zs)]})
        gltf["accessors"].append({"bufferView": nv, "componentType": 5126,
                                  "count": len(bucket["n"]), "type": "VEC3"})
        gltf["accessors"].append({"bufferView": iv, "componentType": 5123,
                                  "count": len(bucket["i"]), "type": "SCALAR"})
        a = len(gltf["accessors"]) - 3
        prims.append({
            "attributes": {"POSITION": a, "NORMAL": a + 1},
            "indices": a + 2,
            "material": MAT_ORDER.index(name),
            "mode": 4,
        })
    gltf["meshes"][0]["primitives"] = prims
    gltf["buffers"] = [{"byteLength": len(blob)}]

    json_blob = json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    json_blob += b" " * ((4 - len(json_blob) % 4) % 4)
    bin_blob = bytes(blob) + b"\0" * ((4 - len(blob) % 4) % 4)
    total = 12 + 8 + len(json_blob) + 8 + len(bin_blob)
    out = bytearray(struct.pack("<III", 0x46546C67, 2, total))
    out.extend(struct.pack("<II", len(json_blob), 0x4E4F534A))
    out.extend(json_blob)
    out.extend(struct.pack("<II", len(bin_blob), 0x004E4942))
    out.extend(bin_blob)
    return bytes(out)


def write_png(path: str, width: int, height: int, rows: list[bytes]) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return (struct.pack(">I", len(data)) + tag + data +
                struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

    raw = b"".join(b"\0" + row for row in rows)
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as fh:
        fh.write(png)


def write_palette() -> None:
    swatches = [(0.045, 0.052, 0.065), (0.090, 0.105, 0.130),
                (0.012, 0.016, 0.024), (0.420, 0.480, 0.560),
                (0.100, 0.045, 0.018)]
    row = bytearray()
    for c in swatches:
        rgb = tuple(max(0, min(255, round((v ** (1 / 2.2)) * 255))) for v in c)
        row.extend(bytes(rgb) * 16)
    write_png(ALBEDO_PATH, 80, 16, [bytes(row)] * 16)


# ---------------------------------------------------------------------------
# Depth-buffered preview renderer (no external libraries)
# ---------------------------------------------------------------------------
def read_glb(path: str):
    raw = open(path, "rb").read()
    jlen = struct.unpack_from("<I", raw, 12)[0]
    gltf = json.loads(raw[20:20 + jlen])
    bin_off = 20 + jlen + 8
    views = gltf["bufferViews"]

    def read_f32(ai: int):
        a = gltf["accessors"][ai]
        v = views[a["bufferView"]]
        off = bin_off + v.get("byteOffset", 0)
        n, s = a["count"], {"VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        stride = v.get("byteStride", 4 * s)
        return [struct.unpack_from("<" + "f" * s, raw, off + i * stride) for i in range(n)]

    def read_u16(ai: int):
        a = gltf["accessors"][ai]
        v = views[a["bufferView"]]
        off = bin_off + v.get("byteOffset", 0)
        return struct.unpack_from("<" + "H" * a["count"], raw, off)

    tris = []
    for prim in gltf["meshes"][0]["primitives"]:
        pts = read_f32(prim["attributes"]["POSITION"])
        idx = read_u16(prim["indices"])
        colour = gltf["materials"][prim["material"]]["pbrMetallicRoughness"]["baseColorFactor"][:3]
        for i in range(0, len(idx), 3):
            a, b, c = idx[i:i + 3]
            tris.append(((pts[a], pts[b], pts[c]), colour))
    return tris


def render_preview() -> None:
    tris = read_glb(GLB_PATH)
    W, H = 520, 340
    panel_w, panel_h = W // 2, H
    # Projected coordinates are (u, v, depth): the view axis is always the
    # third component, so front-face culling tests against +Z in that space.
    views = [
        ("wide", lambda p: (p[2], -p[1], p[0]), (0.0, 0.0, 1.0)),
        ("thin", lambda p: (p[2], -p[0], p[1]), (0.0, 0.0, 1.0)),
    ]
    u_min, u_max = -0.790, -0.215
    light = (0.35, 0.55, 0.75)   # in projected (u, v, depth) space

    canvas = [bytearray(b"\xf5" * (W * 3)) for _ in range(H)]
    for panel, (name, project, cam_dir) in enumerate(views):
        v_min, v_max = (0.04, 0.20) if name == "wide" else (-0.38, -0.16)
        zbuf = [[-1e30] * panel_w for _ in range(panel_h)]
        for tri, colour in tris:
            pa, pb, pc = [project(p) for p in tri]
            ux, uy, uz = pb[0] - pa[0], pb[1] - pa[1], pb[2] - pa[2]
            vx, vy, vz = pc[0] - pa[0], pc[1] - pa[1], pc[2] - pa[2]
            nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
            ln = math.sqrt(nx * nx + ny * ny + nz * nz)
            if ln < 1e-12:
                continue
            nx, ny, nz = nx / ln, ny / ln, nz / ln
            if nx * cam_dir[0] + ny * cam_dir[1] + nz * cam_dir[2] <= 0:
                continue
            shade = 0.42 + 0.58 * max(0.0, nx * light[0] + ny * light[1] + nz * light[2])
            rgb = tuple(max(0, min(255, round((c * shade) ** (1 / 2.2) * 255))) for c in colour)
            sx = [(p[0] - u_min) / (u_max - u_min) * (panel_w - 2) + panel * panel_w + 1 for p in (pa, pb, pc)]
            sy = [(p[1] - v_min) / (v_max - v_min) * (panel_h - 2) + 1 for p in (pa, pb, pc)]
            depth = [(pa[2] + pb[2] + pc[2]) / 3.0] * 3
            area = (sx[1] - sx[0]) * (sy[2] - sy[0]) - (sx[2] - sx[0]) * (sy[1] - sy[0])
            if abs(area) < 1e-9:
                continue
            x0 = max(int(min(sx)), 0)
            x1 = min(int(max(sx)) + 1, W)
            y0 = max(int(min(sy)), 0)
            y1 = min(int(max(sy)) + 1, H)
            for y in range(y0, y1):
                for x in range(x0, x1):
                    w0 = ((sx[1] - x) * (sy[2] - y) - (sx[2] - x) * (sy[1] - y)) / area
                    w1 = ((sx[2] - x) * (sy[0] - y) - (sx[0] - x) * (sy[2] - y)) / area
                    w2 = 1.0 - w0 - w1
                    if w0 < 0 or w1 < 0 or w2 < 0:
                        continue
                    z = w0 * depth[0] + w1 * depth[1] + w2 * depth[2]
                    px = x - panel * panel_w
                    py = y
                    if px < 0 or px >= panel_w or py < 0 or py >= panel_h:
                        continue
                    if z <= zbuf[py][px]:
                        continue
                    zbuf[py][px] = z
                    canvas[y][x * 3:x * 3 + 3] = bytes(rgb)
    write_png(PREVIEW_PATH, W, H, [bytes(row) for row in canvas])


if __name__ == "__main__":
    with open(GLB_PATH, "wb") as fh:
        fh.write(build_glb())
    write_palette()
    render_preview()
    print("wrote", GLB_PATH)
    print("wrote", ALBEDO_PATH)
    print("wrote", PREVIEW_PATH)
