"""CPU reference for isolated wind layers and localized specular animation."""
import argparse, subprocess, math, json
from pathlib import Path
import cv2
import numpy as np
B=Path(__file__).resolve().parents[1]; A=B/'godot-lab/assets'
cv2.setNumThreads(2)
def smooth(a,b,t):
    x=max(0.,min(1.,(t-a)/(b-a)));return x*x*(3.-2.*x)
def gaze_at(seconds):
    t=seconds%8.;return smooth(1.5,2.,t)*(1.-smooth(7.,7.7,t))
STARS=[(.649,143/563,1.4,.023),(.768,190/563,4.2,.023),(.801,322/563,2.1,.023),(.657,482/563,5.3,.022)]
class Renderer:
    def __init__(self,w,h):
        self.w,self.h=w,h; self.art=cv2.imread(str(A/'astra_splash.png'));self.sh,self.sw=self.art.shape[:2]
        self.x,self.y=np.meshgrid((np.arange(w,dtype=np.float32)+.5)/w,(np.arange(h,dtype=np.float32)+.5)/h)
        ratio=(w/h)/(self.sw/self.sh);self.qx=(self.x-.5)*min(1,ratio)+.5;self.qy=(self.y-.5)*min(1,1/ratio)+.5
        self.mx=self.qx*self.sw-.5; self.my=self.qy*self.sh-.5
        self.base=self.remap(self.art,self.mx,self.my).astype(np.float32)
        self.plate=self.remap(cv2.imread(str(A/'static_plate.png')),self.mx,self.my).astype(np.float32)
        self.rest=self.plate.copy();self.layers=[]
        for info in json.loads((B/'wind_layers.json').read_text())['layers']:
            image=cv2.imread(str(A/(info['name']+'.png')),cv2.IMREAD_UNCHANGED); alpha=image[:,:,3]
            ys,xs=np.where(alpha>0); pad=110
            # Limit work to the region where the independent layer can be visible.
            valid=(self.mx>=xs.min()-pad)&(self.mx<=xs.max()+pad)&(self.my>=ys.min()-pad)&(self.my<=ys.max()+pad)
            ry,rx=np.where(valid)
            if len(rx)==0:continue
            region=np.s_[ry.min():ry.max()+1,rx.min():rx.max()+1]; qx=self.qx[region];qy=self.qy[region]
            layer=self.remap(image,self.mx[region],self.my[region],True).astype(np.float32)
            self.rest[region]=self.over(self.rest[region],layer)
            self.layers.append((info,image,region,qx,qy))
        field=cv2.imread(str(A/'gaze_field.png'),0); self.gaze=self.remap(field,self.mx,self.my).astype(np.float32)*5./255.
        spec=self.remap(cv2.imread(str(A/'specular_fields.png')),self.mx,self.my).astype(np.float32)/255.
        self.blade,self.metal=spec[:,:,2],spec[:,:,1]
        self.stars=[]
        for x,y,lag,radius in STARS:
            dx=np.abs((self.qx-x)*self.sw/self.sh)/radius;dy=np.abs(self.qy-y)/radius;d2=dx*dx+dy*dy
            edge=np.clip((np.sqrt(d2)-.7)/.3,0,1);edge=1-edge*edge*(3-2*edge)
            v=(.48*np.exp(-d2*13)+.40*(np.exp(-dy*dy*115-dx*dx*2.8)+np.exp(-dx*dx*115-dy*dy*2.8))+.22*np.exp(-d2*3.6))*edge
            self.stars.append((lag,v))
    @staticmethod
    def remap(im,x,y,transparent=False):return cv2.remap(im,x.astype(np.float32),y.astype(np.float32),cv2.INTER_LINEAR,borderMode=cv2.BORDER_CONSTANT if transparent else cv2.BORDER_REPLICATE)
    @staticmethod
    def over(dst,src):return src[:,:,:3]*(src[:,:,3:4]/255.)+dst*(1-src[:,:,3:4]/255.)
    def render(self,phase,strength=1,particles=True,gaze=True,wind=True,shine=True):
        master=phase%1.; sword_cycle=master<.5; phase=(master*2)%1.;t=phase*math.tau
        amount=gaze_at(phase*8.) if gaze else 0.
        pix=self.base.copy() if not (amount and strength) else self.remap(self.art,self.mx+strength*amount*self.gaze,self.my).astype(np.float32)
        if wind and strength and phase:
            animated=self.plate.copy()
            for info,image,region,qx,qy in self.layers:
                tip,root,center,amp,twist,lag=(info[k] for k in ('tip','root','center','amplitude_px','twist','phase'))
                sx=1+strength*.018*(math.cos(2*t+lag)-math.cos(lag));x=np.where((qx-root)*(tip-root)>0,root+(qx-root)/sx,qx)
                w=np.clip((root-x)/(root-tip),0,1);w=w*w*(3-2*w);a=lag-w*1.2
                dy=strength*w*amp/self.sh*.85*(np.sin(2*t+a)-np.sin(a));sy=1+strength*w*twist*(np.cos(2*t+a)-np.cos(a))
                y=center+(qy-center-dy)/sy
                layer=self.remap(image,x*self.sw-.5,y*self.sh-.5,True).astype(np.float32)
                animated[region]=self.over(animated[region],layer)
            pix=np.clip(pix+animated-self.rest,0,255)
        if shine and strength:
            bp=np.clip((phase*8-.8)/2.5,0,1);ap=(phase+.48)%1
            along=((self.qx-.525)*(-.525)+(self.qy-.455)*.410)/(.525**2+.410**2)
            d=(along-bp)/.075;ad=(self.qy+.32*self.qx-(.21+1.08*ap))/.063
            light=sword_cycle*self.blade*np.exp(-d*d)*2.1*smooth(0,.055,bp)*(1-smooth(.945,1,bp))+self.metal*np.exp(-ad*ad)*1.25*math.sin(math.pi*ap)**2
            for lag,star in self.stars:light+=1.8*star*max(0,math.cos(t+lag))**6
            for i,color in enumerate((.48,.83,1.)):pix[:,:,i]=255-(255-pix[:,:,i])*(1-np.clip(strength*light*color,0,.95))
        pix=np.clip(np.rint(pix),0,255).astype(np.uint8)
        if particles and strength:
            for i in range(96):
                theta=t+i*2.39996323; x=int((.06+.88*((i*.61803398875)%1)+.019*math.cos(theta))*self.w); y=int((.08+.84*((i*.41421356237)%1)+.035*math.sin(theta))*self.h); r=(1+(i%3)*.55)*self.h/720; a=.70*(.5-.5*math.cos(theta*2)); radius=max(1,int(round(r*3))); x0=max(0,x-radius-1);x1=min(self.w,x+radius+2);y0=max(0,y-radius-1);y1=min(self.h,y+radius+2)
                if x1<=x0 or y1<=y0:continue
                roi=pix[y0:y1,x0:x1]; layer=roi.copy();cv2.circle(layer,(x-x0,y-y0),radius,(51,171,255),-1,cv2.LINE_AA);cv2.addWeighted(layer,a*.13,roi,1-a*.13,0,dst=roi);layer=roi.copy();cv2.line(layer,(x-x0-max(1,int(r)),y-y0+max(1,int(r*2))),(x-x0+max(1,int(r)),y-y0-max(1,int(r*2))),(166,235,255),1,cv2.LINE_AA);cv2.circle(layer,(x-x0,y-y0),max(1,int(round(r*.7))),(200,245,255),-1,cv2.LINE_AA);cv2.addWeighted(layer,a,roi,1-a,0,dst=roi)
        return pix,(float(self.qx.min()),float(self.qx.max()),float(self.qy.min()),float(self.qy.max()))
def main():
    p=argparse.ArgumentParser();p.add_argument('--width',type=int,default=1280);p.add_argument('--height',type=int,default=720);p.add_argument('--fps',type=int,default=24);p.add_argument('--out',type=Path,default=B/'qa/astra_splash_preview.mp4');args=p.parse_args()
    r=Renderer(args.width,args.height); n=16*args.fps; ext=args.out.suffix.lower(); codec=['-c:v','libtheora','-q:v','8'] if ext=='.ogv' else ['-c:v','libx264','-preset','fast','-crf','17','-movflags','+faststart']; cmd=['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','bgr24','-s',f'{args.width}x{args.height}','-r',str(args.fps),'-i','-','-an',*codec,'-pix_fmt','yuv420p',str(args.out)]; proc=subprocess.Popen(cmd,stdin=subprocess.PIPE)
    try:
        for k in range(n):proc.stdin.write(r.render(k/n)[0].tobytes())
    finally:proc.stdin.close()
    if proc.wait()!=0:raise RuntimeError('ffmpeg failed')
    print(f'{n} frames, 16 seconds, {args.width}x{args.height}: {args.out}')
if __name__=='__main__':main()
