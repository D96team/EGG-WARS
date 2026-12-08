"""Build a standalone editor from an isolated staging project; never overwrite the game EXE."""
from pathlib import Path
import argparse, os, shutil, subprocess
ROOT=Path(__file__).resolve().parents[1]
ENGINE=Path('E:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe')

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--godot',default=str(ENGINE))
    ap.add_argument('--check-only',action='store_true',help='Import and test the editor without exporting')
    args=ap.parse_args()
    stage=(ROOT/'build/knife-editor-project').resolve()
    assert stage.is_relative_to((ROOT/'build').resolve()) and stage.name=='knife-editor-project'
    stage.mkdir(parents=True,exist_ok=True)
    for folder in ('scripts','assets','audio'):
        shutil.copytree(ROOT/folder,stage/folder,dirs_exist_ok=True,ignore=shutil.ignore_patterns('__pycache__','*.pyc'))
    for name in ('main.tscn','icon.svg','icon.ico'):
        shutil.copy2(ROOT/name,stage/name)
    config=(ROOT/'project.godot').read_text(encoding='utf8')
    config=config.replace('config/name="EGG WARS"','config/name="小刀动作编辑器"')
    config=config.replace('run/main_scene="res://main.tscn"','run/main_scene="res://scripts/knife_editor/editor.tscn"')
    config=config.replace('viewport_width=1280','viewport_width=1600').replace('viewport_height=720','viewport_height=1000')
    config=config.replace('enabled=PackedStringArray("res://addons/godot_mcp/plugin.cfg")','enabled=PackedStringArray()')
    (stage/'project.godot').write_text(config,encoding='utf8')
    preset=(ROOT/'export_presets.cfg').read_text(encoding='utf8').replace('name="Windows Desktop"','name="Knife Editor"',1)
    preset=preset.replace('application/product_name="EGG WARS"','application/product_name="小刀动作编辑器"')
    preset=preset.replace('application/file_description="EGG WARS 鸡窝迷宫"','application/file_description="小刀动作编辑器"')
    (stage/'export_presets.cfg').write_text(preset,encoding='utf8')
    checks=ROOT/'build/knife-editor-checks';checks.mkdir(exist_ok=True)
    def run(extra,log,timeout=180):
        result=subprocess.run([args.godot,'--path',str(stage),*extra],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=timeout)
        (checks/log).write_bytes(result.stdout)
        out=result.stdout.decode('utf8',errors='replace')
        errors=[line for line in out.splitlines() if 'ERROR' in line or '[EDITOR]' in line]
        print('\n'.join(errors[-25:]),flush=True)
        if result.returncode or 'SCRIPT ERROR:' in out or '\nERROR:' in out:
            print(out[-10000:])
            raise SystemExit(result.returncode or 1)
    run(['--headless','--editor','--import','--quit'],'import.log')
    if not args.check_only:
        target=ROOT/'build/小刀动作编辑器.exe'
        run(['--headless','--export-release','Knife Editor',str(target)],'export.log')
        print(target,flush=True)
    print('Editor project:',stage,flush=True)
    print('Game executable was not modified.',flush=True)

if __name__=='__main__':main()
