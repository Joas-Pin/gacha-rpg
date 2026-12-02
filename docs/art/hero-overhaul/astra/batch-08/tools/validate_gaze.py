import hashlib, subprocess, sys
from pathlib import Path
import cv2
import numpy as np
from build_gaze import EYES
from render_preview import Renderer,gaze_at
B=Path(__file__).resolve().parents[1];A=B/'godot-lab/assets'
p=A/'gaze_field.png'; sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest(); old=sha(p)
subprocess.run([sys.executable,str(B/'tools/build_gaze.py')],check=True); assert sha(p)==old
art=cv2.imread(str(A/'astra_splash.png')); f=cv2.imread(str(p),0).astype(np.float32)*5/255
h,w=f.shape; support=np.zeros((h,w),np.uint8)
for _,pts,_,_ in EYES:cv2.fillPoly(support,[np.array(pts,np.int32)],1)
assert np.all(f[support==0]==0); assert 0<f.max()<=5
x,y=np.meshgrid(np.arange(w,dtype=np.float32),np.arange(h,dtype=np.float32)); moved=cv2.remap(art,x+f,y,cv2.INTER_LINEAR); changed=np.any(art!=moved,axis=2)
assert not changed[support==0].any();assert changed.sum()>0
for t in (0,1.5,7.7,8,9.5):assert gaze_at(t)==0
for t in (2,2.6,4.5,6.9,7,10.6,15):assert gaze_at(t)==1
assert abs(gaze_at(1.75)-.5)<1e-8;assert abs(gaze_at(7.35)-.5)<1e-8
assert all(gaze_at(t)==1 for t in np.linspace(2.,7.,501))
assert all(gaze_at(t)<1 for t in (1.99,7.01))
def gaze_phase(t):return t/16
r=Renderer(640,360)
for t in (0,1.5,7.7,8):assert np.array_equal(r.render(gaze_phase(t),gaze=True)[0],r.render(gaze_phase(t),gaze=False)[0])
assert not np.array_equal(r.render(2.6/16,gaze=True)[0],r.render(2.6/16,gaze=False)[0])
assert np.array_equal(r.render(2.6/16,0,gaze=True)[0],r.render(2.6/16,0,gaze=False)[0])
print(f'PASS eye field deterministic; {changed.sum()} source pixels changed; 0 outside eye masks; max displacement {f.max():.2f}px; gaze timeline, toggle, reduced motion')
