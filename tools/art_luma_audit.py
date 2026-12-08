#!/usr/bin/env python3
"""美术亮度审计：判定截图"能不能看清"，纯标准库，不依赖 Pillow。

用法：
  python tools/art_luma_audit.py build/ui-review/02-hud-scale-0.png --profile day
  python tools/art_luma_audit.py build/ui-review/06-night-corridor-eggs.png --profile night
  python tools/art_luma_audit.py build/ui-review/02-hud-scale-0.png --profile weapon
  python tools/art_luma_audit.py build/ui-review/02-hud-scale-0.png --box 0,130,1080,380

判定口径（与《美术整体优化计划》第 7 节一致）：
  day     视口中段 p50 >= 45 且 p95 >= 85   —— 白天要有中间调到高光的层次
  night   视口中段 p50 >= 20 且 luma<8 的像素 <= 15%  —— 夜里要"暗但看得见路"
  weapon  武器区   p95 >= 90                —— 枪身最亮处要能读出剪影

退出码 0 = 通过，1 = 未通过（可直接接进 run_checks.py）。
"""
import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from crop_png import read_png  # noqa: E402

# 3D 视口中段：避开顶部/底部 HUD 卡片
VIEW_BOX = (40, 170, 1240, 450)
WEAPON_BOX = (820, 460, 1190, 625)
# 截图基准分辨率（1280×720 下 HUD 占的边距按比例缩放）
BASE_W, BASE_H = 1280, 720

PROFILES = {
    # name: (box, 判定函数说明, 判定函数)
    "day": (VIEW_BOX, "p50>=45 且 p95>=85", lambda s: s["p50"] >= 45 and s["p95"] >= 85),
    "night": (VIEW_BOX, "p50>=20 且 <8 占比<=15%", lambda s: s["p50"] >= 20 and s["under8"] <= 0.15),
    "weapon": (WEAPON_BOX, "p95>=90", lambda s: s["p95"] >= 90),
}


def scale_box(box, w, h):
    sx, sy = w / float(BASE_W), h / float(BASE_H)
    x0, y0, x1, y1 = box
    return (int(x0 * sx), int(y0 * sy), int(x1 * sx), int(y1 * sy))


def stats(path, box):
    w, h, ch, rows = read_png(str(path))
    x0, y0, x1, y1 = scale_box(box, w, h)
    x0, y0 = max(0, x0), max(0, y0)
    x1, y1 = min(w, x1), min(h, y1)
    if x1 <= x0 or y1 <= y0:
        raise ValueError("取样区域必须在截图内且宽高大于零")
    vals = []
    for y in range(y0, y1):
        r = rows[y]
        for x in range(x0, x1):
            i = x * ch
            vals.append(0.2126 * r[i] + 0.7152 * r[i + 1] + 0.0722 * r[i + 2])
    vals.sort()
    n = len(vals)
    return {
        "mean": sum(vals) / n,
        "p50": vals[n // 2],
        "p95": vals[int(n * 0.95)],
        "max": vals[-1],
        "under8": sum(1 for v in vals if v < 8) / float(n),
        "n": n,
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("shots", nargs="+", help="截图 png 路径（可多张）")
    ap.add_argument("--profile", default="day", choices=sorted(PROFILES))
    ap.add_argument("--box", default="", help="自定义区域 x0,y0,x1,y1（覆盖 profile 默认）")
    args = ap.parse_args()

    box, desc, verdict = PROFILES[args.profile]
    if args.box:
        box = tuple(int(v) for v in args.box.split(","))
        desc = "自定义区域，仅打印不判定"
        verdict = lambda s: True  # noqa: E731

    failed = 0
    for shot in args.shots:
        p = Path(shot)
        if not p.exists():
            print("MISS %s" % shot)
            failed += 1
            continue
        s = stats(p, box)
        ok = verdict(s)
        print("%-4s %-44s p50=%5.1f p95=%5.1f <8=%3.0f%%  (%s)"
              % ("PASS" if ok else "FAIL", p.name, s["p50"], s["p95"],
                 s["under8"] * 100, desc))
        if not ok:
            failed += 1

    if failed:
        print("\n%d 张未达标" % failed)
        return 1
    print("\n全部达标")
    return 0


if __name__ == "__main__":
    sys.exit(main())
