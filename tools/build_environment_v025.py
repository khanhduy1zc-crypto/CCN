"""Cổ Trùng v0.25 RC1 terrain + prop conversion from player supplied PNG references.
All player-uploaded source pixels remain isolated to environment, not character sprites.
This script preserves JSON map semantics and generates purely visual baked chunks.
"""
from pathlib import Path
import shutil,json,math,hashlib
import numpy as np
from PIL import Image,ImageEnhance,ImageDraw

BASE=Path(__file__).resolve().parents[1]
ASSETS=BASE/'assets'
OUT=ASSETS/'environment_v025'
OUT.mkdir(exist_ok=True)
(OUT/'chunks').mkdir(exist_ok=True)
source_props=Image.open(BASE/'assets/environment_v025/references/environment_props_user_reference.png').convert('RGBA')
source_grd=Image.open(BASE/'assets/environment_v025/references/terrain_swatch_user_reference.png').convert('RGBA')
# Retain original reference images in a separate directory as provenance / rework source.
(OUT/'references').mkdir(exist_ok=True)
source_props.save(OUT/'references'/'environment_props_user_reference.png',optimize=True)
source_grd.save(OUT/'references'/'terrain_swatch_user_reference.png',optimize=True)

# Nine/eleven world prop visual kinds; original concept is high resolution, we produce game-sized RGBA cut-outs.
# Decorative assets are not sold as pixel-painted-from-scratch: they are downsampled environmental references.
cols=[0,360,727,1088,1448]
rows=[0,419,701,1086]
labels=[['old_tree','pine_tree','bamboo_grove','small_tree'],['moss_boulder','fallen_log','forest_bush','cliff_wall'],['farmhouse','ancestral_hall','two_story_inn','herbal_shop']]
target_heights=[[191,195,184,150],[104,95,102,168],[212,231,252,198]]
created={}
for r in range(3):
 for c in range(4):
  im=source_props.crop((cols[c],rows[r],cols[c+1],rows[r+1]))
  alpha=im.getchannel('A'); bbox=alpha.getbbox()
  if not bbox: continue
  im=im.crop((max(0,bbox[0]-1),max(0,bbox[1]-1),min(im.width,bbox[2]+1),min(im.height,bbox[3]+1)))
  h=target_heights[r][c]; w=max(1,round(im.width*h/im.height))
  # Input already has pixel-textured stippling; box downsizing to native screen resolution is intentional.
  im=im.resize((w,h),Image.Resampling.BOX)
  name=labels[r][c]
  im.save(OUT/(name+'.png'),optimize=True)
  created[name]={'size':[w,h],'source_grid':[r,c],'pixel_created':'reference_conversion'}

# Variants add genuine environment differentiation (color/brightness), do not pretend they are distinct handdrawn sprite concepts.
def variant(source,name,saturation=1.0,brightness=1.0):
 im=Image.open(OUT/(source+'.png')).convert('RGBA');a=im.getchannel('A');rgb=im.convert('RGB')
 if saturation!=1:rgb=ImageEnhance.Color(rgb).enhance(saturation)
 if brightness!=1:rgb=ImageEnhance.Brightness(rgb).enhance(brightness)
 rgb.putalpha(a);rgb.save(OUT/(name+'.png'),optimize=True)
 created[name]={'size':list(rgb.size),'source_variant_of':source}
variant('farmhouse','farmhouse_shaded',.85,.82)
variant('farmhouse','farmhouse_sunlit',1.0,1.08)
variant('ancestral_hall','ancestral_hall_dark',.86,.87)
variant('two_story_inn','two_story_teahouse',.92,1.1)
variant('herbal_shop','herbal_shop_smith',.74,.91)
variant('small_tree','small_tree_shadow',.94,.83)
variant('pine_tree','pine_tree_moss',.85,.91)

# Material palette from supplied natural terrain sheet.
base_swatches={
 'grass':(0,0,768,512),'dirt':(768,0,1536,512),
 'road':(0,512,768,1024),'water':(768,512,1536,1024),
}
textures={}
for kind,b in base_swatches.items():
 sw=source_grd.crop(b).convert('RGB').resize((256,192),Image.Resampling.BOX)
 # Quantize texture to limited game palette to keep crisp rendered surfaces.
 sw=sw.quantize(colors=116,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE).convert('RGB')
 sw.save(OUT/f'terrain_swatch_{kind}.png',optimize=True)
 textures[kind]=np.asarray(sw,dtype=np.float32)
forest=np.clip(textures['grass']*np.array([.74,.84,.76],dtype=np.float32)+np.array([0,2,0],dtype=np.float32),0,255)
mountain=np.clip(textures['road']*np.array([.81,.82,.86],dtype=np.float32),0,255)
textures['forest']=forest
textures['mountain']=mountain

# Local isometric diamond pixel grid at HALF the engine's native display resolution.
PW,PH=42,24
ly,lx=np.mgrid[0:PH,0:PW].astype(np.float32)
dx=lx+0.5-21.0;dy=ly+0.5-12.0
u=(dx/21.0+dy/12.0)*.5
v=(-dx/21.0+dy/12.0)*.5
mask=(np.abs(dx)/21.0+np.abs(dy)/12.0 <=1.025)
# neighboring world tile has matching u,v boundary. Noise shifts transition edge organically.
noise=(np.sin(lx*3.13+ly*1.31)+np.sin(ly*4.23-lx*1.73))*0.018

def kind_of(ch):
 if ch in 'Gg':return 'grass'
 if ch in 'Ff':return 'forest'
 if ch in 'Dd':return 'dirt'
 if ch in 'Rr':return 'road'
 if ch in 'MmX':return 'mountain'
 if ch in 'Ww':return 'water'
 return 'grass'

def readable_kind(chmap,x,y):
 raw=kind_of(chmap[y][x]);h=len(chmap);w=len(chmap[0])
 if raw in ('dirt','forest'):
  adj=[]
  for ox,oy in [(-1,0),(1,0),(0,-1),(0,1),(-1,-1),(1,1),(1,-1),(-1,1)]:
   nx,ny=x+ox,y+oy
   if 0<=ny<h and 0<=nx<w:adj.append(kind_of(chmap[ny][nx]))
  same=sum(k in ([raw,'road'] if raw=='dirt' else ['forest']) for k in adj)
  if same<2: return 'grass'
 return raw

def sample(k,xx,yy):return textures[k][yy%192,xx%256]

def bake_tile(kinds,x,y,mapseed,world_base_x,world_base_y):
 # global sample ensures the same texture continues across adjoining diamonds.
 cx=(x-y)*21;cy=(x+y)*12
 gx=(cx+dx).astype(np.int32)+mapseed*13
 gy=(cy+dy).astype(np.int32)+mapseed*29
 base=sample(kinds[y][x],gx,gy).copy()
 current=kinds[y][x]
 for ox,oy,dist in [(1,0,.5-u),(-1,0,.5+u),(0,1,.5-v),(0,-1,.5+v)]:
  nx,ny=x+ox,y+oy
  if not(0<=ny<len(kinds) and 0<=nx<len(kinds[0])):continue
  other=kinds[ny][nx]
  if other==current:continue
  edge=np.clip((.23-dist+noise)/.46,0,.50).astype(np.float32)
  if other=='water' and current!='water':
   # Damp shore tint where grass/soil meets stream; purely visual.
   base=base*(1-edge[...,None])+np.array([83,101,89])*edge[...,None]
  o=sample(other,gx,gy)
  base=base*(1-edge[...,None])+o*edge[...,None]
 # Slightly vary field brightness at a macro scale, never random-checker each cell.
 shade=1.0+0.035*math.sin(x*.16+mapseed)+0.028*math.cos(y*.14+mapseed*.3)
 base=np.clip(base*shade,0,255).astype(np.uint8)
 rgba=np.zeros((PH,PW,4),dtype=np.uint8)
 rgba[:,:,:3]=base;rgba[:,:,3]=mask.astype(np.uint8)*255
 return Image.fromarray(rgba,'RGBA')

map_summary={}
for mapfile in sorted((BASE/'data/maps').glob('*.json')):
 d=json.loads(mapfile.read_text(encoding='utf8'))
 rows0=d['tiles']['rows'];w=int(d['width']);h=int(d['height']);mapid=mapfile.stem
 kindmap=[[readable_kind(rows0,x,y) for x in range(w)] for y in range(h)]
 dest=OUT/'chunks'/mapid;dest.mkdir(parents=True,exist_ok=True)
 mapseed=sum(ord(ch) for ch in mapid)%71
 count=0
 for y0 in range(0,h,12):
  for x0 in range(0,w,12):
   sx=min(12,w-x0);sy=min(12,h-y0)
   minx=(x0-(y0+sy-1))*21-21
   miny=(x0+y0)*12-12
   ww=(sx+sy)*21;hh=(sx+sy)*12
   canvas=Image.new('RGBA',(ww,hh),(0,0,0,0))
   for ry in range(y0,y0+sy):
    for rx in range(x0,x0+sx):
     px=(rx-ry)*21-21-minx
     py=(rx+ry)*12-12-miny
     tile=bake_tile(kindmap,rx,ry,mapseed,minx,miny)
     canvas.paste(tile,(px,py),tile)
   canvas.save(dest/f'{x0}_{y0}.png',optimize=True,compress_level=6)
   count+=1
 map_summary[mapid]={'size':[w,h],'chunks':count,'counts':{kind:int(sum(k==kind for row in kindmap for k in row)) for kind in textures}}
 print(f'Built {mapid}: {count} chunks ({w}x{h})',flush=True)

manifest={'release':'v0.25 RC1','art_status':'environment-reference conversion, not approved final pixel art','source_images':['image(4).png','image(5).png'],'object_variants':created,'maps':map_summary,'chunk_resolution':'half engine pixels, nearest-neighbor x2','tile_dimension_engine':[84,48],'tile_dimension_baked':[42,24],'no_gameplay_map_json_modified':True}
(OUT/'MANIFEST.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf8')
print('Environment done:',len(created),'objects',sum(v['chunks'] for v in map_summary.values()),'chunks')
