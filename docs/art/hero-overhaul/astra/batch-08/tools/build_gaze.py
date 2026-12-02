"""Registered eye-only inverse UV displacement; preserve eyelid and face silhouette."""
from pathlib import Path
import cv2
import numpy as np
from PIL import Image
B=Path(__file__).resolve().parents[1]; A=B/'godot-lab/assets'
# Coordinates in the canonical 1672x941 artwork. Positive source displacement
# moves the visible iris toward screen left (toward the viewer in this pose).
EYES=[('near',[(1208,157),(1214,156),(1221,156),(1227,157),(1232,160),(1235,165),(1234,169),(1230,170),(1225,168),(1219,166),(1214,164),(1210,161)],4.5,1219),('far',[(1259,181),(1262,180),(1267,180),(1271,181),(1274,185),(1275,189),(1273,192),(1270,193),(1267,190),(1265,187),(1261,185)],3.3,1266)]
MAX_SHIFT=5.0

def build():
    w,h=Image.open(A/'astra_splash.png').size
    field=np.zeros((h,w),np.float32)
    for name,points,shift,anchor in EYES:
        m=np.zeros((h,w),np.uint8);cv2.fillPoly(m,[np.array(points,np.int32)],1)
        # Fix the boundary and taper off near the eyelid. Keep inverse samples
        # inside each horizontal aperture; no translation of the whole eye.
        dist=cv2.distanceTransform(m,cv2.DIST_L2,5)
        for y in np.where(m.any(axis=1))[0]:
            xs=np.flatnonzero(m[y]);lo,hi=xs[0],xs[-1]
            if hi-lo<4:continue
            a=np.clip(anchor,lo+1,hi-1)
            x=xs.astype(np.float32)
            shape=np.where(x<=a,(x-lo)/max(a-lo,1),(hi-x)/max(hi-a,1))
            taper=np.clip((dist[y,xs]-1)/1.5,0,1)
            field[y,xs]=np.minimum(shift*shape*taper,np.maximum(0,hi-x)*.85)
    Image.fromarray(np.rint(field/MAX_SHIFT*255).astype('uint8')).convert('RGB').save(A/'gaze_field.png')
    return field
if __name__=='__main__':build()
