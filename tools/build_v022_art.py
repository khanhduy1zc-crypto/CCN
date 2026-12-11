"""Deterministic hand-tuned pixel tiles/actors for v0.22.
Each cell is drawn at 32x48 and enlarged nearest-neighbor to a 64x96 pixel sprite.
Art remains an iterative project asset, not the final hand-authored animation pass.
"""
from PIL import Image, ImageDraw
from pathlib import Path
import math
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets'
OUT.mkdir(exist_ok=True)
DIRECTIONS=['S','SE','E','NE','N','NW','W','SW']
SKINS={
 'hero':('#1d333b','#28525a','#b7a077','#141f2b','#ebc9a2','#d4e4c8'),
 'elder':('#45505a','#6d7d83','#d7c3a2','#adb2af','#dec5a6','#c9d3d6'),
 'guard':('#2c4140','#4e6261','#c9ad71','#2a2422','#e1bb96','#c8a985'),
 'merchant':('#66513c','#9e714a','#d8bb87','#29221c','#e3b991','#cfaa6e'),
 'waiter':('#364d55','#588087','#d8d2ad','#3a3027','#f0c49c','#dbdfc7'),
 'cultivator':('#3d354a','#6b6074','#bbb0aa','#161d2c','#e6c7ac','#b4c6d3'),
 'smith':('#514139','#7f5745','#b9ae82','#292523','#dbb08c','#c5a28a'),
}


def draw_actor(skin, face, action, frame):
    coat,robe,trim,hair,skincolor,shine=SKINS[skin]
    im=Image.new('RGBA',(32,48)); d=ImageDraw.Draw(im)
    idx=DIRECTIONS.index(face)
    side=0 if face in ['S','N'] else (1 if face in ['SE','E','NE'] else -1)
    back=face in ['N','NW','NE']
    near=face in ['S','SE','SW']
    t=(frame%6)/6
    stride=round(math.sin(t*math.tau)*2) if action in ['walk','run'] else 0
    run=2 if action=='run' else 1
    bob=(-1 if frame in [1,4] else 0) if action in ['walk','run','idle'] else 0
    kick=action=='kick' and frame in [2,3]
    punch=action=='punch' and frame in [2,3]
    cast=action=='cast' and frame in [2,3,4]
    hit=action=='hit' and frame in [1,2,3]
    death=action=='death' and frame>=3
    if death:
        d.ellipse((6,41,27,45),fill='#121a1b')
        d.polygon([(5,34),(13,29),(25,36),(29,42),(12,44)],fill=robe)
        d.ellipse((20,30,27,37),fill=skincolor)
        return im.resize((64,96),Image.Resampling.NEAREST)
    yo=bob+(1 if hit else 0)
    x=16+(-1 if hit else 0)
    d.ellipse((8,43,25,47),fill=(0,0,0,65))
    # long flowing tied hair silhouette behind layered robe
    d.polygon([(x-6,12+yo),(x+6,12+yo),(x+8,29+yo),(x+5,34+yo),(x-7,31+yo)],fill=hair)
    # boots and moving legs
    leg_l=stride*run;leg_r=-stride*run
    if kick: leg_r=8;leg_l=-1
    d.polygon([(x-7,33+yo),(x-2,33+yo),(x-3+leg_l,43+yo),(x-8+leg_l,44+yo)],fill='#151c20')
    d.polygon([(x+2,33+yo),(x+7,33+yo),(x+7+leg_r,43+yo),(x+2+leg_r,44+yo)],fill='#1b2428')
    # voluminous cross-over robe with hems and highlights
    d.polygon([(x-5,21+yo),(x+6,21+yo),(x+10,39+yo),(x+1,42+yo),(x-10,39+yo)],fill=coat)
    d.polygon([(x+1,24+yo),(x+6,21+yo),(x+10,39+yo),(x+3,42+yo)],fill=robe)
    d.line([(x-3,22+yo),(x+3,31+yo),(x,41+yo)],fill=trim,width=1)
    d.line([(x+3,24+yo),(x-1,33+yo)],fill=shine,width=1)
    d.rectangle((x-6,30+yo,x+7,32+yo),fill='#141c1e')
    d.rectangle((x-1,30+yo,x+2,32+yo),fill=trim)
    # sleeve/arms are anchored differently for near/far and strike poses
    left_hand=(x-10,30+yo);right_hand=(x+11,30+yo)
    if punch:right_hand=(x+13+side*3,21+yo)
    if cast:right_hand=(x+10+side*3,17+yo)
    if action=='punch' and frame==4:left_hand=(x-14,22+yo)
    d.line([(x-5,24+yo),left_hand], fill=robe,width=5)
    d.line([(x+5,24+yo),right_hand], fill=robe,width=5)
    d.ellipse((left_hand[0]-2,left_hand[1]-2,left_hand[0]+1,left_hand[1]+1),fill=skincolor)
    d.ellipse((right_hand[0]-2,right_hand[1]-2,right_hand[0]+1,right_hand[1]+1),fill=skincolor)
    # neck and face orientation, including side-profile silhouette
    fx=x+(side*2)
    d.rectangle((fx-2,17+yo,fx+1,22+yo),fill=skincolor)
    if back:
        d.ellipse((fx-6,6+yo,fx+6,19+yo),fill=hair)
        d.rectangle((fx-3,15+yo,fx+3,22+yo),fill=hair)
    elif face in ['E','W']:
        d.ellipse((fx-5,7+yo,fx+5,19+yo),fill=skincolor)
        d.polygon([(fx-6,13+yo),(fx-6,6+yo),(fx+4,5+yo),(fx+5,10+yo)],fill=hair)
        d.point((fx+3*side,14+yo),fill='#302526')
        d.line([(fx-4,18+yo),(fx+3,19+yo)], fill=hair)
    else:
        d.ellipse((fx-6,7+yo,fx+6,20+yo),fill=skincolor)
        d.polygon([(fx-7,13+yo),(fx-7,7+yo),(fx+3,4+yo),(fx+7,10+yo),(fx+5,12+yo)],fill=hair)
        d.rectangle((fx-3,15+yo,fx-2,16+yo),fill='#382d2d')
        d.rectangle((fx+2,15+yo,fx+3,16+yo),fill='#382d2d')
    d.rectangle((x-1,5+yo,x+1,7+yo),fill=trim)
    # hem embroidery: pairs of intentional pixel motifs
    for q in (0,1,2):
        d.point((x-7+q*3,35+yo+q%2),fill=trim)
    if skin=='guard':
        d.line([(x-4,21+yo),(x+4,22+yo)],fill=trim,width=2)
    if skin=='elder':
        d.line([(fx-2,18+yo),(fx+2,18+yo)],fill='#d9d9d6')
    return im.resize((64,96),Image.Resampling.NEAREST)

def make_sheet(skin,action):
    sheet=Image.new('RGBA',(384,768))
    for y,face in enumerate(DIRECTIONS):
        for f in range(6):
            frame=draw_actor(skin,face,action,f)
            sheet.alpha_composite(frame,(f*64,y*96))
    sheet.save(OUT/f'v022_{skin}_{action}_8dir.png')

for skin in SKINS:
    for action in (['idle','walk','run','punch','kick','cast','hit','death'] if skin=='hero' else ['idle','walk','run','hit','death']):
        make_sheet(skin,action)

# World sprites are rendered at native pixel scale (not UI cards); each has ground shadow and environmental details.
WORLD=OUT/'world_pickups'; WORLD.mkdir(exist_ok=True)
def pickup(name,draw):
    im=Image.new('RGBA',(48,48));d=ImageDraw.Draw(im)
    d.ellipse((10,36,39,44),fill=(0,0,0,48))
    draw(d)
    im.save(WORLD/(name+'.png'))

def herb(d):
    for x in (17,24,31):
        d.line((24,38,x,16+(x%4)), fill='#416e46',width=2)
        d.polygon([(x,24),(x-7,20),(x-6,15),(x,18),(x+2,22)],fill='#599a57')
        d.polygon([(x,25),(x+7,18),(x+7,13),(x+2,17)],fill='#88b96b')
    d.rectangle((21,35,27,39),fill='#77543c')
    d.point((24,15),fill='#eedda5')
def hide(d):
    d.polygon([(10,28),(11,19),(18,17),(20,22),(28,21),(31,14),(38,19),(36,31),(38,35),(28,38),(20,36),(13,39)],fill='#a57b53')
    d.line([(11,28),(11,19),(18,17),(20,22),(28,21),(31,14),(38,19),(36,31),(38,35)],fill='#d0a377',width=2)
    d.arc((17,24,30,34),0,185,fill='#785437',width=1)
def meat(d):
    d.polygon([(11,31),(16,20),(28,18),(35,23),(33,34),(21,38),(12,34)],fill='#a24e48')
    d.polygon([(15,27),(20,22),(28,23),(31,27),(27,33),(19,34)],fill='#e9b8a5')
    d.line([(12,33),(19,38),(29,35)],fill='#753738',width=2)
def ore(d):
    d.polygon([(13,36),(18,22),(25,11),(31,26),(38,32),(30,39)],fill='#609eae')
    d.polygon([(25,11),(25,32),(31,26)],fill='#ade5db')
    d.line((18,22,25,11),fill='#dbf1d8',width=2)
def material(d):
    d.ellipse((13,31,36,38),fill='#684b33')
    d.polygon([(14,28),(19,21),(34,21),(38,30),(31,37),(17,36)],fill='#8f7655')
    d.line((21,22,20,35),fill='#d5b18c',width=2)
    d.rectangle((24,25,30,30),fill='#77b4a7')
def fang(d):
    for x in [19,30]:
        d.polygon([(x-5,23),(x+4,23),(x+2,31),(x-3,39)],fill='#eadabb')
        d.line((x-4,23,x+1,22),fill='#fbf2d7',width=2)
def wood(d):
    d.polygon([(10,31),(27,23),(38,29),(21,38)],fill='#8a5c40')
    d.line((15,32,29,25),fill='#d2a174',width=3)
    d.ellipse((21,31,27,37),outline='#d9b58a')
for k,v in [('herb',herb),('hide',hide),('meat',meat),('ore',ore),('material',material),('fang',fang),('wood',wood)]:pickup(k,v)
print('v022 pixel assets created',len(list(OUT.glob('v022_*.png'))),'sheets and',len(list(WORLD.glob('*.png'))),'world pickups')

# Repair wolf orientation atlas explicitly: originals had multiple RIGHT profiles under WEST rows.
original=Image.open(OUT/'wolf_8dir.png').convert('RGBA')
for action in ['idle','walk','run','attack','hit','death']:
    sheet=Image.new('RGBA',(384,768))
    source_row={'S':0,'SE':1,'E':2,'NE':3,'N':4,'NW':3,'W':2,'SW':1}
    for row,face in enumerate(DIRECTIONS):
        for frame in range(6):
            ix=(frame if action in ('walk','run') else 0)
            src=original.crop((ix*64,source_row[face]*96,(ix+1)*64,(source_row[face]+1)*96))
            if face in ['W','SW','NW']:
                src=src.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            if action=='attack' and frame in (2,3):
                shifted=Image.new('RGBA',(64,96)); shifted.alpha_composite(src,(0,-3));src=shifted
                d=ImageDraw.Draw(src);d.line([(37 if face in ['E','SE','NE'] else 20),53,(40 if face in ['E','SE','NE'] else 18),55],fill='#dfb4a3',width=2)
            if action=='hit' and frame in (1,2):
                pix=src.load()
                for yy in range(src.height):
                    for xx in range(src.width):
                        r,g,b,a=pix[xx,yy]
                        if a>35:pix[xx,yy]=(min(255,r+70),int(g*.72),int(b*.72),a)
            if action=='death':
                if frame>0:
                    tmp=Image.new('RGBA',(64,96));tmp.alpha_composite(src,(0,min(frame*2,9)))
                    src=tmp
                    if frame>=4:src.putalpha(src.getchannel('A').point(lambda a:int(a*.45)))
            sheet.alpha_composite(src,(frame*64,row*96))
    sheet.save(OUT/f'v022_wolf_{action}_8dir.png')
print('wolf eight-direction atlases: 6 states')
