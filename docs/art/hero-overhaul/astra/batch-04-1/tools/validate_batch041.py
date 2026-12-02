"""Persisted texture verification and deterministic affine articulation diagnostics.
This is not a mesh, Godot runtime, or a visual approval test.
"""
from pathlib import Path
import argparse, json, hashlib, math
import numpy as np
from PIL import Image, ImageDraw
ROOT=Path(__file__).resolve().parents[1]
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def T(x,y): return np.array([[1.,0.,x],[0.,1.,y],[0.,0.,1.]])
def R(angle):
    c,s=np.cos(np.deg2rad(angle)),np.sin(np.deg2rad(angle));return np.array([[c,-s,0.],[s,c,0.],[0.,0.,1.]])
def S(s):return np.diag([s,s,1.])
def apply(m,p):return (m@np.array([*p,1.]))[:2]
def render_layer(im,matrix,size):
    inv=np.linalg.inv(matrix);return im.transform(size,Image.Transform.AFFINE,tuple(inv[:2].ravel()),resample=Image.Resampling.BICUBIC)
def main(root,previous,preflight,report_dir):
    m=json.loads((root/'assembly_manifest.json').read_text()); source=preflight/'normalized/astra_combat_base.png';assert sha(source)==m['source_sha256'];assert sha(previous/'assembly_manifest.json')==m['previous_manifest_sha256']
    canvas=tuple(m['canvas_px']); base=np.array(Image.open(source).convert('RGBA'));visible=base[:,:,3]>0
    layers=sorted(m['layers'],key=lambda r:r['z_index']);bones={b['id']:b for b in m['bones']};assert len(bones)==29 and len(layers)==25
    assert len({r['id'] for r in layers})==len(layers)==len({r['z_index'] for r in layers});assert not any(r['id']=='body_residual' for r in layers)
    assert not (root/'layers/body_residual.png').exists();assert m['quality']['residual_pixels']==0
    assert sum(r['pixels'] for r in m['residual_assignment'])==12239;assert sum(r['visible_pixels'] for r in layers)==int(visible.sum())
    images={};rest=Image.new('RGBA',canvas)
    for r in layers:
        f=root/r['file'];assert sha(f)==r['sha256'];im=Image.open(f);assert im.mode=='RGBA' and list(im.size)==r['size_px'];assert r['bone'] in bones
        assert r['pivot_global_px']==bones[r['bone']]['global_px'];assert [x+y for x,y in zip(r['origin_px'],r['pivot_local_px'])]==r['pivot_global_px']
        x,y=r['origin_px'];assert 0<=x and 0<=y and x+im.width<=canvas[0] and y+im.height<=canvas[1]
        rest.alpha_composite(im,(x,y));images[r['id']]=im
    actual=np.array(rest);assert np.array_equal(actual[:,:,3],base[:,:,3]) and np.array_equal(actual[visible],base[visible]);assert np.array_equal(actual,np.array(Image.open(root/'qa/recomposed_rest.png')))
    for b in bones.values():
        p=bones[b['parent']]['global_px'] if b['parent'] else [0,0];assert [x-y for x,y in zip(b['global_px'],p)]==b['parent_offset_px']
    sword=m['weapon']; f=root/sword['file'];assert sha(f)==sword['sha256'];weapon=Image.open(f).convert('RGBA');assert list(weapon.size)==sword['dimensions_px'];assert 0<=sword['grip_pivot_px'][0]<weapon.width and 0<=sword['grip_pivot_px'][1]<weapon.height
    assert bones[sword['socket']]['parent']=='hand_near'
    variant=sword['armed_hand']; f=root/variant['file']; assert sha(f)==variant['sha256']; armed_hand=Image.open(f).convert('RGBA'); assert list(armed_hand.size)==variant['size_px']
    assert sha(preflight/'candidates/anatomical_atlas'/variant['source_candidate'])==variant['source_sha256']
    hand_record=next(r for r in layers if r['id']==variant['replaces']); assert [x+y for x,y in zip(hand_record['origin_px'],variant['wrist_local_px'])]==bones['hand_near']['global_px']; assert [x+y for x,y in zip(hand_record['origin_px'],variant['grip_local_px'])]==bones[sword['socket']]['global_px']
    assert armed_hand.getchannel('A').getpixel(tuple(map(int,variant['grip_local_px'])))>127
    atlas=json.loads((previous/'references/atlas_semantic_index.json').read_text());assert len(atlas)==85
    for item in atlas:assert sha(preflight/'candidates/anatomical_atlas'/item['candidate'])==item['sha256']
    # Independent FK transform test. Joint distances preserved; no IK/weight painting.
    def matrices(angles):
        result={};active=set()
        def solve(id):
            if id in result:return result[id]
            assert id not in active,'bone cycle';active.add(id)
            b=bones[id];x,y=b['global_px'];parent=solve(b['parent']) if b['parent'] else np.eye(3)
            result[id]=parent@T(x,y)@R(angles.get(id,0))@T(-x,-y);active.remove(id);return result[id]
        for id in bones:solve(id)
        return result
    cases=[('rest_weapon',{}),('near_elbow_flex',{'forearm_near':-18}),('near_elbow_extend',{'forearm_near':18}),('far_elbow_flex',{'forearm_far':-18}),('shoulder_guard',{'upper_arm_near':-12,'forearm_near':-12,'upper_arm_far':12}),('near_knee',{'shin_near':12,'foot_near':-7}),('far_knee',{'shin_far':-12,'foot_far':8}),('head_cloth',{'head':5,'cloth_near_root':-5,'cloth_far_root':5}),('combined_guard',{'upper_arm_near':-10,'forearm_near':-15,'hand_near':8,'upper_arm_far':8,'forearm_far':-8,'thigh_near':5,'shin_near':-8,'head':-4})]
    size=(2200,2200);offset=T(400,330);report_dir.mkdir(parents=True,exist_ok=True);qa=[]; thumbs=[]
    for name,angles in cases:
        mats=matrices(angles);max_error=0.;max_socket=0.
        for id,b in bones.items():
            if b['parent']:
                pos=apply(mats[id],b['global_px']); expected=apply(mats[b['parent']],b['global_px']);max_error=max(max_error,float(np.linalg.norm(pos-expected)))
                p=bones[b['parent']]['global_px'];pos_parent=apply(mats[b['parent']],p);dist=np.linalg.norm(np.array(b['global_px'])-p);max_error=max(max_error,abs(float(np.linalg.norm(pos-pos_parent)-dist)))
        assert max_error<1e-8
        pose=Image.new('RGBA',size);socket=bones[sword['socket']]['global_px'];gx,gy=sword['grip_pivot_px'];wm=offset@mats[sword['socket']]@T(*socket)@R(sword['rest_angle_deg'])@S(sword['preview_scale'])@T(-gx,-gy)
        max_socket=float(np.linalg.norm(apply(wm,(gx,gy))-apply(offset@mats[sword['socket']],socket)));assert max_socket<1e-8
        # Sword source is vertical, blade toward +Y. Verify world-facing +X, not just grip coincidence.
        tip=np.asarray(sword['blade_tip_px'],dtype=float); assert 0<=tip[0]<weapon.width and gy<tip[1]<weapon.height
        direction=apply(wm,tip)-apply(wm,(gx,gy)); forward=np.asarray(sword['forward_axis_px'],dtype=float)
        forward_cosine=float(np.dot(direction,forward)/(np.linalg.norm(direction)*np.linalg.norm(forward)))
        assert forward_cosine>=sword['min_forward_cosine'], (name,forward_cosine)
        assert direction[1]<0, (name,'blade not elevated')
        weapon_drawn=False
        # Insert sword behind near hand, in front of other body layers at same hand ordering.
        for r in layers:
            if r['id']=='hand_near':pose.alpha_composite(render_layer(weapon,wm,size));weapon_drawn=True
            pose.alpha_composite(render_layer(armed_hand if r['id']==variant['replaces'] else images[r['id']],offset@mats[r['bone']]@T(*r['origin_px']),size))
        assert weapon_drawn and pose.getbbox();alpha=pose.getchannel('A');bbox=alpha.getbbox();edge=bool(bbox[0]==0 or bbox[1]==0 or bbox[2]==size[0] or bbox[3]==size[1]);
        # Visual review is intentionally separate from math pass. Record clipping rather than hide it.
        bg=Image.new('RGBA',size,'#34343d');bg.alpha_composite(pose);d=ImageDraw.Draw(bg);x,y=apply(offset@mats[sword['socket']],socket);d.ellipse((x-7,y-7,x+7,y+7),outline='#41e5ff',width=3);bg.convert('RGB').resize((550,550)).save(report_dir/(name+'.jpg'),quality=91);thumbs.append((name,bg.convert('RGB').resize((550,550))))
        if name in ('near_elbow_flex','far_knee','combined_guard'):
            bg.convert('RGB').save(report_dir/(name+'_detail.jpg'),quality=94)
        qa.append({'case':name,'angles_deg':angles,'max_fk_error_px':max_error,'weapon_grip_alignment_error_px':max_socket,'weapon_forward_cosine':forward_cosine,'weapon_direction_px':direction.tolist(),'blade_elevation_deg':float(np.degrees(np.arctan2(-direction[1],direction[0]))),'armed_hand_variant':variant['file'],'frame_clipped':edge,'visual_status':'requires_human_review','render':name+'.jpg'})
    sheet=Image.new('RGB',(1650,3*580),'#24242d');d=ImageDraw.Draw(sheet)
    for i,(name,img) in enumerate(thumbs):x=i%3*550;y=i//3*580;sheet.paste(img,(x,y+30));d.text((x+10,y+9),name,fill='white')
    sheet.save(report_dir/'joint_test_contact_sheet.jpg',quality=93)
    report={'status':'numeric_pass_visual_gate_open','visible_pixels':int(visible.sum()),'exact_rest_rgba':True,'body_layers':len(layers),'bones':len(bones),'verified_atlas_candidates':len(atlas),'residual_pixels':0,'reassigned_pixels':12239,'provisional_underlap_pixels':m['quality']['hidden_underlap_pixels'],'material_counts':{v:sum(r['material']==v for r in layers) for v in sorted({r['material'] for r in layers})},'cases':qa,'godot_tested':False,'mesh_tested':False,'hidden_anatomy_certified':False}
    assert not any(r['frame_clipped'] for r in qa),'motion frame clipping'
    (report_dir/'validation_report.json').write_text(json.dumps(report,indent=2)+'\n'); print('PASS: exact rest, texture hashes, 85 atlas hashes, 29-bone FK, 9 pose, weapon transform and forward orientation checks');print('OPEN: visual anatomy, mixed layers, hidden reconstruction, real grasp and mesh/Godot tests');print('clipped cases:',[r['case'] for r in qa if r['frame_clipped']])
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--previous',type=Path,default=ROOT.parent/'batch-04');p.add_argument('--preflight',type=Path,default=ROOT.parent/'batch-03-preflight');p.add_argument('--root',type=Path,default=ROOT);p.add_argument('--report-dir',type=Path,default=ROOT/'qa'/'motion');a=p.parse_args();main(a.root,a.previous,a.preflight,a.report_dir)
