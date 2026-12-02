"""Editorial cutouts registered on the canonical splash. Hidden scenery is an estimate.
The original pixels remain the authority; only the selected silhouettes can move.
"""
from pathlib import Path
import cv2
import numpy as np
import json
from scipy.ndimage import distance_transform_edt
B=Path(__file__).resolve().parents[1]; A=B/'godot-lab/assets'
art=cv2.imread(str(A/'astra_splash.png')); H,W=art.shape[:2]
cv2.setNumThreads(2)
# Coordinates in the 2x review crops: hair origin (175,100), cloth origin (0,300), on a 1000x563 review.
REGIONS=[
 ('hair_arc',(175,100),[(197,155),(192,133),(197,108),(212,81),(235,61),(264,45),(289,36),(322,35),(357,39),(395,50),(431,65),(451,77),(446,88),(426,78),(389,63),(355,53),(322,49),(292,52),(270,63),(250,82),(235,103),(223,126),(221,148),(234,162),(220,168)], 270,403,147, 22.0,0.038,0.0),
 ('hair_lock',(175,100),[(162,219),(177,193),(213,169),(256,152),(300,137),(341,126),(377,123),(416,125),(454,130),(489,138),(516,153),(536,176),(557,192),(584,209),(613,221),(639,230),(643,244),(608,244),(571,232),(535,216),(501,195),(473,180),(443,174),(412,175),(378,185),(351,201),(329,222),(319,248),(320,273),(330,293),(350,306),(368,313),(348,318),(320,308),(294,290),(276,265),(268,241),(268,221),(275,199),(251,209),(226,225),(202,235),(182,236),(169,232)], 256,489,205, 28.0,0.032,0.8),
 ('cloth_fold',(0,300),[(363,330),(377,306),(397,279),(419,258),(449,240),(479,228),(512,224),(546,227),(585,237),(623,252),(664,273),(700,299),(730,327),(753,361),(766,386),(744,393),(717,383),(685,372),(651,369),(617,373),(582,382),(547,398),(520,422),(494,445),(464,432),(433,416),(405,398),(397,379),(392,352),(387,326),(376,319)], 187,374,468, 30.0,0.040,1.35),
 ('cloth_tip',(0,300),[(234,520),(240,484),(252,449),(270,420),(293,402),(318,391),(346,387),(373,391),(402,399),(435,414),(462,430),(491,445),(473,462),(452,482),(427,503),(405,525),(376,526),(346,526),(318,526),(285,526),(258,526)], 124,240,528, 24.0,0.032,2.1),
]
# Additional loose locks, in reference coordinates (not the 2x crops).
EXTRA = [
 ('hair_upper', [(408,155),(400,135),(405,119),(424,108),(450,106),(480,111),(514,127),(548,135),(580,133),(610,118),(630,104),(637,111),(616,133),(592,147),(562,153),(528,145),(491,130),(460,119),(438,118),(426,128),(422,146),(435,162),(431,174)], .40,.64, .245, 17.,.021,1.10),
 ('hair_crown_stream', [(466,102),(457,89),(459,78),(472,69),(490,66),(506,70),(520,79),(536,90),(555,91),(571,85),(591,85),(610,94),(638,98),(651,96),(654,104),(638,113),(616,109),(594,100),(575,97),(555,102),(537,104),(516,93),(501,80),(487,75),(477,78),(470,85),(472,95),(490,112),(482,117)], .455,.66,.174, 12.,.018,2.1),
 ('hair_left_trails', [(207,291),(213,274),(228,260),(250,255),(269,260),(284,272),(302,280),(326,280),(350,268),(375,259),(398,255),(421,259),(436,265),(433,274),(410,269),(386,273),(358,283),(330,291),(304,293),(280,281),(258,269),(244,267),(228,275),(219,287),(221,300)], .20,.44,.48, 23.,.021,1.65),
 ('hair_middle_stream', [(435,154),(460,150),(488,154),(514,166),(543,166),(569,151),(594,132),(625,113),(649,101),(666,94),(661,110),(649,129),(634,143),(613,157),(587,178),(556,192),(527,194),(499,184),(471,171),(447,165)], .435,.67,.30, 15.,.015,2.7),
 ('hair_under_arm', [(550,274),(571,264),(593,256),(617,248),(639,236),(656,217),(678,204),(686,209),(680,230),(666,251),(642,269),(615,281),(584,287),(562,297),(553,309),(548,299)], .545,.69,.47, 15.,.016,3.3),
 ('hair_right_wisps', [(781,171),(801,179),(821,194),(842,199),(860,211),(870,228),(875,245),(866,262),(852,271),(838,272),(840,266),(855,259),(862,248),(861,236),(851,225),(837,221),(824,218),(811,205),(797,194),(783,188)], .875,.78,.39, 14.,.016,4.1),
]
# Two independent RGB masks for specular travel: blade and armor, protected from wind.
def poly(points):
    m=np.zeros((H,W),np.uint8); pts=np.round(np.array(points)*[W/1000,H/563]).astype(np.int32);cv2.fillPoly(m,[pts],255,lineType=cv2.LINE_AA);return m
blade=poly([(0,474),(432,283),(470,266),(480,277),(452,294),(0,497)])
guard=poly([(434,236),(448,234),(476,252),(495,257),(519,247),(535,250),(525,264),(507,281),(526,308),(541,322),(534,331),(510,304),(490,290),(472,287),(450,294),(438,285),(456,274),(441,251)])
blade=np.maximum(blade,guard)
armor=np.maximum.reduce([poly(p) for p in [[(604,149),(644,120),(681,132),(703,159),(680,179),(650,187),(621,177)],[(543,200),(575,192),(608,191),(616,213),(593,234),(566,246),(548,239)],[(709,164),(758,171),(790,185),(809,209),(812,234),(793,246),(766,232),(729,213)],[(729,251),(762,258),(781,280),(820,305),(832,324),(812,339),(781,320),(740,301),(717,285)],[(843,326),(870,337),(905,372),(916,388),(906,402),(889,394),(866,373),(846,354)],[(607,467),(634,449),(674,437),(704,448),(706,474),(691,507),(671,537),(635,555),(614,534)]]])
# Exclude rigid artwork & the gaze from moving masks; keep original sword silhouette.
protect=cv2.dilate(blade,np.ones((7,7),np.uint8)); protect=np.maximum(protect,armor);protect=np.maximum(protect,poly([(668,45),(752,47),(784,75),(790,133),(773,163),(745,172),(706,155),(679,126),(660,94)]))
union=np.zeros((H,W),np.uint8); masks=[]; layer_info=[]
entries=[(name,np.asarray(pts)/2+np.asarray(origin),tip/1000,root/1000,center/563,amp,twist,phase,False) for name,origin,pts,tip,root,center,amp,twist,phase in REGIONS]
entries += [(name,pts,tip,root,center,amp,twist,phase,True) for name,pts,tip,root,center,amp,twist,phase in EXTRA]
for name,p,tip,root,center,amp,twist,phase,extra in entries:
    m=poly(p);
    if extra:
        # Reject blue/purple sky in loose tracing polygons. Gold/peach strands survive.
        b,g,r=art.astype(np.int16).transpose(2,0,1); warm=(r-b>12)&(r-g>1)&(r>95)
        warm=cv2.morphologyEx(warm.astype(np.uint8),cv2.MORPH_CLOSE,np.ones((3,3),np.uint8));m[warm==0]=0
    m[protect>0]=0; m[union>0]=0
    # Soften just one source-pixel edge; larger feathers reproduce the old rubber warp.
    m=cv2.GaussianBlur(m,(3,3),.55);m[m<3]=0;m[union>0]=0;m[protect>0]=0
    masks.append(m);union=np.maximum(union,m)
    # Straight alpha with 3px color bleed for filtering.
    distance,idx=distance_transform_edt(m==0,return_indices=True)
    rgb=art[idx[0],idx[1]].copy();rgb[distance>3]=0
    rgba=np.dstack([rgb,m]);cv2.imwrite(str(A/(name+'.png')),rgba)
    layer_info.append(dict(name=name,tip=tip,root=root,center=center,amplitude_px=amp,twist=twist,phase=phase))
# Inpaint only a band inside the cutouts. Deep interior stays unobserved during the small wind amplitudes.
# Full masks allow static plate to be inspected; texture continuation is approximate, not a true background reconstruction.
plate=cv2.inpaint(art,(union>0).astype(np.uint8)*255,7,cv2.INPAINT_TELEA)
plate[union==0]=art[union==0];cv2.imwrite(str(A/'static_plate.png'),plate)
# Specular mask weighted toward bright/gold pixels, with tight highlights and softer bloom.
bgr=art.astype(np.float32)/255.; lum=.2126*bgr[:,:,2]+.7152*bgr[:,:,1]+.0722*bgr[:,:,0]
light=np.clip((lum-.45)/.5,0,1)**1.7
sword=blade.astype(np.float32)/255*light; metal=armor.astype(np.float32)/255*light
spec=np.uint8(np.round(np.stack([np.maximum(sword,metal),metal,sword],axis=-1)*255));cv2.imwrite(str(A/'specular_fields.png'),spec)
# Diagnostic overlay with actual mask boundaries.
review=art.copy();colors=[(255,140,30),(255,80,180),(55,230,65),(50,170,255)]
for i,m in enumerate(masks):
    c=colors[i%len(colors)]
    b=m.astype(np.float32)/255*.40;review=np.uint8(review*(1-b[:,:,None])+np.array(c)*b[:,:,None]);contours,_=cv2.findContours((m>100).astype(np.uint8),cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_SIMPLE);cv2.drawContours(review,contours,-1,c,2)
cv2.imwrite(str(B/'qa/wind_layer_review.jpg'),cv2.resize(review,(1000,563)),[cv2.IMWRITE_JPEG_QUALITY,94])
(B/'wind_layers.json').write_text(json.dumps({'layers':layer_info,'source_pixels':[W,H],'plate_reconstructed_pixels':int((union>0).sum()),'notes':'Static plate inpainted inside selected cutouts only; no temporal displacement of background.'},indent=2)+'\n')
print('built independent RGBA layers; reconstructed plate pixels',int((union>0).sum()))
