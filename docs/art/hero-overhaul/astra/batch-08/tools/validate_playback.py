"""Decode real video frames rather than trusting duration metadata."""
from pathlib import Path
import hashlib,json
import cv2
import numpy as np
B=Path(__file__).resolve().parents[1]
report={}
for filename in ('astra_splash_preview.mp4','astra_splash_720p.ogv'):
    c=cv2.VideoCapture(str(B/'qa'/filename)); hashes=set(); diffs=[]; prev=None; first=None; max_diff=0; count=0
    while True:
        ok,frame=c.read()
        if not ok:break
        assert frame.shape==(720,1280,3)
        hashes.add(hashlib.sha256(frame.tobytes()).hexdigest())
        if first is None:first=frame.copy()
        else:
            diffs.append(float(np.abs(frame.astype(np.int16)-prev.astype(np.int16)).mean()))
            max_diff=max(max_diff,int((np.max(np.abs(frame.astype(np.int16)-first.astype(np.int16)),axis=2)>15).sum()))
        prev=frame;count+=1
    c.release()
    assert count==384 and len(hashes)==384 and min(diffs)>0 and max_diff>10000,(filename,count,len(hashes),max_diff)
    report[filename]={'decoded_frames':count,'distinct_frames':len(hashes),'min_adjacent_mean_rgb_difference':min(diffs),'max_pixels_over_15_vs_first':max_diff}
    print('PASS',filename, count,'distinct decoded frames; max changed pixels >15:',max_diff)
assert (B/'qa/astra_splash_720p.ogv').read_bytes()==(B/'godot-lab/assets/astra_splash_720p.ogv').read_bytes()
(B/'qa/playback_report.json').write_text(json.dumps(report,indent=2)+'\n')
