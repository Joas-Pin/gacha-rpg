#!/usr/bin/env python3
"""Build an editable Godot 4.4 skeleton from the immutable Batch 04.2 manifest."""
import argparse, hashlib, json, math, shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def require(ok, msg):
    if not ok: raise ValueError(msg)
def vec(p): return f'Vector2({p[0]}, {p[1]})'
def sub(a,b): return [a[0]-b[0],a[1]-b[1]]
def node(name, typ, parent, props):
    return f'[node name="{name}" type="{typ}" parent="{parent}"]\n'+'\n'.join(f'{k} = {v}' for k,v in props.items())+'\n'
def write_json(p,d): p.write_text(json.dumps(d, indent=2, ensure_ascii=False)+'\n',encoding='utf8')
CASES = {
 'rest_weapon':{},'near_elbow_flex':{'forearm_near':-18},'near_elbow_extend':{'forearm_near':18},
 'far_elbow_flex':{'forearm_far':-18},'shoulder_guard':{'upper_arm_near':-12,'forearm_near':-12,'upper_arm_far':12},
 'near_knee':{'shin_near':12,'foot_near':-7},'far_knee':{'shin_far':-12,'foot_far':8},
 'head_cloth':{'head':5,'cloth_near_root':-5,'cloth_far_root':5},
 'combined_guard':{'upper_arm_near':-10,'forearm_near':-15,'hand_near':8,'upper_arm_far':8,'forearm_far':-8,'thigh_near':5,'shin_near':-8,'head':-4}}
def fk(bones,angles):
    result={}
    for b in bones:
        par=b['parent']; x,y=b['parent_offset_px']; a=math.radians(angles.get(b['id'],0))
        if par:
            px,py,pa=result[par]; x,y=px+x*math.cos(pa)-y*math.sin(pa),py+x*math.sin(pa)+y*math.cos(pa); a+=pa
        result[b['id']]=[x,y,a]
    return result

def build(source, out):
    manifest=source/'assembly_manifest.json'; m=json.loads(manifest.read_text()); lab=out/'godot-lab'; rig=lab/'rig'; tex=rig/'textures'; tex.mkdir(parents=True,exist_ok=True); (out/'qa').mkdir(exist_ok=True)
    bones=m['bones']; layers=sorted(m['layers'],key=lambda r:r['z_index']); w=m['weapon']; armed=w['armed_hand']; byid={b['id']:b for b in bones}; paths={}; copied={}
    require(len(byid)==len(bones)==29,'expected 29 unique bones'); require(len(layers)==len({r['id'] for r in layers})==41,'expected 41 unique layers'); require(len({r['z_index'] for r in layers})==41,'duplicate z'); require(w['rest_angle_deg']==-115,'wrong grip version'); require(byid[w['socket']]['parent']=='hand_near','weapon parent')
    for b in bones:
        par=b['parent']; require(par is None or par in paths,'parent must precede child'); require(b['parent_offset_px']==sub(b['global_px'],byid[par]['global_px'] if par else [0,0]),'bone offset mismatch'); paths[b['id']]=(paths[par] if par else 'Skeleton2D')+'/'+b['id']
    require(sum(b['parent'] is None for b in bones)==1,'root count')
    resources=[]; nodes=[]
    def copy_asset(r):
        src=source/r['file']; require(sha(src)==r['sha256'],f'hash mismatch {src}'); dst=tex/src.name; shutil.copyfile(src,dst); copied[src.name]=r['sha256']; rid='tex_'+str(len(resources)+1); resources.append(f'[ext_resource type="Texture2D" path="res://rig/textures/{src.name}" id="{rid}"]'); return f'ExtResource("{rid}")'
    nodes.append(node('Skeleton2D','Skeleton2D','.',{}))
    for b in bones:
        bid=b['id']; par=b['parent']; x,y=b['parent_offset_px']; child=next((q for q in bones if q['parent']==bid),None); dx,dy=child['parent_offset_px'] if child else (16,0)
        nodes.append(node(bid,'Bone2D',paths[par] if par else 'Skeleton2D',{'position':vec([x,y]),'rest':f'Transform2D(1, 0, 0, 1, {x}, {y})','auto_calculate_length_and_angle':'false','length':max(1,math.hypot(dx,dy)),'bone_angle':math.degrees(math.atan2(dy,dx))}))
    layer_paths={}; polygon_count=0
    for r in layers:
        require(r['bone'] in paths,'missing bone'); local=sub(r['origin_px'],byid[r['bone']]['global_px']); parent=paths[r['bone']]; rid=copy_asset(r); n='L_'+r['id']; p={'position':vec(local),'z_index':r['z_index'],'z_as_relative':'false','texture':rid}
        if r['material']!='rigid_candidate':
            # Rectangular textured quads, NOT skinned. Batch 06 replaces these with deformable topology.
            x,y=r['size_px']; coords=f'PackedVector2Array(0, 0, {x}, 0, {x}, {y}, 0, {y})'; p.update({'polygon':coords,'uv':coords}); typ='Polygon2D'; polygon_count+=1
        else: typ='Sprite2D';p['centered']='false'
        nodes.append(node(n,typ,parent,p)); layer_paths[r['id']]=parent+'/'+n
    hand=next(r for r in layers if r['id']==armed['replaces']); hand_local=sub(hand['origin_px'],byid[hand['bone']]['global_px']); socket=paths[w['socket']]; sword_resource=copy_asset(w); hand_resource=copy_asset(armed)
    nodes.append(node('WeaponMount','Node2D',socket,{'rotation':math.radians(w['rest_angle_deg']),'scale':vec([w['preview_scale']]*2),'visible':'false'}))
    nodes.append(node('Sword','Sprite2D',socket+'/WeaponMount',{'texture':sword_resource,'centered':'false','position':vec([-v for v in w['grip_pivot_px']]),'z_as_relative':'false','z_index':hand['z_index']-1}))
    nodes.append(node('BladeTip','Marker2D',socket+'/WeaponMount',{'position':vec(sub(w['blade_tip_px'],w['grip_pivot_px']))}))
    nodes.append(node('Grip','Marker2D',socket+'/WeaponMount',{}))
    nodes.append(node('ArmedHand','Sprite2D',paths[hand['bone']],{'texture':hand_resource,'centered':'false','position':vec(hand_local),'z_as_relative':'false','z_index':hand['z_index'],'visible':'false'}))
    nodes.append(node('HandGrip','Marker2D',paths[hand['bone']],{'position':vec([hand_local[i]+armed['grip_local_px'][i] for i in range(2)])}))
    # Native AnimationPlayer resources: all 29 rotation tracks prevent stale pose carryover.
    animations={
      'RESET':(0.0,False,[(0,{})]),
      'idle_lab':(4.0,True,[(0,{}),(1,{'head':2,'chest':1,'hair_root':-2,'ribbon_root':2,'cloth_near_root':-2,'cloth_far_root':2}),(2,{}),(3,{'head':-2,'chest':-1,'hair_root':2,'ribbon_root':-2,'cloth_near_root':2,'cloth_far_root':-2}),(4,{})]),
      'guard_lab':(1.0,False,[(0,{}),(0.6,CASES['combined_guard']),(1,CASES['combined_guard'])]),
      'attack_lab':(1.2,False,[(0,{}),(.25,{'upper_arm_near':-18,'forearm_near':-15,'hand_near':-10,'chest':-3}),(.42,{'upper_arm_near':20,'forearm_near':15,'hand_near':10,'chest':5,'thigh_near':3}),(.7,{'upper_arm_near':10,'forearm_near':8,'chest':2}),(1.2,{})])}
    subs=[]; lib=[]
    for name,(length,loop,frames) in animations.items():
        aid='anim_'+name; lines=[f'[sub_resource type="Animation" id="{aid}"]',f'resource_name = "{name}"',f'length = {max(length,0.001)}',f'loop_mode = {1 if loop else 0}']
        for i,b in enumerate(bones):
            times=', '.join(str(t) for t,_ in frames); transitions=', '.join('1' for _ in frames); values=', '.join(str(math.radians(p.get(b['id'],0))) for _,p in frames)
            lines+= [f'tracks/{i}/type = "value"',f'tracks/{i}/path = NodePath("{paths[b["id"]]}:rotation")',f'tracks/{i}/interp = 1',f'tracks/{i}/loop_wrap = true',f'tracks/{i}/keys = {{"times": PackedFloat32Array({times}), "transitions": PackedFloat32Array({transitions}), "update": 0, "values": [{values}]}}']
        subs.append('\n'.join(lines));lib.append(f'&"{name}": SubResource("{aid}")')
    subs.append('[sub_resource type="AnimationLibrary" id="lib"]\n_data = {'+', '.join(lib)+'}')
    nodes.append(node('AnimationPlayer','AnimationPlayer','.',{'root_node':'NodePath("..")','libraries':'{&"": SubResource("lib")}' }))
    scene='[gd_scene load_steps='+str(1+len(resources)+1+len(subs))+' format=3]\n\n[ext_resource type="Script" path="res://rig/astra_rig.gd" id="script"]\n'+'\n'.join(resources)+'\n\n'+'\n\n'.join(subs)+'\n\n[node name="AstraRig" type="Node2D"]\nscript = ExtResource("script")\n\n'+'\n'.join(nodes)
    (rig/'astra_rig.tscn').write_text(scene,encoding='utf8')
    expectations=[]
    for name,angles in CASES.items():
        pose=fk(bones,angles); sx,sy,a=pose[w['socket']]; angle=a+math.radians(w['rest_angle_deg']); x,y=sub(w['blade_tip_px'],w['grip_pivot_px']); scale=w['preview_scale']; tip=[sx+scale*(x*math.cos(angle)-y*math.sin(angle)),sy+scale*(x*math.sin(angle)+y*math.cos(angle))]; expectations.append({'name':name,'angles_deg':angles,'bone_origins':{k:v[:2] for k,v in pose.items()},'blade_tip':tip,'grip':[sx,sy]})
    spec={'schema':1,'source_manifest_sha256':sha(manifest),'canvas_px':m['canvas_px'],'bone_paths':paths,'bones':bones,'layer_paths':layer_paths,'layers':layers,'weapon':w,'weapon_mount':socket+'/WeaponMount','sword_path':socket+'/WeaponMount/Sword','tip_path':socket+'/WeaponMount/BladeTip','grip_path':socket+'/WeaponMount/Grip','armed_path':paths[hand['bone']]+'/ArmedHand','hand_grip_path':paths[hand['bone']]+'/HandGrip','texture_sha256':copied,'polygon_quads':polygon_count,'animations':list(animations),'cases':expectations,'status':'generated_native_scene_unexecuted_in_godot; unweighted_quads; visual_gate_open'}
    write_json(rig/'rig_spec.json',spec); write_json(out/'qa'/'build_report.json',{'status':'generated','bones':len(bones),'body_layers':len(layers),'polygon_quads':polygon_count,'rigid_sprites':len(layers)-polygon_count,'texture_hashes_verified':len(copied),'diagnostic_poses':len(expectations),'source_manifest_sha256':sha(manifest),'godot_executed':False,'mesh_weighted':False})
    print(f'BUILD PASS: {len(bones)} bones, {len(layers)} body layers, {len(copied)} verified textures, {len(expectations)} FK fixtures')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--source',type=Path,default=ROOT.parent/'batch-04-2');p.add_argument('--out',type=Path,default=ROOT);a=p.parse_args();build(a.source,a.out)
