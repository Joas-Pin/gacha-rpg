"""Exact FK, LBS and signed-area routines inherited from Batch 06."""
import math
import numpy as np
def fk(bones,angles):
    out={}
    for b in bones:
        x,y=b['parent_offset_px']; a=math.radians(angles.get(b['id'],0)); par=b['parent']
        if par:
            px,py,pa=out[par]; x,y=px+x*math.cos(pa)-y*math.sin(pa),py+x*math.sin(pa)+y*math.cos(pa);a+=pa
        out[b['id']]=(x,y,a)
    return out
def transform(v,ids,W,pose,byid):
    out=np.zeros_like(v,dtype=float)
    for i,k in enumerate(ids):
        x,y,a=pose[k]; p=v-np.array(byid[k]['global_px']); R=np.array([[math.cos(a),-math.sin(a)],[math.sin(a),math.cos(a)]])
        out+=(p@R.T+[x,y])*W[:,i,None]
    return out
def area(v,t):
    a=v[t[:,1]]-v[t[:,0]];b=v[t[:,2]]-v[t[:,0]];return a[:,0]*b[:,1]-a[:,1]*b[:,0]
