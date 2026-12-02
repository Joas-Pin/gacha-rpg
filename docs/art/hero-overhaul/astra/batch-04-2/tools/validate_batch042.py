"""Verify exact visible rest, per-parent material coverage, V2 weapon and FK.
Motion renders are diagnostics only; no claim of anatomical or mesh certification.
"""
from pathlib import Path
import argparse,json,hashlib,math
import numpy as np
from PIL import Image,ImageDraw
ROOT=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def T(x,y):return np.array([[1.,0.,x],[0.,1.,y],[0.,0.,1.]])
def R(a):
 c,s=np.cos(np.deg2rad(a)),np.sin(np.deg2rad(a));return np.array([[c,-s,0.],[s,c,0.],[0.,0.,1.]])
def apply(m,p):return (m@np.array([*p,1.]))[:2]
def draw_transformed(dst,im,m):
 corners=np.array([apply(m,p) for p in [(0,0),(im.width,0),(0,im.height),(im.width,im.height)]])
 lo=np.floor(corners.min(0)-4).astype(int);hi=np.ceil(corners.max(0)+4).astype(int)
 x,y=np.maximum(lo,0);xb,yb=np.minimum(hi,[dst.width,dst.height]);assert xb>x and yb>y
 inv=np.linalg.inv(m)@T(x,y);tile=im.transform((int(xb-x),int(yb-y)),Image.Transform.AFFINE,tuple(inv[:2].ravel()),resample=Image.Resampling.BICUBIC);dst.alpha_composite(tile,(int(x),int(y)))
def load(root,m):
 images={}; comp=Image.new('RGBA',tuple(m['canvas_px']));records=sorted(m['layers'],key=lambda r:r['z_index']);ids=set()
 for r in records:
  p=root/r['file'];assert sha(p)==r['sha256'],r['id'];im=Image.open(p);assert im.mode=='RGBA' and list(im.size)==r['size_px'];assert r['id'] not in ids;ids.add(r['id']);x,y=r['origin_px'];assert 0<=x and 0<=y and x+im.width<=comp.width and y+im.height<=comp.height
  assert [x+r['pivot_local_px'][0],y+r['pivot_local_px'][1]]==r['pivot_global_px'];comp.alpha_composite(im,(x,y));images[r['id']]=im
 return records,images,np.array(comp)
def main(root,previous,preflight,qa):
 m=json.loads((root/'assembly_manifest.json').read_text());old=json.loads((previous/'assembly_manifest.json').read_text());assert sha(previous/'assembly_manifest.json')==m['previous_manifest_sha256'];assert m['bones']==old['bones'] and m['weapon']==old['weapon'];assert m['weapon']['rest_angle_deg']==-115
 src=preflight/'normalized/astra_combat_base.png';assert sha(src)==m['source_sha256'];base=np.array(Image.open(src).convert('RGBA'));v=base[:,:,3]>0
 old_layers,old_im,old_rest=load(previous,old);layers,images,rest=load(root,m);assert np.array_equal(rest,old_rest);assert np.array_equal(rest[:,:,3],base[:,:,3]) and np.array_equal(rest[v],base[v]);assert np.array_equal(rest,np.array(Image.open(root/'qa/recomposed_rest.png')))
 assert len(old_layers)==25 and len(layers)==41;assert sum(r['visible_pixels'] for r in layers)==int(v.sum());assert len({r['z_index'] for r in layers})==len(layers);assert all(not r['material'].startswith('mixed') for r in layers)
 assert set(r['parent_layer'] for r in layers)==set(r['id'] for r in old_layers)
 H,W=base.shape[:2];claimed=np.zeros((H,W),bool);opaque=np.zeros((H,W),bool);parent_checks=[]
 # Check that no two material groups claim the same parent pixel and every original visible pixel is unchanged.
 for parent in sorted(old_layers,key=lambda r:-r['z_index']):
  x,y=parent['origin_px'];im=np.array(old_im[parent['id']]);h,w=im.shape[:2];orig=np.zeros_like(base);orig[y:y+h,x:x+w]=im;origmask=orig[:,:,3]>0;vis=origmask&~claimed
  members=[r for r in layers if r['parent_layer']==parent['id']];owner=np.zeros((H,W),np.uint8);new=np.zeros_like(base)
  for r in members:
   xx,yy=r['origin_px'];a=np.array(images[r['id']]);hh,ww=a.shape[:2];mask=a[:,:,3]>0;owner[yy:yy+hh,xx:xx+ww]+=mask.astype(np.uint8);local=new[yy:yy+hh,xx:xx+ww];local[mask]=a[mask];assert r['bone']==parent['bone'] and r['pivot_global_px']==parent['pivot_global_px']
  assert owner.max()<=1;assert np.array_equal(new[vis],orig[vis]);assert np.all(owner[origmask]>0);added=(owner>0)&~origmask;assert not np.any(added&~opaque);assert int(vis.sum())==sum(r['visible_pixels'] for r in members)
  parent_checks.append({'parent':parent['id'],'groups':len(members),'visible_px':int(vis.sum()),'added_occluded_px':int(added.sum())});claimed|=origmask;opaque|=orig[:,:,3]==255
 assert np.array_equal(claimed,v)
 bones={b['id']:b for b in m['bones']};assert len(bones)==29
 for b in bones.values():
  p=bones[b['parent']]['global_px'] if b['parent'] else [0,0];assert [x-y for x,y in zip(b['global_px'],p)]==b['parent_offset_px']
 sword=m['weapon'];variant=sword['armed_hand'];weapon=Image.open(root/sword['file']).convert('RGBA');armed=Image.open(root/variant['file']).convert('RGBA');assert sha(root/sword['file'])==sha(previous/sword['file'])==sword['sha256'];assert sha(root/variant['file'])==sha(previous/variant['file'])==variant['sha256'];assert bones[sword['socket']]['parent']=='hand_near'
 hand=next(r for r in layers if r['parent_layer']==variant['replaces']);assert [x+y for x,y in zip(hand['origin_px'],variant['wrist_local_px'])]==bones['hand_near']['global_px'];assert [x+y for x,y in zip(hand['origin_px'],variant['grip_local_px'])]==bones[sword['socket']]['global_px']
 def matrices(angles):
  result={};active=set()
  def solve(id):
   if id in result:return result[id]
   assert id not in active;active.add(id);b=bones[id];x,y=b['global_px'];parent=solve(b['parent']) if b['parent'] else np.eye(3);result[id]=parent@T(x,y)@R(angles.get(id,0))@T(-x,-y);active.remove(id);return result[id]
  for id in bones:solve(id)
  return result
 cases=[('rest_weapon',{}),('near_elbow_flex',{'forearm_near':-18}),('near_elbow_extend',{'forearm_near':18}),('far_elbow_flex',{'forearm_far':-18}),('shoulder_guard',{'upper_arm_near':-12,'forearm_near':-12,'upper_arm_far':12}),('near_knee',{'shin_near':12,'foot_near':-7}),('far_knee',{'shin_far':-12,'foot_far':8}),('head_cloth',{'head':5,'cloth_near_root':-5,'cloth_far_root':5}),('combined_guard',{'upper_arm_near':-10,'forearm_near':-15,'hand_near':8,'upper_arm_far':8,'forearm_far':-8,'thigh_near':5,'shin_near':-8,'head':-4})]
 size=(2200,2200);offset=T(400,330);qa.mkdir(parents=True,exist_ok=True);report=[];thumbs=[];details=[]
 for name,angles in cases:
  mats=matrices(angles);fk=0.
  for id,b in bones.items():
   if b['parent']:
    fk=max(fk,float(np.linalg.norm(apply(mats[id],b['global_px'])-apply(mats[b['parent']],b['global_px']))))
  assert fk<1e-8
  socket=bones[sword['socket']]['global_px'];gx,gy=sword['grip_pivot_px'];wm=offset@mats[sword['socket']]@T(*socket)@R(sword['rest_angle_deg'])@np.diag([sword['preview_scale'],sword['preview_scale'],1.])@T(-gx,-gy)
  direction=apply(wm,sword['blade_tip_px'])-apply(wm,(gx,gy));cos=float(direction[0]/np.linalg.norm(direction));assert cos>=sword['min_forward_cosine'] and direction[1]<0;err=float(np.linalg.norm(apply(wm,(gx,gy))-apply(offset@mats[sword['socket']],socket)));assert err<1e-8
  def render(records,ims):
   pose=Image.new('RGBA',size)
   # Recompose the material siblings before transforming to avoid introducing
   # antialias seams in this rigid diagnostic. Mesh motion is a separate gate.
   groups={}
   for r in records:groups.setdefault(r.get('parent_layer',r['id']),[]).append(r)
   for parent,rs in groups.items():
    if parent==variant['replaces']:
     r=rs[0];draw_transformed(pose,weapon,wm);draw_transformed(pose,armed,offset@mats[r['bone']]@T(*r['origin_px']));continue
    xa=min(r['origin_px'][0] for r in rs);ya=min(r['origin_px'][1] for r in rs);xb=max(r['origin_px'][0]+r['size_px'][0] for r in rs);yb=max(r['origin_px'][1]+r['size_px'][1] for r in rs);im=Image.new('RGBA',(xb-xa,yb-ya))
    for r in rs:im.alpha_composite(ims[r['id']],(r['origin_px'][0]-xa,r['origin_px'][1]-ya))
    draw_transformed(pose,im,offset@mats[rs[0]['bone']]@T(xa,ya))
   return pose
  prior=render(old_layers,old_im);pose=render(layers,images);bbox=pose.getbbox();clipped=bbox[0]==0 or bbox[1]==0 or bbox[2]==size[0] or bbox[3]==size[1];assert not clipped
  pa=np.asarray(prior);a=np.asarray(pose);changed=int(np.count_nonzero(np.any(pa!=a,axis=2)));coverage=int(np.count_nonzero(a[:,:,3]>0)-np.count_nonzero(pa[:,:,3]>0))
  def background(im):
   bg=Image.new('RGBA',size,'#34343d');bg.alpha_composite(im);return bg.convert('RGB')
  b=background(pose);p=background(prior);b.resize((550,550)).save(qa/(name+'.jpg'),quality=92);thumbs.append((name,b.resize((550,550))))
  if name in ('near_elbow_flex','far_elbow_flex','near_knee','far_knee','combined_guard'):
   pair=Image.new('RGB',(1100,580),'#24242d');pair.paste(p.resize((550,550)),(0,30));pair.paste(b.resize((550,550)),(550,30));d=ImageDraw.Draw(pair);d.text((10,10),'04.1 V2 | '+name,fill='white');d.text((560,10),'04.2 | '+name,fill='white');pair.save(qa/(name+'_comparison.jpg'),quality=92);details.append((name,p,b))
  report.append({'case':name,'angles_deg':angles,'fk_error_px':fk,'grip_error_px':err,'forward_cosine':cos,'elevation_deg':float(np.degrees(np.arctan2(-direction[1],direction[0]))),'frame_clipped':clipped,'changed_rgba_pixels_vs_041':changed,'alpha_coverage_delta_px':coverage,'visual_status':'open'})
 sheet=Image.new('RGB',(1650,1740),'#24242d');d=ImageDraw.Draw(sheet)
 for i,(name,im) in enumerate(thumbs):x=i%3*550;y=i//3*580;sheet.paste(im,(x,y+30));d.text((x+10,y+10),name,fill='white')
 sheet.save(qa/'joint_test_contact_sheet.jpg',quality=93)
 result={'status':'numeric_pass_visual_gate_open','rest_exact_rgba':True,'visible_pixels':int(v.sum()),'body_layers':len(layers),'parent_checks':parent_checks,'split_parent_count':sum(p['groups']>1 for p in parent_checks),'weapon_angle_deg':sword['rest_angle_deg'],'weapon_v2_unchanged':True,'cases':report,'hidden_anatomy_certified':False,'material_visual_certified':False,'mesh_tested':False,'godot_tested':False};(qa/'validation_report.json').write_text(json.dumps(result,indent=2)+'\n');print('PASS exact rest; 25 parent coverage checks; 41 layers; V2 weapon; 29 bones; 9 poses');print('OPEN material masks, hidden anatomy, visual motion, mesh and Godot')
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--root',type=Path,default=ROOT);p.add_argument('--previous',type=Path,default=ROOT.parent/'batch-04-1');p.add_argument('--preflight',type=Path,default=ROOT.parent/'batch-03-preflight');p.add_argument('--qa',type=Path,default=ROOT/'qa'/'motion');a=p.parse_args();main(a.root,a.previous,a.preflight,a.qa)
