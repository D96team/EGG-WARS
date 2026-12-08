"""Run the gameplay checks from any working directory."""
import argparse
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CHECKS = {
    "knife-pose": ("tools/knife_pose_audit.gd", "[POSE] PASS"),
    "knife-art": ("tools/knife_art_audit.gd", "[ART] PASS"),
    "map": ("scripts/gen_test.gd", "[MAP] ===== 全部通过"),
    "movement": ("scripts/chicken_probe.gd", "碰撞检查全部通过"),
    "game": ("--auto", "[AUTO] ===== 全部测试通过"),
    "shop": ("--shop", "商店链路全部通过"),
    "boss": ("tools/boss_probe.gd", "[P] 结论：通过"),
    "restart": ("tools/review_probe.gd", "[R] 结论：通过"),
    "inventory": ("tools/review_probe2.gd", "[R2] PASS"),
    "doors-and-eggs": ("tools/door_egg_probe.gd", "[DOORS-EGGS] PASS"),
    "knife": ("--knife-check", "[KNIFE] ===== 全部通过"),
}


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.getenv("GODOT", "godot"))
    engine = parser.parse_args().godot
    failures = []
    with tempfile.TemporaryDirectory() as logs:
        for name, (entry, marker) in CHECKS.items():
            args = [engine, "--headless", "--path", str(ROOT), "--log-file",
                    str(Path(logs) / (name + ".log")), "--max-fps", "120"]
            args += ["--", entry] if entry.startswith("--") else ["--script", "res://" + entry]
            try:
                result = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                        timeout=150, encoding="utf-8", errors="replace")
            except (OSError, subprocess.TimeoutExpired) as exc:
                print(name, exc)
                failures.append(name)
                continue
            if result.returncode or marker not in result.stdout or "ERROR:" in result.stdout:
                print(result.stdout)
                failures.append(name)
                print("FAIL", name, flush=True)
            else:
                print("PASS", name, flush=True)
    if failures:
        print("Failed:", ", ".join(failures))
    return int(bool(failures))


if __name__ == "__main__":
    sys.exit(main())
