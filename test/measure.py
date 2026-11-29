#!/usr/bin/env python3
"""Print bounding boxes of the red/yellow/green dots in a screenshot (device px)."""
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert('RGB'); W,H = im.size
def box(pred):
    xs=[];ys=[]
    for y in range(H):
        for x in range(W):
            r,g,b = im.getpixel((x,y))
            if pred(r,g,b): xs.append(x); ys.append(y)
    return (min(xs),min(ys),max(xs),max(ys)) if xs else None
for name,p in [('red',lambda r,g,b:r>150 and g<120 and b<120),('yellow',lambda r,g,b:r>180 and g>120 and b<80),('green',lambda r,g,b:g>120 and r<90 and b<90)]:
    b=box(p)
    if b: print(name, 'box',b,'size',b[2]-b[0]+1,b[3]-b[1]+1,'center',(b[0]+b[2])/2,(b[1]+b[3])/2)
