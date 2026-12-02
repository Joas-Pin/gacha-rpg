#!/usr/bin/env python3
"""Reference CPU rendering of selected clip poses. Not a Godot/GPU screenshot."""
import json,math
from pathlib import Path
import cv2
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from batch06_reference_math import fk,transform
from validate_batch07 import interpolate,effect_at,rotate,rect
ROOT=Path(__file__).resolve().parents[1];rig=ROOT/'godot-lab/rig';spec=json.loads((rig/'rig_spec.json').read_text());meshes=json.loads((rig/'mesh_spec.json').read_text());manifest=json.loads((rig/'combat_manifest.json').read_text());by={b['id']:b for b in spec['bones']};weapon=spec['weapon']
size=(875,790);scale=.29;offset=np.array([365-24,235-76]);T=np.array([[0,1,2],[0,2,3]])
def render(id,t):
    c=manifest['clips'][id];angles,shift,wa=interpolate(c,t);pose=fk(spec['bones'],angles);canvas=np.zeros((size[1],size[0],4),np.float32);items=[]
    for r in spec['layers']:
        name=Path(r['file']).name;key=r['id'];w,h=r['size_px'];m=meshes.get(key)
        if c['armed'] and key==weapon['armed_hand']['replaces']:continue
        if m:
            uv=np.array(m['uv']);v=np.array(m['vertices']);tri=np.array(m['triangles']);d=transform(v,m['bone_ids'],np.array(m['weights']),pose,by)+shift
        else:
            uv=rect(w,h);tri=T;d=transform(uv+r['origin_px'],[r['bone']],np.ones((4,1)),pose,by)+shift
        items.append((r['z_index'],rig/'textures'/name,uv,tri,d,1.0))
    if c['armed']:
        sx,sy,sa=pose[weapon['socket']];hx,hy,ha=pose['hand_near'];uv=rect(*weapon['dimensions_px']);d=rotate((uv-weapon['grip_pivot_px'])*weapon['preview_scale'],sa+math.radians(wa))+[sx,sy]+shift;items.append((229,rig/'textures/solar_longsword.png',uv,T,d,1.0));uv=rect(*weapon['armed_hand']['size_px']);d=rotate(uv-weapon['armed_hand']['wrist_local_px'],ha)+[hx,hy]+shift;items.append((230,rig/'textures/hand_near_armed.png',uv,T,d,1.0))
    for fx,r in manifest['vfx'].items():
        alpha,sc=effect_at(c,fx,t)
        if alpha<=1e-5:continue
        uv=rect(*r['size_px']);d=(uv-np.array(r['size_px'])/2)*r['base_scale']*sc+r['position_px'];items.append((r['z_index'],rig/'vfx'/f'{fx}.png',uv,T,d,float(alpha)))
    for z,path,uv,tri,d,alpha in sorted(items,key=lambda it:it[0]):
        tex=np.array(Image.open(path).convert('RGBA'),dtype=np.float32)/255;tex[:,:,3]*=alpha;tex[:,:,:3]*=tex[:,:,3:4];d=d*scale+offset;lo=np.maximum(np.floor(d.min(0)).astype(int),0);hi=np.minimum(np.ceil(d.max(0)).astype(int),size)
        if np.any(hi<=lo):continue
        ww,hh=hi-lo;mx=np.full((hh,ww),-100,np.float32);my=mx.copy()
        for ids in tri:
            a,b,c=d[ids]-lo;u=uv[ids];mat=np.column_stack((b-a,c-a));det=np.linalg.det(mat)
            if abs(det)<1e-8:continue
            x0,y0=np.maximum(np.floor(np.min([a,b,c],axis=0)).astype(int),0);x1,y1=np.minimum(np.ceil(np.max([a,b,c],axis=0)).astype(int),[ww,hh]);
            if x1<=x0 or y1<=y0:continue
            yy,xx=np.mgrid[y0:y1,x0:x1];pts=np.stack([xx+.5-a[0],yy+.5-a[1]],axis=-1);q=pts@np.linalg.inv(mat).T;mask=(q[:,:,0]>=-1e-7)&(q[:,:,1]>=-1e-7)&(q.sum(axis=2)<=1+1e-7);p=u[0]+q[:,:,0,None]*(u[1]-u[0])+q[:,:,1,None]*(u[2]-u[0]);mx[y0:y1,x0:x1][mask]=p[:,:,0][mask]-.5;my[y0:y1,x0:x1][mask]=p[:,:,1][mask]-.5
        rgba=cv2.remap(tex,mx,my,cv2.INTER_LINEAR,borderMode=cv2.BORDER_CONSTANT);target=canvas[lo[1]:hi[1],lo[0]:hi[0]];target[:]=rgba+target*(1-rgba[:,:,3:4])
    rgb=canvas[:,:,:3]+np.array([.095,.087,.14])*(1-canvas[:,:,3:4]);return Image.fromarray(np.clip(rgb*255,0,255).astype(np.uint8))
if __name__=='__main__':
    selections=[('presentation_idle',1.5),('combat_idle',0),('battle_entrance',.68),('basic_attack',.32),('critical_attack',.46),('solar_skill',.95),('ultimate',2.1),('hit_reaction',.085),('defense',.20),('defeat',1.5),('victory',1.1)]
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',17);title=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',23);w,h=437,395;cellh=h+34;out=Image.new('RGB',(w*3,cellh*4+54),(24,22,35));draw=ImageDraw.Draw(out);draw.text((18,14),'ASTRA / BATCH 07 / CPU ANIMATION CONTACT SHEET (NOT GODOT)',font=title,fill=(236,211,150))
    for i,(name,t) in enumerate(selections):
        im=render(name,t);x=(i%3)*w;y=54+(i//3)*cellh;out.paste(im.resize((w,h),Image.Resampling.LANCZOS),(x,y+34));draw.text((x+10,y+8),f'{name} | {t:.3f}s',font=font,fill=(236,223,240));print(name,t,flush=True)
    out.save(ROOT/'qa/combat_contact_sheet.jpg',quality=94)
