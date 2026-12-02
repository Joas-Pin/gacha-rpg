from pathlib import Path
import json, hashlib, csv, shutil
from PIL import Image, ImageDraw, ImageFont
import numpy as np
from scipy.ndimage import distance_transform_edt
import argparse
parser=argparse.ArgumentParser()
parser.add_argument('--preflight',type=Path,default=Path(__file__).resolve().parents[2]/'batch-03-preflight')
args=parser.parse_args()
src=args.preflight.resolve()
out=Path(__file__).resolve().parents[1]
for d in ['layers','qa','references']: (out/d).mkdir(parents=True,exist_ok=True)
base=Image.open(src/'normalized/astra_combat_base.png').convert('RGBA'); a=np.array(base); H,W=a.shape[:2]; assert (W,H)==(1024,1536)
# Pixel landmarks authored against 512x768 preview, multiplied by two for source coordinates.
# Front-to-back ownership. Boundary masks are hard; original alpha is preserved on every owned pixel.
# name, parent bone, pivot, polygon, provisional underlap radius (native px)
parts=[
('halo','halo',(320,55),[(250,0),(388,0),(388,67),(361,69),(341,48),(285,51),(250,73)],0),
('ribbon','ribbon_root',(287,65),[(172,44),(289,38),(325,67),(312,106),(269,135),(224,156),(175,140),(181,111),(177,89)],8),
('head','head',(329,149),[(288,50),(351,54),(376,68),(401,102),(398,149),(386,183),(369,198),(345,180),(321,163),(294,148),(264,135),(270,111)],14),
('hand_near','hand_near',(237,277),[(231,263),(255,260),(277,267),(291,284),(276,305),(250,309),(226,296),(222,280)],14),
('hand_far','hand_far',(450,307),[(437,294),(464,297),(485,300),(507,312),(510,345),(484,349),(454,331),(438,317)],12),
('forearm_near','forearm_near',(199,240),[(183,214),(205,212),(222,232),(235,250),(248,270),(236,288),(220,288),(199,270),(184,260),(177,240)],18),
('forearm_far','forearm_far',(402,281),[(391,262),(408,267),(429,280),(451,290),(458,304),(444,321),(419,312),(395,301),(387,285)],16),
('pauldron_near','upper_arm_near',(268,181),[(227,152),(263,146),(297,157),(309,177),(305,199),(290,215),(268,215),(244,209),(222,215),(216,199)],0),
('upper_arm_near','upper_arm_near',(269,188),[(243,193),(272,190),(289,203),(277,222),(255,239),(224,250),(204,235),(204,221),(224,205)],20),
('upper_arm_far','upper_arm_far',(376,246),[(365,246),(383,247),(404,264),(412,281),(401,294),(383,288),(370,271)],18),
('neck_collar','neck',(329,171),[(300,144),(336,153),(359,170),(368,198),(353,212),(321,197),(302,182),(291,169)],10),
('belt_hip_armor','pelvis',(327,334),[(255,308),(286,304),(311,319),(344,321),(370,332),(395,351),(411,381),(390,389),(368,365),(340,361),(311,377),(285,370),(252,385),(199,385),(198,352),(225,328)],0),
('tabard_front','cloth_near_root',(337,352),[(313,347),(352,347),(366,379),(364,422),(357,470),(347,500),(314,520),(281,533),(294,488),(304,440),(307,397)],16),
('knee_near','shin_near',(245,473),[(223,449),(253,444),(279,452),(279,481),(267,504),(247,522),(223,537),(197,535),(200,509)],0),
('knee_far','shin_far',(426,486),[(398,450),(426,444),(454,464),(469,482),(468,505),(453,525),(422,527),(403,509),(391,483)],0),
('foot_near','foot_near',(120,680),[(94,659),(126,653),(145,669),(145,691),(137,711),(145,744),(142,766),(102,768),(86,755),(85,715),(91,683)],14),
('foot_far','foot_far',(447,650),[(420,630),(452,629),(469,649),(470,670),(484,686),(507,707),(512,730),(463,730),(428,720),(405,700),(410,674)],14),
('shin_near','shin_near',(236,488),[(213,501),(244,510),(231,545),(199,595),(163,642),(142,683),(103,691),(91,664),(109,625),(139,579),(169,544),(192,515)],25),
('shin_far','shin_far',(428,488),[(404,496),(451,505),(464,539),(453,579),(464,626),(468,652),(438,670),(415,653),(413,627),(401,581),(394,536)],22),
('thigh_near','thigh_near',(294,365),[(263,353),(306,348),(325,371),(313,398),(294,434),(271,470),(247,492),(216,480),(214,445),(230,404)],24),
('thigh_far','thigh_far',(365,366),[(351,353),(383,351),(413,377),(429,409),(435,449),(434,482),(407,491),(386,461),(371,430),(350,393)],24),
('torso','chest',(327,303),[(296,172),(331,180),(360,187),(391,211),(393,242),(378,269),(365,301),(368,331),(337,350),(297,330),(280,303),(283,280),(271,254),(269,223)],20),
('cloth_near','cloth_near_root',(263,355),[(208,354),(267,336),(309,348),(299,374),(275,403),(228,437),(190,473),(164,503),(142,531),(129,558),(110,589),(83,628),(57,689),(32,696),(20,653),(13,610),(22,569),(23,520),(35,470),(89,429),(145,398)],20),
('cloth_far','cloth_far_root',(360,361),[(305,345),(362,340),(407,367),(440,402),(452,446),(471,506),(489,549),(489,591),(472,626),(452,622),(416,606),(394,641),(374,663),(327,671),(288,680),(267,663),(265,637),(239,620),(199,628),(183,607),(162,571),(164,518),(212,462),(262,410)],20),
('hair_back','hair_root',(294,98),[(0,0),(512,0),(512,415),(416,402),(374,371),(312,334),(258,348),(205,372),(168,395),(103,407),(0,425)],18),
('body_residual','pelvis',(330,345),[(0,0),(512,0),(512,768),(0,768)],0),
]
owned=np.zeros((H,W),bool); masks=[]
for name,bone,piv,poly,rad in parts:
 maskim=Image.new('1',(W,H)); ImageDraw.Draw(maskim).polygon([(x*2,y*2) for x,y in poly],fill=1)
 mask=np.array(maskim)&(~owned)&(a[:,:,3]>0); owned|=mask; masks.append(mask)
assert np.array_equal(owned,a[:,:,3]>0)
# limited hidden overlap: only opaque occluders and within distance of visible material and joint.
# This is provisional edge extrapolation, not original hidden anatomy.
records=[]; full=[]; higher=np.zeros((H,W),bool)
for idx,((name,bone,piv,poly,rad),mask) in enumerate(zip(parts,masks)):
 if not mask.any(): continue
 rgba=np.zeros_like(a); rgba[mask]=a[mask]; overlap=np.zeros_like(mask)
 pivot=np.array(piv)*2
 if rad:
  dist,nearest=distance_transform_edt(~mask,return_indices=True)
  yy,xx=np.ogrid[:H,:W]; joint=(xx-pivot[0])**2+(yy-pivot[1])**2 <= (rad*3)**2
  overlap=(dist<=rad)&higher&joint
  rgba[overlap,:3]=a[nearest[0][overlap],nearest[1][overlap],:3]; rgba[overlap,3]=255
 higher |= mask & (a[:,:,3]==255)
 im=Image.fromarray(rgba); box=im.getbbox(); crop=im.crop(box); dest=out/'layers'/f'{name}.png';crop.save(dest,optimize=True)
 full.append((idx,im)); rec={'id':name,'bone':bone,'file':f'layers/{name}.png','origin_px':list(box[:2]),'size_px':list(crop.size),'pivot_global_px':pivot.tolist(),'pivot_local_px':(pivot-np.array(box[:2])).tolist(),'z_index':len(parts)-idx,'visible_pixels':int(mask.sum()),'provisional_underlap_pixels':int(overlap.sum()),'material':'deformable' if name.startswith(('hair','cloth','tabard','ribbon')) else ('mixed_review' if name in ('head','torso','upper_arm_near','upper_arm_far','thigh_near','thigh_far','body_residual','neck_collar','forearm_near','forearm_far') else 'rigid_candidate'),'status':'unassigned_residual_blocks_rig' if name=='body_residual' else 'registered_cutout_requires_motion_qa','sha256':hashlib.sha256(dest.read_bytes()).hexdigest()}; records.append(rec)
comp=Image.new('RGBA',base.size)
for idx,im in reversed(full): comp.alpha_composite(im)
comp.save(out/'qa/recomposed_rest.png'); c=np.array(comp); visible=a[:,:,3]>0
assert np.array_equal(c[:,:,3],a[:,:,3]); diff=np.abs(c[:,:,:3].astype(int)-a[:,:,:3].astype(int)); maxerr=int(diff[visible].max()); assert maxerr==0,maxerr
# QA diagnostic with ownership tint and pivots, not a new illustration.
colors=[(255,100,100),(120,255,150),(120,170,255),(255,200,60),(215,100,255),(60,230,220)]
annot=np.array(base).copy(); rgb=annot[:,:,:3].astype(float)
for i,m in enumerate(masks): rgb[m]=rgb[m]*.55+np.array(colors[i%len(colors)])*.45
annot[:,:,:3]=rgb.astype('uint8'); vis=Image.new('RGBA',base.size,'#33333a');vis.alpha_composite(Image.fromarray(annot));vis=vis.convert('RGB');d=ImageDraw.Draw(vis)
for i,r in enumerate(records):
 x,y=r['pivot_global_px'];d.ellipse((x-5,y-5,x+5,y+5),fill='white',outline='black',width=2);d.text((x+8,y-10),str(i+1),fill='white',stroke_width=2,stroke_fill='black')
vis.thumbnail((768,1152));vis.save(out/'qa/layer_ownership.jpg',quality=94)
# weapon separate, source grip located at mid-handle; no posed hand is certified to grasp it.
weapon=src/'normalized/astra_solar_longsword.png'; shutil.copyfile(weapon,out/'layers/solar_longsword.png'); wi=Image.open(weapon); wp=[341,290];
# map all 85 atlas entries to semantic candidate names, preserving their exact filenames; not interchangeable registered layers.
labels='hair_strand_01 halo face_blank eye_01 eye_02 eye_03 eye_04 eye_05 hair_strand_02 bangs hair_strand_03 hair_strand_04 ribbon mouth_01 mouth_02 mouth_03 mouth_04 mouth_05 mouth_06 mouth_07 mouth_08 mouth_09 mouth_10 hair_sweep collar_and_pauldron neck mouth_11 mouth_12 mouth_13 rear_hair_and_ribbon pauldron_star arm_plate_01 chest_corset upper_arm_cuff gem_01 gem_02 gem_03 hair_curl hair_strand_05 bust_plate torso_side armored_arm_combined glove_01 glove_02 glove_03 elbow_plate hip_plate_01 forearm_plate glove_04 glove_fist glove_06 solar_pendant belt tabard_pair cloth_panel_01 hip_plate_02 thigh_strap thigh_01 thigh_02 knee_plate_01 knee_plate_02 rear_cloak_sweep cloth_panel_02 narrow_plate hip_plate_03 shin_underlayer_01 shin_underlayer_02 greave_01 greave_02 solar_ornament shin_plate_01 shin_plate_02 combined_cloth_panels skirt_inner cloth_panel_03 cloth_panel_04 tall_boot_01 armor_segment_01 armor_segment_02 thigh_band armor_segment_03 armor_segment_04 boot_front boot_side boot_toe'.split();assert len(labels)==85
atlas=[]
for i,label in enumerate(labels,1):
 f=src/'candidates/anatomical_atlas'/f'anatomical_atlas_candidate_{i:03d}.png';im=Image.open(f);atlas.append({'candidate':f.name,'semantic_id':label,'size_px':list(im.size),'sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'status':'combined_needs_split' if any(s in label for s in ['combined','pair','and_']) else 'alternate_art_needs_registration'})
(out/'references/atlas_semantic_index.json').write_text(json.dumps(atlas,indent=2),encoding='utf8')
# Bone positions are manually estimated on the approved base; parent-relative exported for future Godot work.
landmarks={'root':(332,755),'pelvis':(330,345),'spine':(327,307),'chest':(334,229),'neck':(329,171),'head':(329,149),'upper_arm_near':(269,188),'forearm_near':(199,240),'hand_near':(237,277),'upper_arm_far':(376,246),'forearm_far':(402,281),'hand_far':(450,307),'thigh_near':(294,365),'shin_near':(236,488),'foot_near':(120,680),'thigh_far':(365,366),'shin_far':(428,488),'foot_far':(447,650),'hair_root':(294,98),'hair_mid':(178,227),'hair_tip':(62,343),'ribbon_root':(287,65),'ribbon_tip':(203,125),'cloth_near_root':(263,355),'cloth_near_tip':(63,646),'cloth_far_root':(360,361),'cloth_far_tip':(288,648),'weapon_socket':(253,288),'halo':(320,55)}
plan=json.loads((src/'rig_plan.json').read_text()); bones=[]
for b in plan['bones']:
 p=np.array(landmarks[b['id']])*2; parent=b['parent']; q=np.array(landmarks[parent])*2 if parent else np.array([0,0]);bones.append({**b,'global_px':p.tolist(),'parent_offset_px':(p-q).tolist(),'status':'estimated_rest_pose'})
manifest={'status':'registered_visible_cutouts_prototype_not_animation_ready','source':'../batch-03-preflight/normalized/astra_combat_base.png','source_sha256':hashlib.sha256((src/'normalized/astra_combat_base.png').read_bytes()).hexdigest(),'canvas_px':[W,H],'coordinate_space':'top-left origin; x right y down; source pixels','layer_order':'ascending z_index back to front','layers':records,'bones':bones,'weapon':{'file':'layers/solar_longsword.png','dimensions_px':list(wi.size),'grip_pivot_px':wp,'socket':'weapon_socket','status':'independent texture; grip pose and scale unvalidated','sha256':hashlib.sha256((out/'layers/solar_longsword.png').read_bytes()).hexdigest()},'quality':{'visible_pixel_max_rgb_error':maxerr,'alpha_exact':True,'visible_pixels':int(visible.sum()),'classified_atlas_candidates':len(atlas),'hidden_underlap_pixels':sum(r['provisional_underlap_pixels'] for r in records),'residual_pixels':sum(r['visible_pixels'] for r in records if r['id']=='body_residual'),'motion_qa':False,'full_hidden_anatomy_reconstruction':False,'godot_tested':False}}
(out/'assembly_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
# Independently verify reconstruction using only persisted PNG files, manifest transforms and z order.
rebuilt=Image.new('RGBA',(W,H));
for r in sorted(records,key=lambda r:r['z_index']):
 f=out/r['file']; assert hashlib.sha256(f.read_bytes()).hexdigest()==r['sha256'];im=Image.open(f).convert('RGBA'); assert list(im.size)==r['size_px'];rebuilt.alpha_composite(im,tuple(r['origin_px']))
assert np.array_equal(np.array(rebuilt),np.array(comp));
print(json.dumps(manifest['quality'],indent=2)); print('layers',len(records),'bones',len(bones)); print('residual',next(r['visible_pixels'] for r in records if r['id']=='body_residual') if any(r['id']=='body_residual' for r in records) else 0)
