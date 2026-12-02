"""Build feathered motion fields from the canonical flattened art; no hidden pixels invented."""
from pathlib import Path
import cv2
import numpy as np
from PIL import Image
B=Path(__file__).resolve().parents[1]; A=B/'godot-lab/assets'
W,H=Image.open(A/'astra_splash.png').size
# Coordinates manually registered on the 1000x563 review image, NOT segmentation masks.
def mask(poly,sigma):
    m=np.zeros((H,W),np.uint8); p=np.asarray(poly)*[W/1000,H/563]
    cv2.fillPoly(m,[p.astype(np.int32)],255)
    return cv2.GaussianBlur(m,(0,0),sigma).astype(np.float32)/255
hair=mask([(185,238),(246,162),(388,103),(518,133),(643,100),(674,153),(625,201),(594,228),(507,235),(443,276),(308,299),(213,281)],17)
cloth=mask([(43,366),(116,316),(216,326),(353,383),(491,352),(608,329),(635,369),(579,468),(575,563),(0,563),(0,490)],22)
protect=mask([(647,48),(741,42),(786,71),(801,129),(785,159),(825,211),(830,275),(872,334),(952,391),(975,461),(901,463),(861,419),(807,374),(780,329),(712,318),(635,301),(582,267),(503,285),(476,243),(548,216),(609,177)],13)
# Sword (including bright edge) and head/torso are exempt from local deformation.
sword=mask([(0,457),(456,248),(476,231),(514,259),(527,296),(477,292),(0,513)],11)
protection=np.maximum(protect,sword)
hair*=1-protection;cloth*=1-protection
near=mask([(0,425),(91,327),(216,304),(348,340),(488,298),(591,228),(638,111),(726,50),(797,101),(857,235),(884,328),(1000,426),(1000,563),(0,563)],55)
depth=np.clip(.12+.76*near+.20*hair,0,1)
fields=np.uint8(np.round(np.stack([depth,hair,cloth],axis=-1)*255));Image.fromarray(fields).save(A/'motion_fields.png')
# preview overlays on art for editorial audit
im=np.asarray(Image.open(A/'astra_splash.png').convert('RGB')).astype(float);overlay=np.stack([cloth,hair,np.zeros_like(hair)],-1)*255
out=np.clip(im*.72+overlay*.42,0,255).astype('uint8');Image.fromarray(out).resize((1000,563)).save(B/'qa/motion_mask_review.jpg',quality=92)
print('mask dimensions',W,H,'hair peak',hair.max(),'cloth peak',cloth.max())
