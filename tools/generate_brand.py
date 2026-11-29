"""Generate deterministic PNG brand assets without external packages."""
from pathlib import Path
from math import hypot, cos, sin, pi, exp
import struct
import zlib

OUT=Path(__file__).resolve().parents[1]/"game/assets/brand"
OUT.mkdir(parents=True,exist_ok=True)
NAVY=(11,16,32)
GOLD=(244,198,107)
PALE=(255,241,206)
VIOLET=(179,154,243)
STAR=[(64,7),(73,45),(107,64),(73,74),(64,121),(54,74),(21,64),(54,45)]
INNER=[(64,29),(67,52),(85,64),(67,69),(64,94),(60,69),(43,64),(60,52)]

def inside(x,y,poly):
    hit=False
    for i,(ax,ay) in enumerate(poly):
        bx,by=poly[(i+1)%len(poly)]
        if (ay>y)!=(by>y) and x<(bx-ax)*(y-ay)/(by-ay)+ax:
            hit=not hit
    return hit

def pixel(x,y):
    dx,dy=x-64,y-64
    r=hypot(dx,dy)
    glow=exp(-r*r/1800)
    c=tuple(round(v+glow*k) for v,k in zip(NAVY,(16,21,36)))
    if abs(r-46)<.9: c=GOLD
    if abs(r-38)<.55 and int((__import__('math').atan2(dy,dx)+pi)*14)%3==0: c=VIOLET
    ang=-pi/5
    u=dx*cos(ang)+dy*sin(ang)
    v=-dx*sin(ang)+dy*cos(ang)
    if abs(hypot(u/55,v/18)-1)<.025: c=GOLD
    if inside(x,y,STAR): c=GOLD
    if inside(x,y,INNER): c=(23,33,57)
    if r<5: c=PALE
    if hypot(x-24,y-87)<3: c=VIOLET
    if hypot(x-105,y-41)<4: c=GOLD
    return c

def png(name,size):
    rows=[]
    for y in range(size):
        row=bytearray([0])
        for x in range(size):
            samples=[pixel((x+dx)*128/size,(y+dy)*128/size) for dx,dy in ((.25,.25),(.75,.25),(.25,.75),(.75,.75))]
            row.extend(round(sum(c[k] for c in samples)/4) for k in range(3))
        rows.append(row)
    def chunk(tag,data):
        return struct.pack(">I",len(data))+tag+data+struct.pack(">I",zlib.crc32(tag+data)&0xffffffff)
    data=b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">2I5B",size,size,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(b"".join(rows),9))+chunk(b"IEND",b"")
    (OUT/name).write_bytes(data)
    print(name,size,len(data))

png("icon.png",192)
png("loading.png",384)
