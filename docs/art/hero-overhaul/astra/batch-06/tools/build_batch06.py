#!/usr/bin/env python3
"""Generate native Polygon2D skinning from Batch 05, with deterministic CPU QA."""
import argparse, json, math, hashlib, shutil, re
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
ROOT=Path(__file__).resolve().parents[1]
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def dump(p,x): p.write_text(json.dumps(x,indent=2,ensure_ascii=False)+'\n')
def packed(kind,items): return kind+'('+', '.join(str(x) for x in items)+')'
def smooth(x): x=np.clip(x,0,1); return x*x*(3-2*x)
def grid(w,h,step):
    nx=max(2,math.ceil(w/step)); ny=max(2,math.ceil(h/step))
    xs=np.linspace(0,w,nx+1); ys=np.linspace(0,h,ny+1)
    border=[(i,0) for i in range(nx+1)]+[(nx,j) for j in range(1,ny+1)]+[(i,ny) for i in range(nx-1,-1,-1)]+[(0,j) for j in range(ny-1,0,-1)]
    inside=[(i,j) for j in range(1,ny) for i in range(1,nx)]
    order=border+inside; idx={v:i for i,v in enumerate(order)}
    uv=np.array([(xs[i],ys[j]) for i,j in order]).round(5); tri=[]
    for j in range(ny):
        for i in range(nx):
            a,b,c,d=[idx[v] for v in [(i,j),(i+1,j),(i+1,j+1),(i,j+1)]]
            tri.extend([(a,b,c),(a,c,d)] if (i+j)%2==0 else [(a,b,d),(b,c,d)])
    return uv,np.array(tri),len(inside)
def weights(r,v,bones):
    primary=r['bone']; id=r['id']; pos=lambda b:np.array(bones[b]['global_px'],float)
    chains={'hair_back':['hair_root','hair_mid','hair_tip'],'ribbon':['ribbon_root','ribbon_tip'],'cloth_near':['cloth_near_root','cloth_near_tip'],'cloth_far':['cloth_far_root','cloth_far_tip']}
    if id in chains:
        ids=chains[id]; a=pos(ids[0]); z=pos(ids[-1]); axis=z-a; t=np.clip((v-a)@axis/(axis@axis),0,1)
        knots=np.array([(pos(k)-a)@axis/(axis@axis) for k in ids]); W=np.zeros((len(v),len(ids)))
        for i in range(len(ids)-1):
            mask=(t>=knots[i])&(t<=knots[i+1]); f=smooth((t[mask]-knots[i])/(knots[i+1]-knots[i])); W[mask,i]=1-f;W[mask,i+1]=f
        # Preserve exact endpoints, including clamped regions.
        W[t<=knots[0],:]=0;W[t<=knots[0],0]=1;W[t>=knots[-1],:]=0;W[t>=knots[-1],-1]=1
        return ids,W
    if id=='head__face': return [primary],np.ones((len(v),1))
    if id=='head__hair': adj=[('hair_root',75,.22)]
    elif id=='tabard_front': adj=[('pelvis',105,.28),('cloth_near_tip',350,.20)]
    elif id.startswith('torso__'): adj=[('spine',100,.30),('neck',65,.20)]
    elif id.startswith('neck_collar__'): adj=[('head',50,.28),('chest',80,.22)]
    elif primary.startswith('thigh_'): adj=[('pelvis',90,.27),(primary.replace('thigh','shin'),85,.35)]
    elif primary.startswith('upper_arm_'): adj=[('chest',85,.25),(primary.replace('upper_arm','forearm'),60,.35)]
    elif primary.startswith('forearm_'): adj=[(primary.replace('forearm','upper_arm'),65,.30),(primary.replace('forearm','hand'),55,.35)]
    else: adj=[]
    cols=[]
    for other,radius,amp in adj:
        # The shared joint is the primary pivot for parent influence, or child pivot otherwise.
        joint=pos(primary) if bones[primary]['parent']==other else pos(other)
        if other=='chest' and primary.startswith('upper_arm_'): joint=pos(primary)
        if other=='pelvis' and primary.startswith('thigh_'): joint=pos(primary)
        cols.append(amp*smooth(1-np.linalg.norm(v-joint,axis=1)/radius))
    if not cols: return [primary],np.ones((len(v),1))
    W=np.stack(cols,axis=1); W=np.column_stack([1-W.sum(axis=1),W]); ids=[primary]+[x[0] for x in adj]
    keep=np.max(W,axis=0)>1e-8; return [k for k,f in zip(ids,keep) if f], W[:,keep]
def fk(bones,angles):
    out={}
    for b in bones:
        x,y=b['parent_offset_px']; a=math.radians(angles.get(b['id'],0)); par=b['parent']
        if par:
            px,py,pa=out[par]; x,y=px+x*math.cos(pa)-y*math.sin(pa),py+x*math.sin(pa)+y*math.cos(pa);a+=pa
        out[b['id']]=(x,y,a)
    return out
def transform(v,ids,W,pose,byid):
    out=np.zeros_like(v,dtype=float)
    for i,k in enumerate(ids):
        x,y,a=pose[k]; p=v-np.array(byid[k]['global_px']); R=np.array([[math.cos(a),-math.sin(a)],[math.sin(a),math.cos(a)]])
        out+=(p@R.T+[x,y])*W[:,i,None]
    return out
def area(v,t):
    a=v[t[:,1]]-v[t[:,0]];b=v[t[:,2]]-v[t[:,0]];return a[:,0]*b[:,1]-a[:,1]*b[:,0]
STRESS={'secondary_motion':{'hair_root':-4,'hair_mid':12,'hair_tip':-14,'ribbon_root':3,'ribbon_tip':-14,'cloth_near_root':-4,'cloth_near_tip':14,'cloth_far_root':4,'cloth_far_tip':-14},'elbow_stress':{'forearm_near':-35,'forearm_far':30,'hand_near':10},'knee_stress':{'shin_near':30,'shin_far':-30,'foot_near':-15,'foot_far':15},'combined_stress':{'chest':5,'head':-7,'upper_arm_near':-15,'forearm_near':-25,'hair_mid':15,'hair_tip':-15,'cloth_near_tip':18,'cloth_far_tip':-18,'shin_near':18}}
def build(source,out):
    lab=out/'godot-lab'; qa=out/'qa'; qa.mkdir(parents=True,exist_ok=True)
    src=source/'godot-lab'; specfile=src/'rig/rig_spec.json'; spec=json.loads(specfile.read_text()); byid={b['id']:b for b in spec['bones']}; paths=spec['bone_paths'];
    for name,h in spec['texture_sha256'].items(): assert digest(src/'rig/textures'/name)==h,name
    shutil.copytree(src,lab,dirs_exist_ok=True,ignore=shutil.ignore_patterns('.godot','*.uid','*.import'))
    for name,target in {'lab.gd':'lab.gd','bone_overlay.gd':'bone_overlay.gd','astra_rig.gd':'rig/astra_rig.gd','test_rig.gd':'tests/test_rig.gd','project.godot':'project.godot'}.items():
        shutil.copyfile(ROOT/'tools/templates'/name,lab/target)
    rig=lab/'rig'; scene=(src/'rig/astra_rig.tscn').read_text(); meshes={}
    for r in spec['layers']:
        if r['material']=='rigid_candidate': continue
        id=r['id'];w,h=r['size_px']; step=28 if id in ('hair_back','cloth_near','cloth_far') else 20 if r['material']=='skin_mesh_candidate' else 24
        uv,t,internal=grid(w,h,step);v=uv+np.array(r['origin_px']); ids,W=weights(r,v,byid);W=W.round(7);W[:,0]+=1-W.sum(axis=1); W=W.round(7)
        assert np.all(W>=-1e-7) and np.allclose(W.sum(axis=1),1) and len(ids)<=4
        # Global bind coordinates in a sibling of Skeleton2D avoid double transforms.
        pattern=r'\[node name="L_'+re.escape(id)+r'" type="Polygon2D" parent="[^"\n]+"\]\n[^\[]*'
        matches=list(re.finditer(pattern,scene));assert len(matches)==1,id
        old=matches[0].group();tex=re.search(r'texture = ([^\n]+)',old).group(1)
        props=[f'[node name="L_{id}" type="Polygon2D" parent="."]',f'z_index = {r["z_index"]}','z_as_relative = false',f'texture = {tex}','skeleton = NodePath("../Skeleton2D")','polygon = '+packed('PackedVector2Array',v.ravel().tolist()),'uv = '+packed('PackedVector2Array',uv.ravel().tolist()),f'internal_vertex_count = {internal}','polygons = ['+', '.join(packed('PackedInt32Array',x.tolist()) for x in t)+']','bones = ['+', '.join(f'NodePath("{paths[k].removeprefix("Skeleton2D/")}"), '+packed('PackedFloat32Array',W[:,i].tolist()) for i,k in enumerate(ids))+']','\n']
        # Move to end, before AnimationPlayer, so scene parent exists and native paths are stable.
        scene=scene[:matches[0].start()]+scene[matches[0].end():]; scene=scene.replace('[node name="AnimationPlayer"', '\n'.join(props)+'\n[node name="AnimationPlayer"',1)
        spec['layer_paths'][id]='L_'+id
        meshes[id]={'origin_px':r['origin_px'],'texture':Path(r['file']).name,'size_px':[w,h],'vertices':v.tolist(),'uv':uv.tolist(),'triangles':t.tolist(),'internal_vertex_count':internal,'bone_ids':ids,'weights':W.tolist(),'primary':r['bone'],'grid_step_px':step}
    # Fix previous generator's editor bone angle degrees vs radians. Rest transforms remain unchanged.
    scene=re.sub(r'(?m)^bone_angle = ([-+0-9.eE]+)$',lambda m:'bone_angle = '+str(math.radians(float(m.group(1)))),scene)
    # Add deterministic, phase-offset secondary motion to the existing idle clip.
    start=scene.index('[sub_resource type="Animation" id="anim_idle_lab"]'); end=scene.index('[sub_resource',start+1); idle=scene[start:end]
    secondary={'hair_mid':[0,-5,3,5,0], 'hair_tip':[0,-7,5,7,0], 'ribbon_tip':[0,7,-3,-7,0], 'cloth_near_tip':[0,-5,3,5,0], 'cloth_far_tip':[0,5,-3,-5,0]}
    for id,degs in secondary.items():
        idx=next(i for i,b in enumerate(spec['bones']) if b['id']==id)
        pattern=rf'(tracks/{idx}/keys = [^\n]*"values": \[)[^\]]*(\])'
        idle,n=re.subn(pattern,lambda m:m.group(1)+', '.join(str(math.radians(d)) for d in degs)+m.group(2),idle);assert n==1,id
    scene=scene[:start]+idle+scene[end:]
    (rig/'astra_rig.tscn').write_text(scene)
    spec['polygon_quads']=0;spec['mesh_count']=len(meshes);spec['status']='native_skinning_generated_runtime_unverified_visual_gate_open';spec['stress_cases']=STRESS
    dump(rig/'rig_spec.json',spec);dump(rig/'mesh_spec.json',meshes)
    poses={'rest':{}}|{c['name']:c['angles_deg'] for c in spec['cases']}|STRESS
    results={}
    for name,angles in poses.items():
        pose=fk(spec['bones'],angles); inv=0;compressed=0;max_stretch=0;changed=0;worst=[]
        for id,m in meshes.items():
            v=np.array(m['vertices']);t=np.array(m['triangles']);W=np.array(m['weights']);d=transform(v,m['bone_ids'],W,pose,byid);rigid=transform(v,[m['primary']],np.ones((len(v),1)),pose,byid)
            ratio=area(d,t)/area(v,t); n=int((ratio<=0).sum());c=int((ratio<.35).sum());inv+=n;compressed+=c;max_stretch=max(max_stretch,float(ratio.max())); changed+=int((np.linalg.norm(d-rigid,axis=1)>.01).sum());
            if n or c:worst.append({'layer':id,'inverted':n,'compressed':c,'min_area_ratio':float(ratio.min())})
            if name=='rest':assert np.max(np.abs(v-d))<1e-5
        results[name]={'inverted_triangles':inv,'compressed_below_35pct':compressed,'max_area_ratio':round(max_stretch,5),'vertices_differing_from_rigid':changed,'flagged_layers':worst}
    report={'source_scene_sha256':digest(src/'rig/astra_rig.tscn'),'source_spec_sha256':digest(specfile),'meshes':len(meshes),'vertices':sum(len(m['vertices']) for m in meshes.values()),'triangles':sum(len(m['triangles']) for m in meshes.values()),'multi_bone_vertices':sum(int((np.count_nonzero(np.array(m['weights'])>1e-6,axis=1)>1).sum()) for m in meshes.values()),'rigid_layers':19,'textures_verified':len(spec['texture_sha256']),'poses':results,'godot_runtime_executed':False}
    dump(qa/'mesh_report.json',report)
    # A diagnostic wireframe, not a rendering of Godot skinning.
    canvas=Image.new('RGBA',tuple(spec['canvas_px']),(27,25,38,255));
    for r in sorted(spec['layers'],key=lambda x:x['z_index']):
        im=Image.open(rig/'textures'/Path(r['file']).name).convert('RGBA');canvas.alpha_composite(im,tuple(r['origin_px']))
    overlay=Image.new('RGBA',canvas.size);draw=ImageDraw.Draw(overlay)
    for id,m in meshes.items():
        v=np.array(m['vertices']); t=np.array(m['triangles']);uv=np.array(m['uv']);alpha=np.array(Image.open(rig/'textures'/m['texture']).convert('RGBA'))[:,:,3];
        for tri in t:
            center=uv[tri].mean(axis=0).astype(int);x,y=np.clip(center,[0,0],[alpha.shape[1]-1,alpha.shape[0]-1]);
            if alpha[y,x]>32:draw.line([tuple(v[i]) for i in [*tri,tri[0]]],fill=(75,230,240,115),width=1)
    Image.alpha_composite(canvas,overlay).convert('RGB').resize((768,1152)).save(qa/'rest_wireframe.jpg',quality=92)
    print(json.dumps({k:v for k,v in report.items() if k!='poses'},indent=2));print(json.dumps(results,indent=2))
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--source',type=Path,default=ROOT.parent/'batch-05');p.add_argument('--out',type=Path,default=ROOT);a=p.parse_args();build(a.source,a.out)
