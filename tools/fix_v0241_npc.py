"""Restore all relevant alpha islands from the native world-pose master.
This repairs clipped heads / half-bodies in v0.24 without using portraits.
Original cells sometimes contain 2 similarly sized body islands; RC1 kept only one.
The visual interpolation for NPC gait is provisional until separate hand-animated leg poses.
"""
from pathlib import Path
from PIL import Image
import numpy as np
from scipy import ndimage

ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/v024_source/npc_roles_master.png'
OUT=ROOT/'assets/v024'
ROLES=['elder','villager','female','smith','waiter','guard','merchant','cultivator']
STATES=['idle','walk','run','attack','cast','hit','death']

master=Image.open(SRC).convert('RGBA')

# Native NPC source is SEVEN physical pose rows with nonuniform vertical spacing,
# not eight. Equal 1/8 cropping in RC1 sliced heads and torsos.
# Physical pose sequence: front, 3/4 SE, side E, back N, back-left, side W, 3/4 SW.
POSE_ROWS=[(0,185),(185,347),(347,516),(516,689),(689,854),(854,1036),(1036,1214)]
ATLAS_TO_SOURCE=[0,1,2,2,3,4,5,6] # NE unavailable in source; 3 is clearly a temporary stand-in.

def source_cell(column,row):
    x0,x1=round(column*master.width/8),round((column+1)*master.width/8)
    source_row=ATLAS_TO_SOURCE[row]
    y0,y1=POSE_ROWS[source_row]
    return master.crop((x0,y0,x1,y1))

def corrected_base(column,row):
    image=source_cell(column,row)
    a=np.asarray(image,dtype=np.uint8).copy()
    mask=a[:,:,3]>=42
    labels,count=ndimage.label(mask)
    if count:
        sizes=np.bincount(labels.ravel());sizes[0]=0
        biggest=int(max(sizes))
        # Keep major separate body regions (the previous pipeline silently lost them).
        valid=(sizes>=max(18,biggest//11))
        valid[0]=False
        keep=valid[labels]
        a[~keep]=0
        a[:,:,3]=np.where(keep,255,0).astype(np.uint8)
    image=Image.fromarray(a,'RGBA')
    bbox=image.getchannel('A').getbbox()
    return image.crop(bbox) if bbox else Image.new('RGBA',(1,1))


def output_frame(pose,state,f):
    # Pixel-perfect palette and 2x export; all work on source world poses.
    scale=min(58/pose.width,88/pose.height)
    finalw=max(2,round(pose.width*scale)//2*2)
    finalh=max(2,round(pose.height*scale)//2*2)
    small=pose.resize((finalw//2,finalh//2),Image.Resampling.LANCZOS)
    alpha=small.getchannel('A')
    rgba=small.convert('RGB').quantize(colors=40,method=Image.Quantize.MEDIANCUT).convert('RGBA')
    rgba.putalpha(alpha.point(lambda x:255 if x>=92 else 0))
    sprite=rgba.resize((finalw,finalh),Image.Resampling.NEAREST)
    xs=0;dy=0
    if state=='idle': dy=[0,-1,-1,0,1,0][f]
    elif state=='walk': xs=[-1,0,1,0,-1,1][f];dy=[0,-1,0,1,0,-1][f]
    elif state=='run': xs=[-2,0,2,1,-2,1][f];dy=[0,-2,-1,2,0,-1][f]
    elif state=='attack':xs=[0,0,2,3,1,0][f]
    elif state=='cast':dy=[0,-1,-2,-2,-1,0][f]
    elif state=='hit':xs=[0,-2,-3,-2,0,0][f]
    elif state=='death':dy=min(5,f)
    frame=Image.new('RGBA',(64,96))
    frame.alpha_composite(sprite,((64-sprite.width)//2+xs,96-sprite.height-3+dy))
    return frame

for roleidx,role in enumerate(ROLES):
    bases=[corrected_base(roleidx,row) for row in range(8)]
    for state in STATES:
        atlas=Image.new('RGBA',(64*6,96*8))
        for row,pose in enumerate(bases):
            for f in range(6):
                atlas.alpha_composite(output_frame(pose,state,f),(f*64,row*96))
        atlas.save(OUT/f'npc_{role}_{state}_8dir.png',compress_level=6)
print('NPC atlases repaired:',len(ROLES)*len(STATES))
