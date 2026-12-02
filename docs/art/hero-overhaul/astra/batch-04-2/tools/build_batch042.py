"""Astra 04.2: conservative registered material separation and occlusion repair.
All authored masks are local to the exact 04.1 V2 cutouts. Hidden support is
estimated, never evidence of true hidden anatomy. Original visible RGBA is immutable.
"""
from pathlib import Path
import argparse, hashlib, json, shutil
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter
ROOT=Path(__file__).resolve().parents[1]

def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def dump(p,obj): p.write_text(json.dumps(obj,indent=2,ensure_ascii=False)+'\n',encoding='utf8')
def poly(shape,points):
    im=Image.new('1',(shape[1],shape[0]));ImageDraw.Draw(im).polygon(points,fill=1);return np.asarray(im,dtype=bool)
# Order matters: later polygons take ownership from earlier ones.
# Hand-traced boundaries are coarse material-group candidates, not final paint masks.
SPLITS={
 'head':('hair','soft_mesh_candidate',[
    ('face','skin_mesh_candidate',[(65,145),(92,129),(110,135),(123,110),(141,122),(156,126),(174,142),(195,143),(204,151),(196,174),(184,186),(177,207),(155,222),(132,215),(114,203),(93,194),(79,180),(68,164)])]),
 'forearm_near':('armor','rigid_candidate',[
    ('lining','soft_mesh_candidate',[(0,85),(21,79),(34,92),(47,108),(58,121),(46,137),(24,125),(0,116)]),
    ('lining','soft_mesh_candidate',[(104,66),(151,75),(151,110),(128,110),(115,91)])]),
 'forearm_far':('armor','rigid_candidate',[
    ('lining','soft_mesh_candidate',[(0,48),(20,63),(46,72),(70,82),(79,101),(64,121),(0,121)]),
    ('lining','soft_mesh_candidate',[(109,86),(154,94),(154,121),(105,121)])]),
 'upper_arm_near':('lining','soft_mesh_candidate',[
    ('armor','rigid_candidate',[(0,18),(51,25),(47,40),(38,47),(62,64),(80,85),(76,109),(59,105),(0,79)]),
    ('skin','skin_mesh_candidate',[(51,45),(67,41),(88,37),(101,37),(114,30),(128,35),(138,44),(142,60),(133,78),(118,88),(103,87),(88,73),(77,74),(66,65)])]),
 'upper_arm_far':('lining','soft_mesh_candidate',[
    ('armor','rigid_candidate',[(0,0),(43,0),(41,23),(31,35),(12,38),(0,28)]),
    ('skin','skin_mesh_candidate',[(14,42),(22,38),(31,42),(44,47),(45,65),(38,77),(29,77),(20,65)])]),
 'neck_collar':('armor','rigid_candidate',[
    ('lining','soft_mesh_candidate',[(13,39),(32,42),(51,53),(55,78),(47,91),(29,81),(18,65)]),
    ('lining','soft_mesh_candidate',[(68,60),(87,72),(106,92),(113,111),(96,105),(80,94),(67,84)]),
    ('skin','skin_mesh_candidate',[(0,0),(35,0),(32,17),(19,37),(0,32)])]),
 'thigh_near':('lining','soft_mesh_candidate',[
    ('skin','skin_mesh_candidate',[(68,88),(95,65),(126,44),(152,35),(177,40),(193,51),(196,71),(189,96),(176,125),(170,145),(163,167),(150,196),(141,195),(133,174),(119,171),(91,179),(66,190),(49,187),(50,162),(58,139),(73,126),(90,113),(67,110)]),
    ('strap','soft_mesh_candidate',[(54,101),(75,88),(102,90),(127,97),(149,107),(166,123),(176,139),(170,156),(158,143),(138,127),(115,118),(90,115),(68,124),(55,138),(47,134)]),
    ('armor','rigid_candidate',[(0,122),(23,75),(39,62),(73,60),(64,83),(48,102),(29,137),(19,157),(0,161)])]),
 'thigh_far':('lining','soft_mesh_candidate',[
    ('skin','skin_mesh_candidate',[(40,64),(64,49),(92,72),(103,81),(112,74),(130,76),(145,91),(157,116),(153,133),(139,153),(129,185),(116,211),(104,221),(91,209),(73,192),(58,164),(43,139),(40,110)]),
    ('armor','rigid_candidate',[(146,141),(174,153),(184,181),(201,200),(208,230),(188,222),(166,208),(150,195),(159,169)])]),
 'torso':('armor','rigid_candidate',[
    ('lining','soft_mesh_candidate',[(0,57),(35,49),(65,68),(83,91),(66,126),(45,163),(38,191),(53,208),(81,203),(99,201),(123,213),(151,229),(149,266),(133,285),(107,269),(77,244),(49,242),(19,267),(0,264)]),
    ('skin','skin_mesh_candidate',[(17,89),(38,74),(62,61),(76,73),(80,87),(73,101),(57,122),(47,126),(29,119),(19,105)])])}
# Extra proximal overlap near specific joints, confined to approved opaque silhouette.
# Radius = maximum added distance from original visible material, not a new silhouette.
SUPPORT={
 ('upper_arm_near','skin'):[('forearm_near',34,65),('upper_arm_near',26,54)],
 ('upper_arm_far','skin'):[('forearm_far',23,48)],
 ('thigh_near','skin'):[('shin_near',32,78),('thigh_near',24,62)],
 ('thigh_far','skin'):[('shin_far',32,72),('thigh_far',25,58)],
 ('neck_collar','lining'):[('head',19,42)],
 ('torso','lining'):[('spine',18,50),('upper_arm_near',20,45)],
 ('forearm_near','lining'):[('hand_near',18,39)],
 ('forearm_far','lining'):[('hand_far',15,38)]}

def build(previous,out):
    out.mkdir(parents=True,exist_ok=True)
    for d in ('layers','qa','qa/material_masks','qa/occlusion_masks'): (out/d).mkdir(parents=True,exist_ok=True)
    m=json.loads((previous/'assembly_manifest.json').read_text());base=np.array(Image.open(previous/'qa/recomposed_rest.png').convert('RGBA'));H,W=base.shape[:2];shape=(H,W);visible=base[:,:,3]>0
    assert (W,H)==tuple(m['canvas_px']) and m['weapon']['rest_angle_deg']==-115 and m['weapon']['armed_hand']['sha256']==sha(previous/m['weapon']['armed_hand']['file'])
    assert m['weapon']['sha256']==sha(previous/m['weapon']['file'])
    bones={b['id']:b for b in m['bones']};claimed=np.zeros(shape,bool);opaque=np.zeros(shape,bool);records=[];audits=[];recon_total=0;added_total=0;vis_total=0
    yy,xx=np.ogrid[:H,:W];palette={'armor':(247,190,66),'lining':(125,90,224),'skin':(240,135,145),'face':(240,135,145),'hair':(255,214,110),'strap':(137,84,62)}
    all_materials=Image.new('RGBA',(W,H));
    for r in sorted(m['layers'],key=lambda v:-v['z_index']):
        name=r['id'];f=previous/r['file'];assert sha(f)==r['sha256'];a=np.array(Image.open(f).convert('RGBA'));x,y=r['origin_px'];h,w=a.shape[:2];assert (w,h)==tuple(r['size_px']);
        full=np.zeros((H,W,4),dtype=np.uint8);full[y:y+h,x:x+w]=a;occupied=full[:,:,3]>0;v=occupied&~claimed
        assert int(v.sum())==r['visible_pixels'],name
        old_hidden=occupied&claimed
        assert not np.any(old_hidden&~opaque),f'{name}: underlap is not opaque-occluded'
        vis_total+=int(v.sum())
        if name not in SPLITS:
            target=out/r['file'];shutil.copyfile(f,target)
            records.append({**r,'z_index':r['z_index']*10,'parent_layer':name,'status':'inherited_registered_candidate','material_group':r['material'],'occlusion_repair_px':0,'added_support_px':0})
        else:
            default,kind,regions=SPLITS[name];keys=[default];materials={default:kind};labels=np.zeros((h,w),np.int16)
            for key,mat,pts in regions:
                if key not in keys:keys.append(key);materials[key]=mat
                labels[poly((h,w),pts)]=keys.index(key)
            vlocal=v[y:y+h,x:x+w];idx=distance_transform_edt(~vlocal,return_distances=False,return_indices=True);nearest_label=labels[idx[0],idx[1]]
            assignment=np.full(shape,-1,np.int16);assignment[y:y+h,x:x+w]=nearest_label;assignment[~(v|old_hidden)]=-1
            # For requested support: assign new pixels to one material only, never overlap sibling surfaces.
            support_owner=np.full(shape,-1,np.int16);best=np.full(shape,np.inf,dtype=np.float32)
            for k,key in enumerate(keys):
                vm=v&(assignment==k)
                if not vm.any():continue
                specs=SUPPORT.get((name,key),[])
                if not specs:continue
                dist=distance_transform_edt(~vm)
                for joint,radius,zone in specs:
                    jx,jy=bones[joint]['global_px'];allowed=(dist<=radius)&(((xx-jx)**2+(yy-jy)**2)<=zone**2)&opaque&~occupied&(dist<best)
                    support_owner[allowed]=k;best[allowed]=dist[allowed]
            add=support_owner>=0;assignment[add]=support_owner[add]
            material_mask=np.zeros((H,W,4),np.uint8);hidden_mask=np.zeros((H,W,4),np.uint8)
            for k,key in enumerate(keys):
                vm=v&(assignment==k);hm=old_hidden&(assignment==k);extra=add&(assignment==k);hidden=hm|extra
                if not vm.any():
                    assert not hidden.any();continue
                pix=np.zeros_like(full);pix[vm]=full[vm]
                if hidden.any():
                    # Nearest same-material colors, smoothed ONLY in the concealed support.
                    dist,nearest=distance_transform_edt(~vm,return_indices=True)
                    sample=full[nearest[0],nearest[1],:3]
                    # Work inside a bounding ROI; avoid mixing RGB outside the material.
                    ys,xs=np.where(vm|hidden);xa=max(0,xs.min()-4);xb=min(W,xs.max()+5);ya=max(0,ys.min()-4);yb=min(H,ys.max()+5)
                    sl=np.s_[ya:yb,xa:xb];smooth=gaussian_filter(sample[sl].astype(np.float32),sigma=(2.0,2.0,0))
                    blend=np.minimum(1.,dist[sl]/12.)[...,None];filled=np.rint(sample[sl]*(1-blend)+smooth*blend).astype(np.uint8)
                    local=pix[sl];local[hidden[sl],:3]=filled[hidden[sl]];local[hidden[sl],3]=255
                im=Image.fromarray(pix);box=im.getbbox();im=im.crop(box);id=f'{name}__{key}';target=out/'layers'/f'{id}.png';im.save(target,optimize=True)
                pivot=r['pivot_global_px'];nr={**r,'id':id,'parent_layer':name,'material_group':key,'file':f'layers/{id}.png','origin_px':list(box[:2]),'size_px':list(im.size),'pivot_local_px':[pivot[0]-box[0],pivot[1]-box[1]],'z_index':r['z_index']*10+k,'material':materials[key],'visible_pixels':int(vm.sum()),'provisional_underlap_pixels':int(hidden.sum()),'occlusion_repair_px':int(hm.sum()),'added_support_px':int(extra.sum()),'sha256':sha(target),'status':'coarse_material_candidate_not_artist_certified'};records.append(nr)
                material_mask[vm]=[*palette[key],255];hidden_mask[hm]=[255,150,40,255];hidden_mask[extra]=[45,210,255,255]
                recon_total+=int(hm.sum());added_total+=int(extra.sum())
            assert int((assignment[v]>=0).sum())==int(v.sum()) and int((assignment[old_hidden]>=0).sum())==int(old_hidden.sum())
            all_materials.alpha_composite(Image.fromarray(material_mask));Image.fromarray(material_mask).crop((x,y,x+w,y+h)).save(out/'qa/material_masks'/f'{name}.png',optimize=True)
            # Keep coordinate origin for mask: whole canvas; compressed well.
            Image.fromarray(hidden_mask).save(out/'qa/occlusion_masks'/f'{name}.png',optimize=True)
            audits.append({'parent_layer':name,'visible_pixels':int(v.sum()),'old_hidden_px':int(old_hidden.sum()),'additional_hidden_support_px':int(add.sum()),'material_groups':[k for k in keys if (v&(assignment==keys.index(k))).any()],'status':'manual_coarse_regions; hidden support estimated'})
            occupied|=add
        claimed|=occupied;opaque|=full[:,:,3]==255;opaque|=(occupied&~(full[:,:,3]>0))
    assert vis_total==int(visible.sum()) and np.array_equal(claimed,visible)
    records.sort(key=lambda r:r['z_index']);assert len({r['z_index'] for r in records})==len(records)
    for key in (m['weapon']['file'],m['weapon']['armed_hand']['file']):shutil.copyfile(previous/key,out/key)
    comp=Image.new('RGBA',(W,H));
    for r in records:comp.alpha_composite(Image.open(out/r['file']).convert('RGBA'),tuple(r['origin_px']))
    actual=np.asarray(comp);assert np.array_equal(actual[:,:,3],base[:,:,3]) and np.array_equal(actual[visible],base[visible]);comp.save(out/'qa/recomposed_rest.png',optimize=True)
    # Transparent overlay with color legend, registered to actual pixels.
    bg=Image.new('RGBA',(W,H),'#34343d');bg.alpha_composite(comp);overlay=np.array(all_materials);overlay[:,:,3]=(overlay[:,:,3]>0)*100;bg.alpha_composite(Image.fromarray(overlay));bg=bg.convert('RGB');bg.thumbnail((900,1350));d=ImageDraw.Draw(bg);d.rectangle((0,0,600,44),fill='#24242d');d.text((8,8),'Material groups: gold armor | violet lining | rose skin | tan hair/strap',fill='white');bg.save(out/'qa/material_registration.jpg',quality=92)
    quality={**m['quality'],'visible_pixel_max_rgb_error':0,'alpha_exact':True,'hidden_underlap_pixels':sum(r['provisional_underlap_pixels'] for r in records),'material_candidate_groups':len(records),'material_parent_layers_split':len(audits),'estimated_hidden_repair_px':recon_total,'added_hidden_support_px':added_total,'full_hidden_anatomy_reconstruction':False,'motion_qa':False,'material_visual_certified':False,'godot_tested':False}
    output={**m,'status':'material_candidates_registered_hidden_support_estimated_not_rig_ready','source':'../batch-03-preflight/normalized/astra_combat_base.png','previous_manifest_sha256':sha(previous/'assembly_manifest.json'),'previous_batch':'batch-04-1','layers':records,'quality':quality,'material_split_audit':audits,'hidden_reconstruction_method':'same-material nearest-color extrapolation with limited smoothing and opaque-occlusion constraint; not authored hidden anatomy'};dump(out/'assembly_manifest.json',output);dump(out/'material_split_audit.json',audits)
    print(f'PASS exact rest; {len(records)} registered layers; {len(audits)} mixed parent groups split; {recon_total} hidden pixels refined; {added_total} added support pixels')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--previous',type=Path,default=ROOT.parent/'batch-04-1');p.add_argument('--out',type=Path,default=ROOT);a=p.parse_args();build(a.previous,a.out)
