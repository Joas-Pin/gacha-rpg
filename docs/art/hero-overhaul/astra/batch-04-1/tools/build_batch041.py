"""Refine registered Astra cutouts without changing the approved visible source.
Hidden pixels are only joint-specific, nearest-visible-color underlap estimates.
"""
from pathlib import Path
import argparse, hashlib, json
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import label, distance_transform_edt

ROOT = Path(__file__).resolve().parents[1]
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def write_json(p,obj): p.write_text(json.dumps(obj,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
def polygon(shape, pts):
    im=Image.new('1',(shape[1],shape[0])); ImageDraw.Draw(im).polygon(pts,fill=1); return np.asarray(im,dtype=bool)

def create_armed_hand(out, preflight):
    # Authored placement: candidate 050 is a closed purple glove, viewed obliquely.
    # Retain the original wrist cuff and replace only the open fingers in armed previews.
    source=preflight/'candidates/anatomical_atlas/anatomical_atlas_candidate_050.png'
    hand=Image.open(out/'layers/hand_near.png').convert('RGBA')
    fist=Image.open(source).convert('RGBA')
    # Source cuff center (29, 7), knuckle/grip center (31, 48).
    # Register to the combat hand wrist (26, 23) and grip (70, 48) in local coordinates.
    a=np.array([29.,7.]); b=np.array([31.,48.]); c=np.array([26.,23.]); d=np.array([70.,48.]);
    u=b-a; v=d-c; scale=np.linalg.norm(v)/np.linalg.norm(u)
    angle=np.arctan2(v[1],v[0])-np.arctan2(u[1],u[0]); co,si=np.cos(angle),np.sin(angle)
    M=scale*np.array([[co,-si],[si,co]]); trans=c-M@a
    inv=np.linalg.inv(M); affine=np.column_stack((inv,-inv@trans))
    # Padded canvas keeps the original layer origin/pivot unchanged.
    size=(150,120)
    glove=fist.transform(size,Image.Transform.AFFINE,tuple(affine.ravel()),resample=Image.Resampling.BICUBIC)
    cuffmask=Image.new('L',hand.size); ImageDraw.Draw(cuffmask).polygon([(0,0),(50,0),(57,18),(48,28),(34,36),(26,50),(22,65),(30,79),(39,82),(29,88),(0,88)],fill=255)
    cuff=hand.copy(); cuff.putalpha(Image.fromarray(np.minimum(np.array(hand.getchannel('A')),np.array(cuffmask))))
    combined=Image.new('RGBA',size); combined.alpha_composite(glove); combined.alpha_composite(cuff)
    f=out/'layers/hand_near_armed.png'; combined.save(f,optimize=True)
    return {'file':'layers/hand_near_armed.png','sha256':sha(f),'size_px':list(size),'source_candidate':'anatomical_atlas_candidate_050.png','source_sha256':sha(source),'replaces':'hand_near','wrist_local_px':c.tolist(),'grip_local_px':d.tolist(),'source_wrist_px':a.tolist(),'source_grip_px':b.tolist(),'status':'closed_glove_variant_visual_review_required'}

def build(previous, preflight, out):
    for name in ('layers','qa'): (out/name).mkdir(parents=True,exist_ok=True)
    prior=json.loads((previous/'assembly_manifest.json').read_text())
    source=preflight/'normalized/astra_combat_base.png'
    assert sha(source)==prior['source_sha256']
    base=Image.open(source).convert('RGBA'); a=np.array(base); H,W=a.shape[:2]; visible=a[:,:,3]>0; shape=(H,W)
    old=sorted(prior['layers'],key=lambda r:-r['z_index']); claimed=np.zeros(shape,bool); masks={}
    for r in old:
        f=previous/r['file']; assert sha(f)==r['sha256']; im=Image.open(f).convert('RGBA'); x,y=r['origin_px']; w,h=im.size
        mask=np.zeros(shape,bool); mask[y:y+h,x:x+w]=np.asarray(im.getchannel('A'))>0
        mask &= ~claimed & visible; assert int(mask.sum())==r['visible_pixels'],r['id']
        masks[r['id']]=mask; claimed|=mask
    assert np.array_equal(claimed,visible)
    res=masks.pop('body_residual'); cc,n=label(res,np.ones((3,3),dtype=int)); assert n==11 and int(res.sum())==12239
    # Hand-reviewed components: connected-component numbering is bound to the source hash.
    # Large fragment 3 crosses the left edge of the greave; trace that edge on the full-resolution base.
    greave=polygon(shape,[(430,929),(409,959),(380,990),(338,1028),(315,1057),(290,1085),(279,1110),(281,1143),(263,1187),(243,1225),(225,1268),(190,1320),(550,1320),(550,920)])
    allocation={1:'cloth_near',2:'cloth_near',4:'knee_far',5:'knee_far',6:'cloth_near',7:'shin_far',8:'foot_far',9:'cloth_far',10:'cloth_near',11:'foot_far'}
    audit=[]
    for i in range(1,n+1):
        region=cc==i
        groups=[('shin_near',region&greave),('cloth_near',region&~greave)] if i==3 else [(allocation[i],region)]
        for dest,mask in groups:
            assert not np.any(mask&masks[dest]); masks[dest]|=mask
            if mask.any(): audit.append({'component':i,'assigned_to':dest,'pixels':int(mask.sum()),'method':'manual edge trace' if i==3 else 'visual region assignment'})
    assert sum(x['pixels'] for x in audit)==int(res.sum())
    assert np.array_equal(np.sum(np.stack(list(masks.values())),axis=0),visible.astype(int))
    # Pixel positions from inspection of approved 1024x1536 combat art. Hidden joints are estimates.
    revised={'root':(664,1510),'pelvis':(660,690),'spine':(653,607),'chest':(658,459),'neck':(654,340),'head':(650,319),
      'upper_arm_near':(536,371),'forearm_near':(414,475),'hand_near':(470,543),
      'upper_arm_far':(730,446),'forearm_far':(785,553),'hand_far':(887,611),
      'thigh_near':(604,740),'shin_near':(484,968),'foot_near':(239,1376),
      'thigh_far':(743,736),'shin_far':(848,980),'foot_far':(867,1307),
      'hair_root':(581,180),'hair_mid':(355,447),'hair_tip':(124,686),'ribbon_root':(566,124),'ribbon_tip':(409,251),
      'cloth_near_root':(535,713),'cloth_near_tip':(127,1292),'cloth_far_root':(720,725),'cloth_far_tip':(576,1296),
      'weapon_socket':(514,568),'halo':(640,110)}
    assert set(revised)=={b['id'] for b in prior['bones']}
    bones=[]
    for b in prior['bones']:
        p=np.array(revised[b['id']]); q=np.array(revised[b['parent']]) if b['parent'] else np.zeros(2,int)
        bones.append({**b,'global_px':p.tolist(),'parent_offset_px':(p-q).tolist(),'previous_global_px':b['global_px'],'status':'reviewed_estimate_not_anatomically_certified'})
    # Per-layer underlap radius around actual joint(s), only beneath opaque approved foreground.
    # This cannot restore hidden anatomy. It is a conservative motion-test proxy.
    specs={
      'ribbon':(16,['ribbon_root']), 'head':(22,['head','neck']), 'hand_near':(14,['hand_near']), 'hand_far':(14,['hand_far']),
      'forearm_near':(30,['forearm_near','hand_near']), 'forearm_far':(25,['forearm_far','hand_far']),
      'upper_arm_near':(32,['upper_arm_near','forearm_near']), 'upper_arm_far':(28,['upper_arm_far','forearm_far']),
      'neck_collar':(22,['neck','head']), 'tabard_front':(18,['cloth_near_root']),
      'foot_near':(24,['foot_near']), 'foot_far':(24,['foot_far']), 'shin_near':(36,['shin_near','foot_near']), 'shin_far':(32,['shin_far','foot_far']),
      'thigh_near':(35,['thigh_near','shin_near']), 'thigh_far':(32,['thigh_far','shin_far']),
      'torso':(24,['chest','spine','upper_arm_near','upper_arm_far','neck']), 'cloth_near':(25,['cloth_near_root','thigh_near']),
      'cloth_far':(25,['cloth_far_root','thigh_far']), 'hair_back':(28,['hair_root','head','neck'])}
    yy,xx=np.ogrid[:H,:W]; higher=np.zeros(shape,bool); records=[]
    for r in old:
        name=r['id'];
        if name=='body_residual': continue
        mask=masks[name]; rgba=np.zeros_like(a); rgba[mask]=a[mask]; overlap=np.zeros(shape,bool)
        if name in specs:
            radius,joints=specs[name]; region=np.zeros(shape,bool)
            for j in joints:
                x,y=revised[j]; region|=((xx-x)**2+(yy-y)**2 <= (radius*3)**2)
            dist,nearest=distance_transform_edt(~mask,return_indices=True)
            overlap=(dist<=radius)&higher&region
            rgba[overlap,:3]=a[nearest[0][overlap],nearest[1][overlap],:3]; rgba[overlap,3]=255
        higher|=mask&(a[:,:,3]==255)
        im=Image.fromarray(rgba); box=im.getbbox(); crop=im.crop(box); f=out/'layers'/f'{name}.png'; crop.save(f,optimize=True)
        pivot=np.array(revised[r['bone']]); # keep all layer attachments aligned to bone pivots
        material=('soft_mesh_candidate' if name.startswith(('hair','cloth','tabard','ribbon')) else 'mixed_requires_artist_split' if r['material']=='mixed_review' else 'rigid_candidate')
        records.append({**r,'origin_px':list(box[:2]),'size_px':list(crop.size),'pivot_global_px':pivot.tolist(),'pivot_local_px':(pivot-np.array(box[:2])).tolist(),'visible_pixels':int(mask.sum()),'provisional_underlap_pixels':int(overlap.sum()),'material':material,'sha256':sha(f),'status':'registered_prototype_motion_review'})
    weapon_src=previous/prior['weapon']['file']; assert sha(weapon_src)==prior['weapon']['sha256']; (out/'layers/solar_longsword.png').write_bytes(weapon_src.read_bytes())
    comp=Image.new('RGBA',(W,H))
    for r in sorted(records,key=lambda r:r['z_index']): comp.alpha_composite(Image.open(out/r['file']).convert('RGBA'),tuple(r['origin_px']))
    c=np.array(comp); assert np.array_equal(a[:,:,3],c[:,:,3]); assert np.array_equal(a[visible],c[visible]); comp.save(out/'qa/recomposed_rest.png')
    # Residual reassignment diagnostic, not artistic redraw.
    rgb=a.copy(); colors={'cloth_near':(50,220,110),'cloth_far':(70,170,255),'shin_near':(255,175,30),'knee_far':(255,100,110),'shin_far':(250,200,70),'foot_far':(220,100,255)}
    for name,color in colors.items():
        m=res&masks[name]; rgb[m,:3]=(rgb[m,:3]*.35+np.array(color)*.65).astype('uint8')
    preview=Image.new('RGBA',base.size,'#303039');preview.alpha_composite(Image.fromarray(rgb));d=ImageDraw.Draw(preview)
    for b in bones:
        x,y=b['global_px'];d.ellipse((x-4,y-4,x+4,y+4),fill='white',outline='black',width=1)
        if b['parent']:
            px,py=revised[b['parent']];d.line((px,py,x,y),fill=(80,230,255,255),width=2)
    preview.convert('RGB').resize((768,1152)).save(out/'qa/refinement_landmarks.jpg',quality=93)
    weapon={**prior['weapon'],'grip_pivot_px':[341,290],'preview_scale':0.52,'rest_angle_deg':-115,'blade_tip_px':[341,2040],'forward_axis_px':[1,0],'min_forward_cosine':0.5,'status':'upward forward guard; closed glove variant requires visual review'}
    weapon['armed_hand']=create_armed_hand(out,preflight)
    manifest={**prior,'status':'refined_registered_prototype_not_rig_ready','previous_manifest_sha256':sha(previous/'assembly_manifest.json'),'layers':records,'bones':bones,'weapon':weapon,'quality':{**prior['quality'],'residual_pixels':0,'reassigned_pixels':int(res.sum()),'hidden_underlap_pixels':sum(r['provisional_underlap_pixels'] for r in records),'full_hidden_anatomy_reconstruction':False,'motion_qa':False,'godot_tested':False},'residual_assignment':audit}
    write_json(out/'assembly_manifest.json',manifest)
    print('PASS rest reconstruction:',len(records),'body layers;',int(res.sum()),'reassigned pixels;',manifest['quality']['hidden_underlap_pixels'],'provisional underlap pixels')

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--previous',type=Path,default=ROOT.parent/'batch-04');p.add_argument('--preflight',type=Path,default=ROOT.parent/'batch-03-preflight');p.add_argument('--out',type=Path,default=ROOT);a=p.parse_args();build(a.previous,a.preflight,a.out)
