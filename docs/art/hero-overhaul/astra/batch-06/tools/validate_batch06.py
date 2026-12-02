#!/usr/bin/env python3
"""Offline validation of native mesh serialization, provenance, bind geometry and CPU pose tests."""
import argparse, hashlib, json, re, tempfile, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image
from build_batch06 import area, transform, fk, digest
ROOT=Path(__file__).resolve().parents[1]
def check(c,msg):
    if not c: raise AssertionError(msg)
def main(source):
    rig=ROOT/'godot-lab/rig'; s=json.loads((rig/'rig_spec.json').read_text()); m=json.loads((rig/'mesh_spec.json').read_text()); report=json.loads((ROOT/'qa/mesh_report.json').read_text()); scene=(rig/'astra_rig.tscn').read_text();
    check(len(m)==22 and len(s['layers'])==41 and len(s['bones'])==29,'counts'); check(len(s['texture_sha256'])==43,'textures'); check(s['weapon']['rest_angle_deg']==-115,'weapon angle');
    for name,h in s['texture_sha256'].items(): check(digest(rig/'textures'/name)==h,name)
    byid={b['id']:b for b in s['bones']}; cases={'rest':{}}|{c['name']:c['angles_deg'] for c in s['cases']}|s['stress_cases']; total_verts=total_tri=total_multi=0
    for name,mesh in m.items():
        v=np.array(mesh['vertices']); uv=np.array(mesh['uv']); t=np.array(mesh['triangles']); W=np.array(mesh['weights']); ids=mesh['bone_ids']; n=len(v);w,h=mesh['size_px'];
        check(v.shape==uv.shape==(n,2) and np.allclose(v-uv,mesh['origin_px']),'bind/UV '+name);check(uv.min()>=0 and np.all(uv.max(0)<=[w,h]),'UV bounds '+name);check(Image.open(rig/'textures'/mesh['texture']).size==(w,h),'image size');check(t.min()>=0 and t.max()<n and len(np.unique(t))==n,'triangle references '+name);a=area(v,t);check(np.all(a>0) and abs(a.sum()/2-w*h)<.01,'coverage '+name);check(W.shape==(n,len(ids)) and 1<=len(ids)<=4 and set(ids)<=byid.keys() and np.all(W>=-1e-7) and np.allclose(W.sum(1),1,atol=1e-6),'weights '+name)
        check(0<=mesh['internal_vertex_count']<n,'internal vertices'); check(s['layer_paths'][name]=='L_'+name,'scene path'); block=scene.split(f'[node name="L_{name}" type="Polygon2D" parent="."]\n')[1].split('\n[node ',1)[0];check('skeleton = NodePath("../Skeleton2D")' in block,'skeleton binding');
        for field,arr in [('polygon',v),('uv',uv)]:
            data=re.search(rf'(?m)^{field} = PackedVector2Array\(([^\n]+)\)$',block).group(1);check(np.allclose(np.fromstring(data,sep=',').reshape(-1,2),arr,atol=1e-6),'serialized '+field)
        triangles=re.search(r'(?m)^polygons = (.+)$',block).group(1); check(np.array_equal(np.array([np.fromstring(x,sep=',',dtype=int) for x in re.findall(r'PackedInt32Array\(([^)]*)\)',triangles)]),t),'serialized triangles')
        bdata=re.search(r'(?m)^bones = (.+)$',block).group(1); parsed=re.findall(r'NodePath\("([^"]+)"\), PackedFloat32Array\(([^)]*)\)',bdata);check(len(parsed)==len(ids),'serialized bone count');
        for i,(path,values) in enumerate(parsed):check(path==s['bone_paths'][ids[i]].removeprefix('Skeleton2D/') and np.allclose(np.fromstring(values,sep=','),W[:,i],atol=1e-7),'serialized bone weights')
        for case,angles in cases.items():
            d=transform(v,ids,W,fk(s['bones'],angles),byid);rat=area(d,t)/a;check(np.all(np.isfinite(d)) and np.min(rat)>=.35, f'{case}: triangle compressed/inverted {name}')
            if case=='rest':check(np.max(np.abs(v-d))<.0001,'identity rest')
        total_verts+=n;total_tri+=len(t);total_multi+=int((np.count_nonzero(W>1e-6,axis=1)>1).sum())
    check((total_verts,total_tri,total_multi)==(report['vertices'],report['triangles'],report['multi_bone_vertices']),'report counts');check(report['poses']['secondary_motion']['vertices_differing_from_rigid']>0,'deformation fixture');
    if source.exists():
        old=source/'godot-lab/rig';check(digest(old/'astra_rig.tscn')==report['source_scene_sha256'] and digest(old/'rig_spec.json')==report['source_spec_sha256'],'source provenance');
        for name,h in s['texture_sha256'].items():check(digest(old/'textures'/name)==h,'source texture '+name)
        orig=json.loads((old/'rig_spec.json').read_text());check(s['weapon']==orig['weapon'] and s['bones']==orig['bones'] and s['cases']==orig['cases'],'source weapon/bones/fixtures');
        with tempfile.TemporaryDirectory() as td:
            out=Path(td);subprocess.run([sys.executable,str(ROOT/'tools/build_batch06.py'),'--source',str(source),'--out',str(out)],check=True,stdout=subprocess.DEVNULL)
            for path in ['godot-lab/rig/astra_rig.tscn','godot-lab/rig/rig_spec.json','godot-lab/rig/mesh_spec.json','qa/mesh_report.json','godot-lab/lab.gd','godot-lab/bone_overlay.gd','godot-lab/tests/test_rig.gd']:
                check(digest(out/path)==digest(ROOT/path),'deterministic '+path)
        print('PASS: Batch 05 provenance, deterministic rebuild, unchanged weapon/bones/textures')
    else: print('SKIP: Batch 05 source absent, cannot verify provenance/rebuild')
    print(f'PASS: {len(m)} weighted native polygons, {total_verts} vertices, {total_tri} triangles, {total_multi} blended vertices, {len(cases)} CPU poses')
    print('OPEN: Godot runtime, GPU skinning, visible seams, hidden anatomy and visual approval')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--source',type=Path,default=ROOT.parent/'batch-05');main(p.parse_args().source)
