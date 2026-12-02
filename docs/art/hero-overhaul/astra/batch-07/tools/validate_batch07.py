#!/usr/bin/env python3
"""Verify native clip serialization and sample the inherited skinning at 60 Hz.
Requires numpy, pillow; Godot tests are separate. No engine claims here.
"""
import argparse, json, math, re, tempfile, subprocess, sys
from pathlib import Path
import numpy as np
from build_batch07 import sha, effect_keys, dump
from batch06_reference_math import fk,transform,area
ROOT=Path(__file__).resolve().parents[1]
def check(c,msg):
    if not c:raise AssertionError(msg)
def lerp(a,b,t):return np.asarray(a)*(1-t)+np.asarray(b)*t
def interpolate(c,t):
    frames=c['frames'];a,b=frames[0],frames[-1]
    for left,right in zip(frames,frames[1:]):
        if left['t']<=t<=right['t']+1e-8:a,b=left,right;break
    k=np.clip((t-a['t'])/(b['t']-a['t']),0,1)
    return {x:float(lerp(a['angles_deg'].get(x,0),b['angles_deg'].get(x,0),k)) for x in a['angles_deg'].keys()|b['angles_deg'].keys()},lerp(a['root_offset_px'],b['root_offset_px'],k),float(lerp(a['weapon_deg'],b['weapon_deg'],k))
def effect_at(c,id,t):
    keys=effect_keys(c,id)
    for (a,v),(b,w) in zip(keys,keys[1:]):
        if a<=t<=b+1e-8:return lerp(v,w,np.clip((t-a)/(b-a),0,1))
    return keys[-1][1]
def rect(w,h):return np.array([[0,0],[w,0],[w,h],[0,h]],float)
def rotate(points,a):
    return np.asarray(points)@np.array([[math.cos(a),math.sin(a)],[-math.sin(a),math.cos(a)]])
def validate(source,preflight,report_path):
    lab=ROOT/'godot-lab';rig=lab/'rig';s=json.loads((rig/'rig_spec.json').read_text());m=json.loads((rig/'mesh_spec.json').read_text());catalog=json.loads((rig/'combat_manifest.json').read_text());scene=(rig/'astra_rig.tscn').read_text();by={b['id']:b for b in s['bones']};root=s['bones'][0]['global_px'];weapon=s['weapon'];
    check(len(catalog['clips'])==11 and len(m)==22 and len(by)==29 and len(s['layers'])==41,'counts')
    check(weapon['rest_angle_deg']==-115 and catalog['weapon_rest_deg']==-115,'hotfix orientation')
    for name,h in s['texture_sha256'].items():check(sha(rig/'textures'/name)==h,name)
    for id,r in catalog['vfx'].items():check(sha(rig/'vfx'/f'{id}.png')==r['sha256'],id)
    check(len(catalog['vfx'])==5,'effect count')
    meshes=[(id,np.array(x['vertices']),np.array(x['triangles']),np.array(x['weights']),x['bone_ids']) for id,x in m.items()]
    mesh_area={id:area(v,t) for id,v,t,w,ids in meshes}; rigid=[r for r in s['layers'] if r['id'] not in m]; weapon_rect=rect(*weapon['dimensions_px'])-weapon['grip_pivot_px']; glove_rect=rect(*weapon['armed_hand']['size_px'])-weapon['armed_hand']['wrist_local_px'];results={};overall_min=np.array([np.inf,np.inf]);overall_max=-overall_min; sample_count=0;cue_count=0
    for id,c in catalog['clips'].items():
        frames=c['frames'];times=[f['t'] for f in frames];d=c['duration'];check(times[0]==0 and times[-1]==d and all(a<b for a,b in zip(times,times[1:])),id+' key times');check(all(f['angles_deg'].keys()<=by.keys() for f in frames),id+' bone ids');check(all(0<=e['t']<=d for e in c['cues']) and c['cues']==sorted(c['cues'],key=lambda x:x['t']),id+' cues');cue_count+=len(c['cues']);check(all(e['id'] in catalog['vfx'] and 0<=e['start']<e['peak']<e['end']<=d for e in c['fx']),id+' fx times')
        if c['loop']:check({k:v for k,v in frames[0].items() if k!='t'}=={k:v for k,v in frames[-1].items() if k!='t'},id+' seam')
        # Match the serialized engine track payload to the source catalog, not just counts.
        block=scene.split(f'[sub_resource type="Animation" id="combat_{id}"]\n')[1].split('\n[sub_resource',1)[0];check(re.search(r'(?m)^length = (.+)$',block) is not None,id+' duration');check(abs(float(re.search(r'(?m)^length = (.+)$',block).group(1))-d)<1e-8,id+' serialized duration');check(f'loop_mode = {int(c["loop"])}' in block,id+' serialized loop');tracks=re.findall(r'(?m)^tracks/(\d+)/path = NodePath\("([^"]+)"\)$',block);check(len(tracks)==catalog['tracks_per_clip']==41,id+' track count')
        expected={s['bone_paths'][k]+':rotation':(times,[math.radians(f['angles_deg'].get(k,0)) for f in frames]) for k in by};expected[s['bone_paths']['root']+':position']=(times,[np.array(root)+f['root_offset_px'] for f in frames]);expected[s['weapon_mount']+':rotation']=(times,[math.radians(f['weapon_deg']) for f in frames]);
        for fx,r in catalog['vfx'].items():
            keys=effect_keys(c,fx);ts=[t for t,_ in keys];expected[r['path']+':modulate']=(ts,[[1,1,1,a] for _,(a,sc) in keys]);expected[r['path']+':scale']=(ts,[[r['base_scale']*sc]*2 for _,(a,sc) in keys])
        check(set(path for _,path in tracks)==expected.keys(),id+' paths')
        for i,path in tracks:
            line=re.search(rf'(?m)^tracks/{i}/keys = (.+)$',block).group(1);t,values=expected[path];ts=np.fromstring(re.search(r'"times": PackedFloat32Array\(([^)]*)\)',line).group(1),sep=',');raw=line.split('"values": [',1)[1].rsplit(']',1)[0];v=np.array(values);actual=np.fromstring(raw,sep=',') if v.ndim==1 else np.array([np.fromstring(a,sep=',') for a in re.findall(r'(?:Color|Vector2)\(([^)]*)\)',raw)]);check(np.allclose(ts,t,atol=1e-8) and np.allclose(actual,v,atol=1e-8),id+' serialized '+path)
            check(f'tracks/{i}/interp = 1' in block and f'tracks/{i}/loop_wrap = false' in block,id+' linear interpolation')
        samples=sorted(set(round(float(x),9) for x in np.r_[np.arange(0,d,1/60),d,times,[e['t'] for e in c['cues']],[e[x] for e in c['fx'] for x in ('start','peak','end')]]));sample_count+=len(samples)
        inv=comp=0;minimum=100.;maximum=0.;worst='';clip_min=np.array([np.inf,np.inf]);clip_max=-clip_min;grip_error=0.;blade_span=[]
        for t in samples:
            angles,shift,wa=interpolate(c,t);pose=fk(s['bones'],angles);bounds=[]
            for n,v,tri,W,ids in meshes:
                pts=transform(v,ids,W,pose,by)+shift;ratios=area(pts,tri)/mesh_area[n];check(np.all(np.isfinite(pts)),id+' finite');inv+=int((ratios<=0).sum());comp+=int((ratios<.35).sum());r=float(ratios.min());maximum=max(maximum,float(ratios.max()));
                if r<minimum:minimum=r;worst=n
                bounds.append(pts)
            for r in rigid:
                if c['armed'] and r['id']==weapon['armed_hand']['replaces']:continue
                p=rect(*r['size_px'])+r['origin_px'];bounds.append(transform(p,[r['bone']],np.ones((4,1)),pose,by)+shift)
            hx,hy,ha=pose['hand_near'];sx,sy,sa=pose[weapon['socket']];grip=np.array([sx,sy])+shift;hand=np.array([hx,hy])+shift+rotate([44,25],ha);grip_error=max(grip_error,float(np.linalg.norm(grip-hand)))
            if c['armed']:
                bounds.extend([rotate(glove_rect,ha)+[hx,hy]+shift,rotate(weapon_rect*weapon['preview_scale'],sa+math.radians(wa))+grip]);blade_span.append(float((sa+math.radians(wa))*180/math.pi))
            for fx,r in catalog['vfx'].items():
                alpha,sc=effect_at(c,fx,t)
                if alpha>1e-5:bounds.append((rect(*r['size_px'])-np.array(r['size_px'])/2)*r['base_scale']*sc+r['position_px'])
            pts=np.concatenate(bounds);clip_min=np.minimum(clip_min,pts.min(0));clip_max=np.maximum(clip_max,pts.max(0))
        check(inv==0 and comp==0,id+' mesh deformation');check(grip_error<1e-6,id+' grip');overall_min=np.minimum(overall_min,clip_min);overall_max=np.maximum(overall_max,clip_max)
        results[id]={'duration_s':d,'sampled_poses':len(samples),'keyframes':len(frames),'cue_count':len(c['cues']),'inverted_triangle_samples':inv,'compressed_below_35pct_samples':comp,'min_area_ratio':round(minimum,6),'max_area_ratio':round(maximum,6),'worst_layer':worst,'max_grip_error_px':grip_error,'bounds_px':[clip_min.tolist(),clip_max.tolist()]}
    # Verify fixed viewport for full rectangle envelopes (conservative, includes transparent margins).
    lab_text=(lab/'lab.tscn').read_text();stage=lab_text.split('[node name="Stage"')[1].split('[node',1)[0];p=np.fromstring(re.search(r'position = Vector2\(([^)]*)\)',stage).group(1),sep=',');scale=np.fromstring(re.search(r'scale = Vector2\(([^)]*)\)',stage).group(1),sep=',');screen_min=overall_min*scale+p;screen_max=overall_max*scale+p;check(np.all(screen_min>=[24,76]) and np.all(screen_max<=[899,866]),f'viewport {screen_min} {screen_max}');
    old=source/'godot-lab/rig';check(sha(old/'astra_rig.tscn')==catalog['source_scene_sha256'] and sha(old/'rig_spec.json')==catalog['source_rig_spec_sha256'] and sha(old/'mesh_spec.json')==catalog['source_mesh_spec_sha256'],'source provenance');check((old/'rig_spec.json').read_bytes()==(rig/'rig_spec.json').read_bytes() and (old/'mesh_spec.json').read_bytes()==(rig/'mesh_spec.json').read_bytes(),'identical geometry spec');
    for name,h in s['texture_sha256'].items():check(sha(old/'textures'/name)==h,'source texture '+name)
    # All existing node blocks and animations identical, except library linkage and newly appended FX nodes.
    old_scene=(old/'astra_rig.tscn').read_text();old_nodes=old_scene[old_scene.index('[node '):old_scene.index('[node name="AnimationPlayer"')];new_nodes=scene[scene.index('[node '):scene.index('[node name="VFX_')];check(old_nodes==new_nodes,'inherited node definitions')
    for id,r in catalog['vfx'].items():check(sha(preflight/'candidates/solar_vfx_atlas'/r['source'])==r['sha256'],'source effect '+id)
    with tempfile.TemporaryDirectory() as td:
        out=Path(td);subprocess.run([sys.executable,str(ROOT/'tools/build_batch07.py'),'--source',str(source),'--preflight',str(preflight),'--out',str(out)],check=True,stdout=subprocess.DEVNULL)
        for path in ['godot-lab/rig/astra_rig.tscn','godot-lab/rig/combat_manifest.json','godot-lab/rig/astra_rig.gd','godot-lab/lab.gd','godot-lab/lab.tscn','godot-lab/tests/test_combat.gd']:check(sha(out/path)==sha(ROOT/path),'deterministic '+path)
    report={'clips':len(results),'loops':sum(c['loop'] for c in catalog['clips'].values()),'total_duration_s':round(sum(c['duration'] for c in catalog['clips'].values()),3),'native_tracks':len(results)*catalog['tracks_per_clip'],'timeline_cues':cue_count,'samples':sample_count,'minimum_area_ratio':min(x['min_area_ratio'] for x in results.values()),'maximum_area_ratio':max(x['max_area_ratio'] for x in results.values()),'inverted_triangle_samples':sum(x['inverted_triangle_samples'] for x in results.values()),'compressed_below_35pct_samples':sum(x['compressed_below_35pct_samples'] for x in results.values()),'viewport_envelope_px':[screen_min.tolist(),screen_max.tolist()],'source_and_rebuild_verified':True,'godot_runtime_executed':False,'per_clip':results};
    if report_path:dump(report_path,report)
    print('PASS:',len(results),'clips;',report['native_tracks'],'serialized tracks;',cue_count,'cues;',sample_count,'CPU sampled poses; zero inverted/compressed triangles')
    print('PASS: inherited mesh/bones/textures, VFX provenance, deterministic rebuild, viewport and grip')
    print('OPEN: Godot runtime/GPU, anatomy seams, foot sliding, artistic motion, gameplay integration')
    print(json.dumps({k:v for k,v in report.items() if k!='per_clip'},indent=2))
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--source',type=Path,default=ROOT.parent/'batch-06');p.add_argument('--preflight',type=Path,default=ROOT.parent/'batch-03-preflight');p.add_argument('--report',type=Path);a=p.parse_args();validate(a.source,a.preflight,a.report)
