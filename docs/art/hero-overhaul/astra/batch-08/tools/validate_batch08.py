from pathlib import Path
import json, hashlib, subprocess, sys
import numpy as np,cv2
from PIL import Image
from render_preview import Renderer,gaze_at
B=Path(__file__).resolve().parents[1];A=B/'godot-lab/assets';m=json.loads((B/'wind_layers.json').read_text()); layers=m['layers']; files=[A/(x['name']+'.png') for x in layers];
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(A/'astra_splash.png')=='9ff79ba12aa876b896fdb3061e9eec1724c396c4f79f9ab81830b40059a931d4'
all_files=files+[A/'static_plate.png',A/'specular_fields.png']; old=[sha(p) for p in all_files];subprocess.run([sys.executable,str(B/'tools/build_wind_layers.py')],check=True);assert old==[sha(p) for p in all_files]
assert len(layers)==10 and sum(x['name'].startswith('hair_') for x in layers)==8
for p in files:assert Image.open(p).mode=='RGBA' and Image.open(p).size==(1672,941)
art=cv2.imread(str(A/'astra_splash.png'));plate=cv2.imread(str(A/'static_plate.png'));union=np.maximum.reduce([cv2.imread(str(p),-1)[:,:,3] for p in files]);assert np.array_equal(art[union==0],plate[union==0]);support=cv2.dilate((union>0).astype(np.uint8),np.ones((161,161),np.uint8))>0
r=Renderer(1672,941);base=r.render(0,particles=False,gaze=False,shine=False)[0];worst=0; max_moving=0
for t in np.arange(.5,8,.5):
 im=r.render(t/16,particles=False,gaze=False,shine=False)[0];diff=np.any(im!=base,axis=2);worst=max(worst,int(diff[~support].sum()));max_moving=max(max_moving,int(diff.sum()))
assert worst==0 and max_moving>10000
print('PASS canonical source, deterministic 10 layers (8 hair clusters, 2 cloth), static plate; wind protected pixels',int((~support).sum()),'changed outside band',worst,'max moving pixels',max_moving)
# Isolate the extra sword sweep by comparing equal local times in consecutive cycles.
centers=[];counts=[];r=Renderer(640,360)
for t in [1.15,1.65,2.15,2.65,3.05]:
 a=r.render(t/16,particles=False,gaze=False,wind=False)[0];b=r.render((t+8)/16,particles=False,gaze=False,wind=False)[0];d=np.abs(a.astype(float)-b.astype(float)).sum(axis=2);assert not (d[r.blade==0]>0).any();assert d.sum()>0
 centers.append(float((d*r.qx).sum()/d.sum()));counts.append(int((d>0).sum()))
assert all(a>b for a,b in zip(centers,centers[1:])),centers
for t in [0,.5,3.5,5,7.5]:assert np.array_equal(r.render(t/16,particles=False)[0],r.render((t+8)/16,particles=False)[0])
print('PASS alternating sword sweep, movement from hilt to tip; weighted x centers',centers)
for t in np.linspace(2,7,501):assert gaze_at(t)==1 and gaze_at(t+8)==1
for t in [0,1.5,7.7,8,9.5,15.7,16]:assert gaze_at(t)==0
assert np.array_equal(r.render(0)[0],r.render(1)[0]);assert np.array_equal(r.render(.2,0)[0],r.render(.7,0)[0]);
assert 'COUNT: int = 96' in (B/'godot-lab/sparks.gd').read_text();assert 'range(96)' in (B/'tools/render_preview.py').read_text()
print('PASS five-second gaze per local cycle; 96 particles; 16-second master loop; reduced motion')
for filename,codec in [('astra_splash_preview.mp4','h264'),('astra_splash_720p.ogv','theora')]:
 data=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-show_format','-of','json',str(B/'qa'/filename)]));s=data['streams'][0];assert s['codec_name']==codec and s['width']==1280 and s['height']==720 and abs(float(data['format']['duration'])-16)<.05
print('PASS 720p 16-second MP4/OGV metadata')
(B/'qa/refinement_report.json').write_text(json.dumps({'hair_clusters':8,'cloth_layers':2,'protected_pixels_outside_80px_band':int((~support).sum()),'changed_protected_pixels':worst,'max_wind_changed_pixels':max_moving,'sword_sweep_weighted_x_centers':centers,'sword_changed_pixels':counts,'gaze_hold_seconds':5,'particles':96,'master_loop_seconds':16,'native_runtime_tested':False},indent=2)+'\n')
print('OPEN precise strand-level segmentation, hidden scene reconstruction, Godot/GPU and artistic approval')
