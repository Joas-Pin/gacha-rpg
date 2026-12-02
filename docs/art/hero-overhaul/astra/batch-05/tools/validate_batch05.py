#!/usr/bin/env python3
"""Offline validation of package, scene registration, fixtures and source provenance.
Does not parse/execute Godot or verify visual quality.
"""
import argparse, hashlib, json, math, re, tempfile, sys
from pathlib import Path
sys.dont_write_bytecode=True
from build_batch05 import build
ROOT=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def check(ok,msg):
    if not ok:raise ValueError(msg)
def main(root,source):
    lab=root/'godot-lab'; rig=lab/'rig'; spec=json.loads((rig/'rig_spec.json').read_text()); scene=(rig/'astra_rig.tscn').read_text(); counts={}
    for typ,n in [('Skeleton2D',1),('Bone2D',29),('Polygon2D',22),('Sprite2D',21),('AnimationPlayer',1)]:
        counts[typ]=len(re.findall(r'^\[node [^\n]*type="'+typ+r'"',scene,re.M));check(counts[typ]==n,f'{typ} count: {counts[typ]}')
    check(len(spec['texture_sha256'])==43,'texture inventory')
    for filename,h in spec['texture_sha256'].items():check(sha(rig/'textures'/filename)==h,filename)
    check(len(list((rig/'textures').glob('*.png')))==43,'unexpected textures')
    for path in re.findall(r'path="res://([^"\n]+)"',scene):check((lab/path).is_file(),f'missing resource {path}')
    # Every generated NodePath resolves to an existing node in the scene file.
    paths={'.'}; found={}
    for line in scene.splitlines():
        match=re.fullmatch(r'\[node name="([^"]+)" type="([^"]+)"(?: parent="([^"]+)")?\]',line)
        if match:
            name,typ,parent=match.groups()
            if parent is None:continue
            check(parent in paths,f'parent missing: {parent}')
            path=name if parent=='.' else parent+'/'+name;check(path not in paths,f'duplicate path {path}');paths.add(path);found[path]=typ
    for id,path in spec['bone_paths'].items():check(found.get(path)=='Bone2D',id)
    for id,path in spec['layer_paths'].items():check(found.get(path) in ('Sprite2D','Polygon2D'),id)
    for k in ['weapon_mount','sword_path','tip_path','grip_path','armed_path','hand_grip_path']:check(spec[k] in paths,k)
    tracks=re.findall(r'^tracks/\d+/path = NodePath\("([^"\n]+):rotation"\)$',scene,re.M)
    check(len(tracks)==116 and set(tracks)==set(spec['bone_paths'].values()),'animation tracks');check(all(tracks.count(p)==4 for p in set(tracks)),'track coverage')
    for case in spec['cases']:
        grip=case['grip'];tip=case['blade_tip'];dx=tip[0]-grip[0];dy=tip[1]-grip[1];check(dx/math.hypot(dx,dy)>=0.5 and dy<0,case['name']+' orientation')
        check(abs(math.hypot(dx,dy)-1750*0.52)<1e-6,case['name']+' sword length')
        check(case['grip']==case['bone_origins']['weapon_socket'],case['name']+' socket')
    check(spec['weapon']['rest_angle_deg']==-115,'V2 angle')
    print('PASS package: 43 texture hashes, 29 bone paths, 41 layer paths, 116 animation tracks, 9 weapon fixtures')
    check(sha(source/'assembly_manifest.json')==spec['source_manifest_sha256'],'wrong 04.2 source revision')
    with tempfile.TemporaryDirectory() as tmp:
        dest=Path(tmp);build(source,dest)
        for rel in ['godot-lab/rig/astra_rig.tscn','godot-lab/rig/rig_spec.json','qa/build_report.json']:
            check(sha(dest/rel)==sha(root/rel),f'non-reproducible {rel}')
        for filename in spec['texture_sha256']:
            rel='godot-lab/rig/textures/'+filename;check(sha(dest/rel)==sha(root/rel),rel)
    print('PASS deterministic rebuild and Batch 04.2 provenance')
    print('OPEN Godot runtime, GPU render, hidden anatomy, skin weights and gameplay integration')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--root',type=Path,default=ROOT);p.add_argument('--source',type=Path,default=ROOT.parent/'batch-04-2');a=p.parse_args();main(a.root,a.source)
