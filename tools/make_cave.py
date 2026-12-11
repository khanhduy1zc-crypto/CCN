"""Original procedural pixel-art placeholder for deep cave entrance."""
from PIL import Image,ImageDraw
from pathlib import Path
import random
random.seed(204)
S=2
im=Image.new('RGBA',(144,110),(0,0,0,0))
d=ImageDraw.Draw(im)
# hanging mountainside rocks, silhouette, stone steps, moss
shadow=(10,18,20,220)
d.ellipse((10,77,132,107), fill=(3,18,19,90))
d.polygon([(9,91),(6,52),(31,30),(42,20),(72,7),(90,24),(117,33),(132,59),(137,88),(109,102),(28,100)],fill='#324043',outline='#131f23',width=3)
d.polygon([(19,81),(19,53),(46,27),(71,16),(83,26),(112,46),(120,81),(109,96),(36,93)],fill='#52605c',outline='#243433',width=2)
d.polygon([(27,92),(34,55),(55,40),(69,29),(84,38),(107,60),(111,92)],fill='#152526',outline='#10191d')
d.polygon([(42,86),(47,59),(59,43),(71,39),(84,47),(95,62),(102,92)],fill='#071419')
d.polygon([(53,92),(60,66),(72,61),(88,73),(94,92)],fill='#070d13')
for i in range(18):
 x=random.randint(13,123);y=random.randint(28,90)
 if 44<x<99 and 53<y<90:continue
 drw=random.choice(['#768077','#7f8778','#536962','#66786e'])
 d.polygon([(x,y),(x+random.randint(4,11),y-2),(x+random.randint(3,10),y+random.randint(4,8))],fill=drw)
for i in range(16):
 x=random.randint(10,126);y=random.randint(74,99)
 d.ellipse((x,y,x+random.randint(3,8),y+3),fill=random.choice(['#4d7260','#5b816a','#91a780']))
# stairs emerging from cave
for i in range(4):
 y=94+i*3
 d.polygon([(40-i*5,y),(104+i*4,y),(114+i*5,y+5),(33-i*5,y+5)],fill=['#414c4b','#56615b','#636a60','#7c7f6d'][i],outline='#1b2829')
# soft inset luminous fungi (pixels)
for (x,y) in [(39,65),(104,74),(21,73)]:
 d.ellipse((x,y,x+3,y+3),fill='#8ecbbb')
 d.point((x-2,y+3),fill='#c5e7c6')
im=im.resize((288,220),Image.Resampling.NEAREST)
im.save(Path(__file__).resolve().parents[1]/'assets/cave.png')
