"""Static art comparison from actual tile PNGs; NOT a Godot gameplay screenshot."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import json
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'docs';OUT.mkdir(exist_ok=True)
mapd=json.loads((ROOT/'data/maps/co_nguyet_trai.json').read_text())
rows=mapd['tiles']['rows']; legend=mapd['tiles']['legend']

def terrain(startx,starty,modern=True):
 w,h=900,530
 back=Image.new('RGBA',(w,h),(29,43,34,255))
 cache={}
 for y in range(starty,starty+24):
  for x in range(startx,startx+24):
   if x>=len(rows[y]) or x<0:continue
   char=rows[y][x]
   old=legend.get(char,'grass_0')
   kind=old.split('_')[0]
   seed=abs(x*73856093 ^ y*19349663 ^ sum(ord(c) for c in 'co_nguyet_trai'))
   # Hashes differ from Godot's map_id.hash(), visual pattern only.
   name=f'{kind}_{seed%12:02d}' if modern else old
   path=(ROOT/'assets/terrain_v0241'/f'{name}.png') if modern else (ROOT/'assets'/f'{name}.png')
   if name not in cache:
    cache[name]=Image.open(path).convert('RGBA')
   c=cache[name]
   wx=(x-y)*42+450
   wy=(x+y)*24-860
   back.alpha_composite(c,(wx-42,wy-24))
 return back.convert('RGB')

old=terrain(20,25,False)
new=terrain(20,25,True)
comparison=Image.new('RGB',(1836,620),(16,28,31))
comparison.paste(old,(12,66));comparison.paste(new,(924,66))
d=ImageDraw.Draw(comparison)
try:font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
except:font=ImageFont.load_default()
d.text((18,20),'v0.24 RC1 - vien o / nen lap lai',font=font,fill=(221,202,150))
d.text((930,20),'v0.24.1 - co, dat, duong lien mach',font=font,fill=(221,202,150))
comparison.save(OUT/'Terrain_Before_After_v0241.png')

roles=['elder','villager','female','smith','waiter','guard','merchant','cultivator']
# Preview one sprite/frame per direction. Source Atlas is already nearest-native pixel art.
board=Image.new('RGBA',(1400,780),(20,30,32,255));d=ImageDraw.Draw(board)
d.text((20,12),'CỔ TRÙNG 0.24.1 - NPC sprite repair (native atlas)',font=font,fill=(221,202,150))
for i,role in enumerate(roles):
    im=Image.open(ROOT/'assets/v024'/f'npc_{role}_walk_8dir.png').convert('RGBA')
    x0=(i%4)*346+22;y0=(i//4)*340+55
    d.text((x0,y0-4),role,font=font,fill=(220,219,189))
    for direction in range(8):
       fr=im.crop((2*64,direction*96,3*64,(direction+1)*96))
       fr=fr.resize((64,96),Image.Resampling.NEAREST)
       xx=x0+(direction%4)*80
       yy=y0+26+(direction//4)*120
       board.alpha_composite(fr,(xx,yy))
    if role=='elder':d.text((x0,y0+265),'NE: draft angle (missing source pose)',font=font,fill=(235,173,126))
board.convert('RGB').save(OUT/'NPC_Repair_v0241.png')
print('previews ready')
