#!/usr/bin/env python3
"""Offline, piecewise-affine texture sampling for review; not a Godot render."""
import json, math
from pathlib import Path
import cv2
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from build_batch06 import fk,transform
ROOT=Path(__file__).resolve().parents[1]; rig=ROOT/'godot-lab/rig'; spec=json.loads((rig/'rig_spec.json').read_text()); meshes=json.loads((rig/'mesh_spec.json').read_text()); byid={b['id']:b for b in spec['bones']}; scale=.58
# Canvas extends beyond rest frame to retain head/hair displacement; no weapon in this diagnostic.
size=(760,1010); offset=np.array([80,65]);
def render(angles,skin):
    pose=fk(spec['bones'],angles); canvas=np.zeros((size[1],size[0],4),np.float32)
    for r in sorted(spec['layers'],key=lambda r:r['z_index']):
        name=Path(r['file']).name; tex=np.array(Image.open(rig/'textures'/name).convert('RGBA'),dtype=np.float32)/255;tex[:,:,:3]*=tex[:,:,3:4];w,h=r['size_px'];id=r['id'];m=meshes.get(id)
        if skin and m:
            v=np.array(m['vertices']);uv=np.array(m['uv']); tri=np.array(m['triangles']); d=transform(v,m['bone_ids'],np.array(m['weights']),pose,byid)*scale+offset
        else:
            uv=np.array([[0,0],[w,0],[w,h],[0,h]],dtype=float);v=uv+np.array(r['origin_px']);tri=np.array([[0,1,2],[0,2,3]]);d=transform(v,[r['bone']],np.ones((4,1)),pose,byid)*scale+offset
        lo=np.maximum(np.floor(d.min(0)).astype(int),0);hi=np.minimum(np.ceil(d.max(0)).astype(int),size)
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
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19)
for name in ('secondary_motion','combined_stress'):
    angles=spec['stress_cases'][name];left=render(angles,False);right=render(angles,True);out=Image.new('RGB',(size[0]*2,size[1]+54),(24,22,35));out.paste(left,(0,54));out.paste(right,(size[0],54));draw=ImageDraw.Draw(out);draw.text((20,16),'CPU | Rigid follow (Batch 05)',font=font,fill=(225,220,240));draw.text((size[0]+20,16),'CPU | Linear blend skinning (Batch 06)',font=font,fill=(110,230,230));out.save(ROOT/'qa'/f'{name}_cpu_comparison.jpg',quality=91)
    print('CPU preview:',name)
