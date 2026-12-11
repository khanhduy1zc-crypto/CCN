"""Build v0.24 native world atlases from purpose-generated sprite masters.

The masters are grids created for world animation, not portraits.  This script
normalises their cells to the fixed Godot atlas contract, reduces them to a
clean native pixel palette, and never reads the v0.23 production sprites.
"""
from pathlib import Path
from PIL import Image, ImageChops
import json, hashlib
import numpy as np
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets" / "v024_source"
OUT = ROOT / "assets" / "v024"
PICKUPS = ROOT / "assets" / "world_pickups"
OUT.mkdir(parents=True, exist_ok=True)
PICKUPS.mkdir(parents=True, exist_ok=True)

DIRS = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
HERO_STATES = ["idle","walk","run","punch","kick","cast","hit","death","ride_idle","ride_move"]
BEAST_STATES = {
    "wolf":["idle","walk","run","attack","hit","death"],
    "wolf_crazy":["idle","walk","run","attack","hit","death"],
    "wolf_king":["idle","walk","run","attack","hit","death"],
    "boar":["idle","walk","run","charge","attack","hit","death"],
}
NPC_ROLES = ["elder","villager","female","smith","waiter","guard","merchant","cultivator"]
NPC_STATES = ["idle","walk","run","attack","cast","hit","death"]

def cell(sheet: Image.Image, cols: int, rows: int, col: int, row: int) -> Image.Image:
    x0, x1 = round(col*sheet.width/cols), round((col+1)*sheet.width/cols)
    y0, y1 = round(row*sheet.height/rows), round((row+1)*sheet.height/rows)
    return sheet.crop((x0,y0,x1,y1)).convert("RGBA")

def clean(im: Image.Image, components: int=1) -> Image.Image:
    arr=np.array(im,dtype=np.uint8)
    mask=arr[:,:,3] >= 42
    labels,count=ndimage.label(mask)
    if count:
        sizes=np.bincount(labels.ravel()); sizes[0]=0
        order=np.argsort(sizes)[::-1]
        biggest=max(1,int(sizes[order[0]]))
        keep=np.zeros_like(mask)
        for idx in order[:components]:
            if sizes[idx] < max(10,biggest//8): break
            keep |= labels==idx
        arr[~keep]=0
        arr[:,:,3]=np.where(keep,255,0).astype(np.uint8)
    im=Image.fromarray(arr,"RGBA")
    box = im.getchannel("A").getbbox()
    return im.crop(box) if box else Image.new("RGBA",(1,1))

def pixel_sprite(raw: Image.Image, frame_size: tuple[int,int], max_size: tuple[int,int],
                 x_shift: int=0, y_shift: int=0, palette: int=40, components: int=1) -> Image.Image:
    raw = clean(raw,components)
    mw,mh = max_size
    scale = min(mw/raw.width, mh/raw.height)
    target = (max(1,round(raw.width*scale)), max(1,round(raw.height*scale)))
    small = raw.resize((max(1,target[0]//2),max(1,target[1]//2)),Image.Resampling.LANCZOS)
    alpha = small.getchannel("A")
    rgb = small.convert("RGB").quantize(colors=palette, method=Image.Quantize.MEDIANCUT).convert("RGBA")
    rgb.putalpha(alpha.point(lambda a: 255 if a >= 92 else 0))
    sprite = rgb.resize((rgb.width*2,rgb.height*2),Image.Resampling.NEAREST)
    fw,fh = frame_size
    frame = Image.new("RGBA",(fw,fh))
    x = (fw-sprite.width)//2 + x_shift
    y = fh-sprite.height-3 + y_shift
    frame.alpha_composite(sprite,(x,y))
    return frame

def tint(im: Image.Image, mul: tuple[float,float,float]) -> Image.Image:
    out=im.copy(); p=out.load()
    for y in range(out.height):
        for x in range(out.width):
            r,g,b,a=p[x,y]
            if a: p[x,y]=(min(255,int(r*mul[0])),min(255,int(g*mul[1])),min(255,int(b*mul[2])),a)
    return out

def save_atlas(name: str, frames: list[list[Image.Image]], fw: int, fh: int):
    atlas=Image.new("RGBA",(fw*6,fh*8))
    for row in range(8):
        for col in range(6):
            atlas.alpha_composite(frames[row][col],(col*fw,row*fh))
    path=OUT/f"{name}_8dir.png"; tmp=path.with_suffix(".png.building")
    atlas.save(tmp,format="PNG",compress_level=6)
    tmp.replace(path)
    return path

hero_walk=Image.open(SRC/"hero_walk_master.png").convert("RGBA")
hero_act=Image.open(SRC/"hero_actions_master.png").convert("RGBA")
hero_cols={"idle":0,"run":1,"punch":2,"kick":3,"cast":4,"hit":5,"death":6,"ride_idle":7,"ride_move":7}
for state in HERO_STATES:
    rows=[]
    for row in range(8):
        action_row=1 if row==7 else row
        idle=cell(hero_act,8,8,0,action_row)
        pose=cell(hero_act,8,8,hero_cols.get(state,0),action_row)
        if row==7:
            idle=idle.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            pose=pose.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        seq=[]
        for f in range(6):
            if state=="walk":
                raw=cell(hero_walk,6,8,f,row); dy=[0,-2,0,1,0,-1][f]
            elif state=="run":
                raw=cell(hero_walk,6,8,f,row); dy=[1,-3,-1,1,0,-2][f]
            elif state=="idle":
                raw=idle; dy=[0,0,-1,-1,0,1][f]
            elif state in ("punch","kick","cast"):
                raw=pose if f in (2,3,4) else idle; dy=[0,0,-2,-2,-1,0][f]
            elif state=="hit":
                raw=pose if f in (1,2,3) else idle; dy=0
            elif state=="death":
                raw=idle if f==0 else (cell(hero_act,8,8,5,action_row) if f==1 else pose); dy=min(3,f)
                if row==7 and f==1: raw=raw.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            else:
                raw=pose; dy=[0,-1,0,1,0,-1][f] if state=="ride_move" else 0
            seq.append(pixel_sprite(raw,(64,96),(58,88),y_shift=dy))
        rows.append(seq)
    save_atlas("hero_"+state,rows,64,96)

wolf_walk=Image.open(SRC/"wolf_walk_master.png").convert("RGBA")
wolf_act=Image.open(SRC/"wolf_actions_master.png").convert("RGBA")
boar_walk=Image.open(SRC/"boar_walk_master.png").convert("RGBA")
boar_act=Image.open(SRC/"boar_actions_master.png").convert("RGBA")

def beast_atlases(kind, walk_sheet, action_sheet, action_cols, variant_mul=(1,1,1)):
    for state in BEAST_STATES[kind]:
        rows=[]
        for row in range(8):
            idle=cell(action_sheet,6,8,0,row)
            col=action_cols.get(state,0)
            pose=cell(action_sheet,6,8,col,row)
            seq=[]
            for f in range(6):
                if state in ("walk","run"):
                    raw=cell(walk_sheet,6,8,f,row); dy=[0,-2,0,2,0,-1][f] if state=="run" else [0,-1,0,1,0,-1][f]
                elif state=="idle":
                    raw=idle; dy=[0,0,-1,-1,0,1][f]
                elif state=="death":
                    raw=idle if f==0 else pose; dy=min(3,f)
                else:
                    raw=pose if f in (1,2,3,4) else idle; dy=[0,-1,-2,-1,0,0][f]
                fr=pixel_sprite(raw,(128,96),(116,88),y_shift=dy,palette=36)
                if variant_mul!=(1,1,1): fr=tint(fr,variant_mul)
                seq.append(fr)
            rows.append(seq)
        save_atlas(kind+"_"+state,rows,128,96)

beast_atlases("wolf",wolf_walk,wolf_act,{"idle":0,"run":1,"attack":2,"hit":3,"death":4})
beast_atlases("wolf_crazy",wolf_walk,wolf_act,{"idle":0,"run":1,"attack":2,"hit":3,"death":4},(1.12,.77,.73))
beast_atlases("wolf_king",wolf_walk,wolf_act,{"idle":0,"run":1,"attack":2,"hit":3,"death":4},(.78,.83,1.13))
beast_atlases("boar",boar_walk,boar_act,{"idle":0,"run":1,"charge":2,"attack":3,"hit":4,"death":5})

npcs=Image.open(SRC/"npc_roles_master.png").convert("RGBA")
for role_idx,role in enumerate(NPC_ROLES):
    for state in NPC_STATES:
        rows=[]
        for row in range(8):
            raw=cell(npcs,8,8,role_idx,row)
            seq=[]
            for f in range(6):
                dy=[0,0,-1,-1,0,1][f]
                xs=0
                if state in ("walk","run"):
                    dy=([0,-2,0,2,0,-1] if state=="run" else [0,-1,0,1,0,-1])[f]
                    xs=[0,1,0,-1,0,1][f]
                elif state=="attack": xs=[0,0,2,3,1,0][f]
                elif state=="cast": dy=[0,-1,-2,-2,-1,0][f]
                elif state=="hit": xs=[0,-2,-3,-2,0,0][f]
                elif state=="death": dy=min(5,f)
                seq.append(pixel_sprite(raw,(64,96),(58,88),x_shift=xs,y_shift=dy,palette=36))
            rows.append(seq)
        save_atlas("npc_"+role+"_"+state,rows,64,96)

mob=Image.open(SRC/"mobility_master.png").convert("RGBA")
def mobility_atlas(mode,state):
    rows=[]
    for row in range(8):
        base_col=0 if mode=="sword" else 2
        alt_col=1 if mode=="sword" else 3
        seq=[]
        for f in range(6):
            col=alt_col if (state=="move" and f%2) or (mode=="wings" and f in (1,2,4)) else base_col
            raw=cell(mob,4,8,col,row)
            maxsz=(116,72) if mode=="sword" else (122,108)
            fr=pixel_sprite(raw,(128,128),maxsz,y_shift=(2 if mode=="sword" else -1),palette=42,components=2)
            if state in ("activate","end"):
                # Preserve the readable silhouette while the animator handles timing.
                fr.putalpha(fr.getchannel("A").point(lambda a: int(a*(0.45+0.11*f if state=="activate" else 1.0-0.11*f))))
            seq.append(fr)
        rows.append(seq)
    save_atlas("mobility_"+mode+"_"+state,rows,128,128)
for mode in ("sword","wings"):
    for state in ("idle","move","activate","end"): mobility_atlas(mode,state)

items=Image.open(SRC/"pickups_master.png").convert("RGBA")
item_names=["herb","hide","meat","fang","ore","boar_hide","boar_meat","boar_tusk","wood","ore","material","gu_food"]
for idx,name in enumerate(item_names):
    raw=cell(items,4,3,idx%4,idx//4)
    out=pixel_sprite(raw,(48,48),(44,42),palette=32)
    path=PICKUPS/f"{name}.png"; tmp=path.with_suffix(".png.building")
    out.save(tmp,format="PNG",compress_level=6); tmp.replace(path)

files=sorted(OUT.glob("*.png"))
manifest={
  "version":"0.24",
  "source":"purpose-generated transparent world pose grids; no portrait input; no v0.23 sprite input",
  "directions":DIRS,
  "hero_states":HERO_STATES,
  "npc_roles":NPC_ROLES,
  "npc_states":NPC_STATES,
  "beasts":BEAST_STATES,
  "mobility_frame":[128,128],
  "files":{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
}
(ROOT/"docs"/"SPRITE_MANIFEST_V024.json").write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding="utf8")
print("v0.24 atlases:",len(files),"pickups:",len(item_names))

# v0.24.1: normalize the SEVEN nonuniform source NPC pose rows after legacy exports.
# This step prevents clipped faces/feet caused by dividing the source into 8 equal strips.
import subprocess,sys
subprocess.run([sys.executable,str(ROOT/"tools/fix_v0241_npc.py")],check=True)
files=sorted(OUT.glob("*.png"))
manifest["files"]={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
manifest["npc_master_pose_rows"]=7
manifest["npc_missing_direction"]="NE — reuses E pose temporarily; genuinely distinct NE art not yet authored"
(ROOT/"docs/SPRITE_MANIFEST_V024.json").write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding="utf8")
