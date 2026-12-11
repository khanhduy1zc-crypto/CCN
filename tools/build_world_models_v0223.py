"""Deterministic conversion of the tiny world-facing poses on APPROVED sheets.
Not a portrait crop: crops only the individual character poses from sprite grids.
The pose grids supply one drawing per direction/state, not a complete hand-drawn
multi-frame animation. Transition/in-between frames here are TECHNICAL and still
need a final pixel artist pass. Avoid reflection of a direction onto another.
"""
from __future__ import annotations
from pathlib import Path
import json
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/world_models'
OUT.mkdir(parents=True,exist_ok=True)
SRC=ROOT/'assets/approved_models/sheets'
FRAME_W,FRAME_H,FRAMES=64,96,6
DIRECTIONS=['S','SE','E','NE','N','NW','W','SW']
# Approved source grids are ordered S SW W NW N NE E SE. Map to game order.
SOURCE_INDEX=[0,7,6,5,4,3,2,1]
# Source cells are explicit; never derive a direction by flipping one pose.
profiles={
 'hero':dict(file='01_Phuong_Nguyen_model_sheet.png', x=[210,248,286,324,362,402,442,482],
             centers={'idle':76,'walk':113,'run':155,'attack':195,'hit':268,'death':290}, half=(17,20), states=['idle','walk','run','punch','kick','cast','hit','death']),
 'villager':dict(file='02_NPC_Dan_Thuong_Nam_model_sheet.png',x=[69,104,132,158,185,212,240,268],centers={'idle':143,'walk':188,'run':232},half=(13,19)),
 'female':dict(file='03_NPC_Dan_Thuong_Nu_model_sheet.png',x=[67,100,124,147,169,193,217,262],centers={'idle':142,'walk':188,'run':231},half=(12,18)),
 'smith':dict(file='04_NPC_Tho_Moc_model_sheet.png',x=[70,94,114,133,152,171,191,210],centers={'idle':142,'walk':187,'run':232},half=(11,18)),
 'waiter':dict(file='05_NPC_Tieu_Nhi_model_sheet.png',x=[62,92,113,134,154,174,193,193],centers={'idle':145,'walk':187,'run':232},half=(11,17)),
 'merchant':dict(file='06_NPC_Tiem_Co_Trung_model_sheet.png',x=[69,104,130,153,176,200,224,247],centers={'idle':139,'walk':171,'run':204},half=(11,17)),
 'guard':dict(file='07_NPC_Ho_Ve_model_sheet.png',x=[67,93,115,138,162,185,207,230],centers={'idle':139,'walk':173,'run':204},half=(11,17)),
 'cultivator':dict(file='08_NPC_Co_Su_model_sheet.png',x=[67,96,117,138,160,181,205,226],centers={'idle':139,'walk':172,'run':204},half=(11,17)),
 'elder':dict(file='08_NPC_Co_Su_model_sheet.png',x=[67,96,117,138,160,181,205,226],centers={'idle':139,'walk':172,'run':204},half=(11,17)),
}

# A premultiplied alpha cutout produced from the controlled, limited-tone
# approved sprite cell. Only retains the connected figure (no GUI/headings).
def extract(im,center_x,center_y,half):
 hx,hy=half
 x0=max(0,center_x-hx);y0=max(0,center_y-hy)
 x1=min(im.shape[1],center_x+hx+1);y1=min(im.shape[0],center_y+hy+1)
 patch=im[y0:y1,x0:x1]
 h,w=patch.shape[:2]
 border=np.concatenate([patch[:2,:,:].reshape(-1,3),patch[-2:,:,:].reshape(-1,3),patch[:,:2,:].reshape(-1,3),patch[:,-2:,:].reshape(-1,3)],axis=0)
 bg=np.median(border,axis=0)
 d=np.linalg.norm(patch.astype(np.float32)-bg,axis=2)
 # Ensure dark ponytail and fine robe detail remain, reject muted teal background.
 mask=np.uint8(d>23.0)
 mask[:2,:]=0;mask[-2:,:]=0;mask[:,:2]=0;mask[:,-2:]=0
 closed=cv2.morphologyEx(mask,cv2.MORPH_CLOSE,np.ones((2,2),dtype=np.uint8))
 num,labels,stats,_=cv2.connectedComponentsWithStats(closed,8)
 if num>1:
  valid=[i for i in range(1,num) if stats[i,4]>7]
  if valid:
   largest=max(valid,key=lambda i: stats[i,4])
   m=(labels==largest).astype(np.uint8)
  else:m=mask
 else:m=mask
 m=cv2.dilate(m,np.ones((2,2),np.uint8),iterations=1)
 out=np.zeros((h,w,4),dtype=np.uint8)
 out[:,:,:3]=patch
 out[:,:,3]=m*255
 # transparent RGB should not leak dark-background fringe
 out[:,:,0:3]*=m[:,:,None]
 return Image.fromarray(out,'RGBA')


def source_state(profile,state):
 if state in profile['centers']: return state
 if state in ('punch','kick','cast'):return 'attack'
 return 'idle'


def render_frame(pose:Image.Image,frame_i:int,state:str,seed:int,hero:bool)->Image.Image:
 # Keep a stable common anchor. Frame variants swap between approved walk/run
 # poses at the calling site. Decorative particles are drawn in RGBA per frame.
 frame=Image.new('RGBA',(FRAME_W,FRAME_H),(0,0,0,0))
 # Concept pixels are native artwork: crisp NEAREST resize, no smooth scaling.
 ratio=2 if hero else 2
 scaled=pose.resize((pose.width*ratio,pose.height*ratio),Image.Resampling.NEAREST)
 bbox=scaled.getbbox()
 if bbox:
  clipped=scaled.crop(bbox)
  # Character pose anchor: bottom of visible silhouette aligned to y=92.
  x=(FRAME_W-clipped.width)//2
  y=92-clipped.height
  frame.alpha_composite(clipped,(x,y))
 draw=ImageDraw.Draw(frame)
 if state=='cast' and hero:
  cx=FRAME_W//2+13; cy=42
  if frame_i in (1,2,3,4):
   draw.arc((cx-8-frame_i,cy-8,cx+8+frame_i,cy+8),210,340,fill=(76,203,241,240),width=2)
   draw.point((cx+12,cy-4+frame_i),(188,239,255,255))
 if state in ('punch','kick') and hero and frame_i in (2,3,4):
  x=FRAME_W//2+15; y=64 if state=='punch' else 78
  draw.line((x,y,x+5+frame_i,y-3),fill=(130,196,198,200),width=2)
 return frame

out_table={}
for skin,profile in profiles.items():
 im=np.array(Image.open(SRC/profile['file']).convert('RGB'))
 state_list=profile.get('states',['idle','walk','run'])
 out_table[skin]={}
 for state in state_list:
  atlas=Image.new('RGBA',(FRAME_W*FRAMES,FRAME_H*8))
  for out_row,source_col in enumerate(SOURCE_INDEX):
   # Preserve approved screen-facing orientations for 8-direction mapping.
   base_state=source_state(profile,state)
   for f in range(FRAMES):
    # walk/run borrow 2 independently illustrated poses from the approved art,
    # not mirrored images. These are technical in-betweens, not final keyframes.
    pose_state=base_state
    if state=='walk' and f in (2,5): pose_state='run'
    if state=='run' and f in (2,5): pose_state='walk'
    # attack/cast/hit/death use state-specific source pose; no stretching.
    if pose_state not in profile['centers']: pose_state='idle'
    cutout=extract(im,profile['x'][source_col],profile['centers'][pose_state],profile['half'])
    frame=render_frame(cutout,f,state,out_row,skin=='hero')
    atlas.alpha_composite(frame,(f*FRAME_W,out_row*FRAME_H))
  path=OUT/f'{skin}_{state}_8dir.png'
  atlas.save(path)
  out_table[skin][state]=str(path.relative_to(ROOT)).replace('\\','/')
 # NPC custom fallback states: use a real stationary/locomotion frame, but tag
 # as technical (the original concept has no approved hit/death poses).
 if skin !='hero':
  for state in ['hit','death']:
   source=Image.open(OUT/f'{skin}_idle_8dir.png').convert('RGBA')
   out_table[skin][state]=f'assets/world_models/{skin}_idle_8dir.png'

(OUT/'integration_manifest.json').write_text(json.dumps({
 'source':'11 user-approved model sheets (small sprite-pose grids, not portraits)',
 'frame_dimensions':[FRAME_W,FRAME_H], 'frames_per_direction':FRAMES,
 'world_directions':DIRECTIONS,
 'row_map':SOURCE_INDEX,
 'player_world_sprite': 'approved_pose_cutouts_with_technical_inbetweens',
 'npc_world_sprites': 'approved_pose_cutouts_with_partial_frame_coverage',
 'enemy_world_sprites':'legacy_unmodified_pending_approved_sprite_production',
 'sprite_sets':out_table
},ensure_ascii=False,indent=2))
print('Output:',len(list(OUT.glob('*.png'))),'RGBA world atlases at',OUT)
