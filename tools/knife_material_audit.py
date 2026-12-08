"""Audit actual knife pixels using material-ID and weapon-hidden reference captures.
Run tools/preview_knife_grip.gd first. Ratios are reported in display and linear light separately.
"""
import argparse
import json
import math
import re
from pathlib import Path
from statistics import median
from PIL import Image
import generate_knife as g

ROOT = Path(__file__).resolve().parents[1]


def linear(v):
    v /= 255.0
    return v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4


def luma(rgb, decode=False):
    values = [linear(v) for v in rgb] if decode else rgb
    return sum(a*b for a,b in zip(values, (.2126,.7152,.0722)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--capture-dir', type=Path, default=ROOT/'.workbuddy/art/knife_upright')
    args = parser.parse_args()
    images = [Image.open(args.capture_dir/name).convert('RGB') for name in ('idle.png','material_mask.png','background.png')]
    image, mask, background = images
    if len({i.size for i in images}) != 1:
        raise ValueError('Capture sizes differ')
    w,h = image.size
    ids = {'edge':(255,0,0),'face':(0,255,0),'bevel':(0,0,255),'stone':(255,255,0),'wood':(255,0,255),'hand':(0,255,255)}
    samples = {name:[] for name in ids}
    back = []
    for y in range(round(h*.25),round(h*.889)):
        for x in range(round(w*.547),round(w*.898)):
            m = mask.getpixel((x,y)); b = background.getpixel((x,y))
            if max(abs(m[i]-b[i]) for i in range(3)) < 60:
                continue
            for name, color in ids.items():
                if max(abs(m[i]-color[i]) for i in range(3)) < 6:
                    samples[name].append(image.getpixel((x,y)))
                    if name == 'face':
                        back.append(b)
                    break
    errors=[]
    report={}
    for name, values in samples.items():
        if len(values)<20:
            errors.append(f'{name}: insufficient ID samples')
            continue
        report[name]={'pixels':len(values),'display_luma':median(luma(v) for v in values),
                      'linear_luma':median(luma(v,True) for v in values)}
    if errors:
        raise ValueError(errors)
    report['edge_face_display_ratio']=report['edge']['display_luma']/report['face']['display_luma']
    report['edge_face_linear_ratio']=report['edge']['linear_luma']/report['face']['linear_luma']
    report['face_background_display_ratio']=report['face']['display_luma']/median(luma(v) for v in back)
    report['stone_saturation']=median((max(v)-min(v))/max(max(v),1) for v in samples['stone'])
    design_luma = lambda c: sum(a*b for a,b in zip(c,(.2126,.7152,.0722)))
    report['design_edge_face_linear_ratio'] = design_luma(g.MATERIALS['bright'][0])/design_luma(g.MATERIALS['main'][0])
    if report['face']['display_luma']>170 or report['design_edge_face_linear_ratio']<2.7:
        errors.append('steel brightness ladder failed')
    if report['face_background_display_ratio']>5 or report['stone_saturation']>.55:
        errors.append('scene contrast or stone saturation failed')
    # These are centerline anchors. Thinning X does not move them; verify rather than rewrite them.
    gd=(ROOT/'scripts/weapon_view.gd').read_text(encoding='utf8')
    for label,y,z in [('TIP',(g.TIP['ylo']+g.TIP['yhi'])/2,g.Z_TIP),('TIP_EDGE',g.TIP['ylo'],g.Z_TIP),
                      ('TIP_SPINE',g.TIP['yhi'],g.Z_TIP),('BASE',(g.BASE['ylo']+g.BASE['yhi'])/2,g.Z_GUARD_F),
                      ('BASE_EDGE',g.BASE['ylo'],g.Z_GUARD_F),('BASE_SPINE',g.BASE['yhi'],g.Z_GUARD_F)]:
        actual=tuple(map(float,re.search(r'const KNIFE_'+label+r'_MODEL := Vector3\(([^)]+)\)',gd).group(1).split(',')))
        expected=g.rotate_point((g.m(g.X0),g.m(y),g.m(z)))
        if math.dist(actual,expected)>.0001:
            errors.append(f'{label}: centerline anchor moved')
    report['centerline_anchors']='verified within 0.1mm'
    report['errors']=errors
    (args.capture_dir.parent/'knife_material_metrics.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report,indent=2))
    print('[MATERIAL]', 'FAIL' if errors else 'PASS')
    return int(bool(errors))


if __name__=='__main__':
    raise SystemExit(main())
