#!/usr/bin/env python3
"""Build the editable combat library on top of the immutable Batch 06 rig."""
import argparse, json, math, re, shutil, hashlib
from pathlib import Path
from PIL import Image
from combat_catalog import CATALOG, FX
ROOT=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def dump(p,data):p.write_text(json.dumps(data,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
def fmt(x):return f'{float(x):.9f}'.rstrip('0').rstrip('.') or '0'
def packed(values):return 'PackedFloat32Array('+', '.join(fmt(v) for v in values)+')'
def v2(v):return 'Vector2('+', '.join(fmt(x) for x in v)+')'
def track(i,path,times,values):
    return '\n'.join([f'tracks/{i}/type = "value"',f'tracks/{i}/path = NodePath("{path}")',f'tracks/{i}/interp = 1',f'tracks/{i}/loop_wrap = false',f'tracks/{i}/keys = {{"times": {packed(times)}, "transitions": {packed([1]*len(times))}, "update": 0, "values": [{", ".join(values)}]}}'])
def effect_keys(c,id):
    dur=c['duration']; effects=[e for e in c['fx'] if e['id']==id]; keys={0:(0,.65),dur:(0,.65)}
    for e in effects:
        keys[e['start']]=(0,.65);keys[e['peak']]=(1,1);keys[e['end']]=(0,1.25)
    return sorted(keys.items())
def build(source,preflight,out):
    src=source/'godot-lab';lab=out/'godot-lab';rig=lab/'rig';qa=out/'qa';qa.mkdir(parents=True,exist_ok=True)
    shutil.copytree(src,lab,dirs_exist_ok=True,ignore=shutil.ignore_patterns('.godot','*.uid','*.import','__pycache__'))
    spec=json.loads((rig/'rig_spec.json').read_text()); scene=(src/'rig/astra_rig.tscn').read_text(); paths=spec['bone_paths']; root=next(b for b in spec['bones'] if b['id']=='root')['parent_offset_px'];
    for name,h in spec['texture_sha256'].items():assert sha(rig/'textures'/name)==h,name
    fx_dir=rig/'vfx';fx_dir.mkdir(exist_ok=True);fx_records={}; ext=[]; nodes=[]
    for name,(index,pos,width) in FX.items():
        file=f'solar_vfx_atlas_candidate_{index:03d}.png';src_fx=preflight/'candidates/solar_vfx_atlas'/file;dest=fx_dir/(name+'.png');shutil.copyfile(src_fx,dest)
        w,h=Image.open(dest).size;sc=width/w;fx_records[name]={'source':file,'sha256':sha(dest),'size_px':[w,h],'position_px':pos,'base_scale':sc,'z_index':300 if name in ['slash','shield','burst'] else 10,'path':'VFX_'+name}
        ext.append(f'[ext_resource type="Texture2D" path="res://rig/vfx/{name}.png" id="fx_{name}"]')
        nodes.append('\n'.join([f'[node name="VFX_{name}" type="Sprite2D" parent="."]',f'z_index = {fx_records[name]["z_index"]}','z_as_relative = false',f'position = {v2(pos)}',f'scale = {v2([sc*.65]*2)}','modulate = Color(1, 1, 1, 0)',f'texture = ExtResource("fx_{name}")','']))
    anims=[]
    for name,c in CATALOG.items():
        frames=c['frames']; times=[f['t'] for f in frames]; tracks=[]
        for id,path in paths.items(): tracks.append(track(len(tracks),path+':rotation',times,[fmt(math.radians(f['angles_deg'].get(id,0))) for f in frames]))
        tracks.append(track(len(tracks),paths['root']+':position',times,[v2([root[i]+f['root_offset_px'][i] for i in range(2)]) for f in frames]))
        tracks.append(track(len(tracks),spec['weapon_mount']+':rotation',times,[fmt(math.radians(f['weapon_deg'])) for f in frames]))
        for id,r in fx_records.items():
            keys=effect_keys(c,id);ts=[t for t,_ in keys];tracks.append(track(len(tracks),r['path']+':modulate',ts,[f'Color(1, 1, 1, {fmt(a)})' for _,(a,s) in keys]));tracks.append(track(len(tracks),r['path']+':scale',ts,[v2([r['base_scale']*s]*2) for _,(a,s) in keys]))
        anims.append('\n'.join([f'[sub_resource type="Animation" id="combat_{name}"]',f'resource_name = "{name}"',f'length = {fmt(c["duration"])}',f'loop_mode = {1 if c["loop"] else 0}','step = 0.016666667',*tracks,'']))
    # Preserve the four diagnostic clips and all body/weapon node definitions verbatim.
    scene=re.sub(r'load_steps=(\d+)',lambda m:f'load_steps={int(m.group(1))+len(ext)+len(anims)+1}',scene,count=1)
    first=scene.index('[sub_resource');scene=scene[:first]+'\n'.join(ext)+'\n\n'+scene[first:]
    node=scene.index('[node ');library='[sub_resource type="AnimationLibrary" id="combat_lib"]\n_data = {'+', '.join(f'&"{k}": SubResource("combat_{k}")' for k in CATALOG)+'}\n\n';scene=scene[:node]+'\n'.join(anims)+'\n'+library+scene[node:]
    marker='[node name="AnimationPlayer"';scene=scene.replace(marker,'\n'.join(nodes)+'\n'+marker,1)
    old='libraries = {&"": SubResource("lib")}';assert scene.count(old)==1;scene=scene.replace(old,'libraries = {&"": SubResource("lib"), &"combat": SubResource("combat_lib")}')
    (rig/'astra_rig.tscn').write_text(scene)
    manifest={'schema':1,'status':'experimental_authored_clips_runtime_unverified','sample_rate_hz':60,'source_scene_sha256':sha(src/'rig/astra_rig.tscn'),'source_rig_spec_sha256':sha(src/'rig/rig_spec.json'),'source_mesh_spec_sha256':sha(src/'rig/mesh_spec.json'),'tracks_per_clip':29+2+2*len(FX),'root_rest_px':root,'weapon_rest_deg':spec['weapon']['rest_angle_deg'],'vfx':fx_records,'clips':CATALOG,'notes':['Root translation is preview only; no authoritative game movement.','Cues are data, not gameplay events.','Weapon orientation constraint applies to guard, not attack arcs.','Defeat is stylized; no ground IK or final anatomy.']}
    dump(rig/'combat_manifest.json',manifest)
    for name,target in {'astra_rig.gd':'rig/astra_rig.gd','lab.gd':'lab.gd','lab.tscn':'lab.tscn','test_combat.gd':'tests/test_combat.gd'}.items():shutil.copyfile(ROOT/'tools/templates'/name,lab/target)
    config=(lab/'project.godot').read_text().replace('Astral | Astra Mesh Lab','Astral | Astra Combat Lab');(lab/'project.godot').write_text(config)
    print('Built',len(CATALOG),'native combat clips;',manifest['tracks_per_clip'],'tracks per clip')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--source',type=Path,default=ROOT.parent/'batch-06');p.add_argument('--preflight',type=Path,default=ROOT.parent/'batch-03-preflight');p.add_argument('--out',type=Path,default=ROOT);a=p.parse_args();build(a.source,a.preflight,a.out)
