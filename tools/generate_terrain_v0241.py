"""Native-resolution cohesive isometric terrain tiles replacing outlined checkerboard.
No outlines at tile boundaries: art uses shared palette + deterministic per-cell variants.
Coordinates and collision are left to the map JSON / AreaView021.
"""
from pathlib import Path
from PIL import Image, ImageDraw
import random, math
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/terrain_v0241';OUT.mkdir(exist_ok=True)
BASE={
 'grass':(63,91,59), 'forest':(48,77,53),
 'dirt':(109,90,68), 'road':(104,105,93),
 'mountain':(101,103,104),'water':(46,98,119)
}
W,H=84,48

def diamond_inside(x,y):
 return abs(x-41.5)/42.2+abs(y-23.5)/24.2<=1.0

def make(kind,variant):
 rng=random.Random(0xCAFE2024 + variant*149 + sum(map(ord,kind))*23)
 base=BASE[kind]
 im=Image.new('RGBA',(W,H),(0,0,0,0));p=im.load()
 for y in range(H):
  for x in range(W):
   if not diamond_inside(x,y):continue
   # Local mottling remains subtle so repeated cells read as continuous terrain.
   noise=rng.randrange(-8,9)
   ripple = int(2*math.sin(x*.34+y*.16+variant))
   light=(y-24)//9
   if kind=='water':
    noise=rng.randrange(-4,5);ripple=int(7*math.sin(x*.18+y*.34+variant*.8))
   if kind=='road':noise=rng.randrange(-6,7)
   if kind=='mountain': noise=rng.randrange(-11,11)
   if kind=='forest':noise=rng.randrange(-9,9)
   p[x,y]=tuple(max(0,min(255,c+noise+ripple+light)) for c in base)+(255,)
 d=ImageDraw.Draw(im)
 def pxline(points,color,width=1):
  # Render only on diamond with image mask after details.
  d.line(points,fill=color,width=width)
 if kind in ('grass','forest'):
  for _ in range(28 if kind=='forest' else 18):
   x=rng.randrange(6,W-7);y=rng.randrange(7,H-6)
   c=(max(0,base[0]-rng.randrange(1,18)),base[1]+rng.randrange(2,19),max(0,base[2]-rng.randrange(0,9)),255)
   pxline([(x,y),(x+(-1 if rng.randrange(2) else 1),y-rng.randrange(1,4))],c)
  for _ in range(5 if kind=='grass' else 9):
   x=rng.randrange(8,W-8);y=rng.randrange(8,H-8)
   d.point((x,y),fill=(135,123,87,255))
 elif kind=='dirt':
  for _ in range(24):
   x=rng.randrange(4,W-5);y=rng.randrange(5,H-5)
   tone=rng.choice([(-15,-12,-10),(12,9,4),(7,5,3)])
   c=tuple(max(0,min(255,base[i]+tone[i])) for i in range(3))+(255,)
   pxline([(x,y),(x+rng.choice([1,2,3]),y)],c)
 elif kind=='road':
  # Small cobble cracks with occasional moss, no tile-sized diamond border.
  for i in range(14):
   x=rng.randrange(6,W-8);y=rng.randrange(5,H-5)
   if rng.random()<.22:
    d.line((x,y,x+2,y-1,x+4,y-1),fill=(64,70,61,255))
   else:
    d.line((x,y,x+rng.randrange(2,6),y+rng.randrange(-2,2)),fill=(83,88,78,255))
  for i in range(3):
   x=rng.randrange(7,W-8);y=rng.randrange(8,H-8)
   d.point((x,y),fill=(65,105,72,255))
 elif kind=='mountain':
  for _ in range(26):
   x=rng.randrange(6,W-6);y=rng.randrange(6,H-6)
   d.line((x,y,x+rng.randrange(-4,5),y+rng.randrange(-1,2)),fill=(71+rng.randrange(35),72+rng.randrange(28),73+rng.randrange(20),255))
 elif kind=='water':
  for _ in range(10):
   x=rng.randrange(8,W-13);y=rng.randrange(7,H-6)
   d.line((x,y,x+rng.randrange(4,10),y),fill=(86,147,154,rng.randrange(90,140)),width=1)
 # Keep the tile mask with no dark or bright outline: avoids an obvious grid.
 pix=im.load()
 for y in range(H):
  for x in range(W):
   if not diamond_inside(x,y):pix[x,y]=(0,0,0,0)
 return im

for kind in BASE:
 for variant in range(12):
  make(kind,variant).save(OUT/f'{kind}_{variant:02d}.png',compress_level=7)
print('Generated',len(BASE)*12,'seamless isometric 84x48 RGBA terrain tiles')
