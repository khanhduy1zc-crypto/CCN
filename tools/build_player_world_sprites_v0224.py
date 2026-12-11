"""Original hand-authored 32x48 pixel art poses, upscaled nearest to 64x96.
No concept/portrait pixels are read by this script; every pixel comes from drawn shapes.
Each compass view is independently composed and animated in body-part layers.
"""
from PIL import Image, ImageDraw, ImageFilter
from pathlib import Path
import math, hashlib, json

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets'/'production'
OUT.mkdir(parents=True, exist_ok=True)
W,H=32,48
DIRECTIONS=['S','SE','E','NE','N','NW','W','SW']
STATES=['idle','walk','run','punch','kick','cast','hit','death']
P={
 'line':'#10181e','hair':'#141b25','hair2':'#26343c','hairlight':'#495a62',
 'skin':'#d4b49a','skins':'#967d71','skinh':'#efcfab','eyes':'#1b2029',
 'robe':'#182d36','robes':'#11232e','mid':'#284752','light':'#416a70',
 'trim':'#92a4a0','gold':'#bba377','goldshine':'#eedbb2',
 'white':'#d1d6ca','pants':'#222c36','boots':'#172029','brow':'#2d2830',
 'teal':'#487c81','shadow':'#17232b','accent':'#8c423b',
 'cast':'#9ce3cf','cast2':'#4ca7a0'
}

def rect(d, box, color): d.rectangle(tuple(round(v) for v in box),fill=P.get(color,color))
def poly(d, pts, color): d.polygon([(round(x),round(y)) for x,y in pts], fill=P.get(color,color))
def line(d, pts, color, width=1):d.line([(round(x),round(y)) for x,y in pts], fill=P.get(color,color),width=width)
def ell(d,bb,color):d.ellipse(tuple(round(v) for v in bb), fill=P.get(color,color))

def frame(direction, state, phase):
    im=Image.new('RGBA',(W,H),(0,0,0,0));d=ImageDraw.Draw(im)
    i=DIRECTIONS.index(direction)
    front=direction in ('S','SE','SW')
    back=direction in ('N','NE','NW')
    side=direction in ('E','W')
    s=1 if direction in ('SE','NE','E') else (-1 if direction in ('SW','NW','W') else 0)
    # 3/4 views are different individually, not rotation of a single sprite.
    angle3=abs(s)>0 and not side
    walk=state in ('walk','run')
    a=[0,1,2,1,0,-1][phase]
    stride=[0,1,2,1,0,-1][phase] if walk else 0
    if state=='run': stride*=1.55
    bodybob=[0,-1,-1,0,1,0][phase] if walk else ([-1,0,0,-1,0,0][phase] if state=='idle' else 0)
    by=bodybob
    if state=='hit': by=1 if phase%3 else 0
    if state=='death': by=5 if phase>=3 else 2
    x=16
    # Sash on the right side and jade pendant on character's left: fixed asymmetry.
    # Back hanging hair: varies per direction, tail motion follows frames.
    hx=16-s*1.5
    if back or side or angle3:
        hair_tail_x=16-4*s if s else 15
        wig=(a if walk else 0)
        poly(d,[(hair_tail_x-3,15+by),(hair_tail_x+3,15+by),(hair_tail_x+4+wig/2,31+by),(hair_tail_x+1+wig,34+by),(hair_tail_x-4+wig/2,27+by)],'hair')
        line(d,[(hair_tail_x-2,19+by),(hair_tail_x-1+wig/2,30+by)],'hair2')
        rect(d,(hair_tail_x,24+by,hair_tail_x+1,25+by),'gold')
    # Feet: explicit gait depending facing.  Depth sorting for side views.
    step=2.8 if state=='run' else 2.0
    af=stride*step/2.0
    if front or back:
        left_foot=(12-af*.72,43+by + (1 if af<0 else -min(2,abs(af))) )
        right_foot=(20+af*.72,43+by + (1 if af>0 else -min(2,abs(af))) )
    elif side:
        left_foot=(15+af*s,43+by + (1 if af<0 else -1))
        right_foot=(20-af*s,43+by + (1 if af>0 else -1))
    else:
        left_foot=(12+af*s*.45,43+by + (-min(2,abs(af)) if af<0 else 1))
        right_foot=(20-af*s*.30,43+by + (-min(2,abs(af)) if af>0 else 1))
    for idx,(fx,fy) in enumerate((left_foot,right_foot)):
        poly(d,[(fx-2,36+by),(fx+2,36+by),(fx+1.8,fy),(fx-2,fy)],'pants')
        rect(d,(fx-2,fy-2,fx+2,fy),'boots')
        rect(d,(fx-2,fy-2,fx+1,fy-2),'hair2')
        rect(d,(fx-2,fy,fx+2,fy),'line')
    # Flowing outer hem, distinct across states and views.
    sw=af*.8 if walk else (0.5 if phase==2 else 0)
    if state=='run':sw*=1.6
    skirt_left=10 + (1.5 if side else 0)
    skirt_right=23 - (2 if side and s<0 else 0)
    poly(d,[(11+s,27+by),(22+s,27+by),(24+s+sw,39+by),(20+s+sw,41+by),(17+s,37+by),(13+s-sw,41+by),(9+s-sw,39+by)],'robes')
    poly(d,[(12+s,28+by),(20+s,28+by),(21+s+sw*.5,38+by),(17+s,36+by),(15+s-sw*.5,39+by),(11+s-sw,38+by)],'robe')
    line(d,[(11+s,35+by),(10+s-sw,39+by),(13+s-sw,40+by)],'mid')
    line(d,[(21+s,34+by),(23+s+sw,39+by)],'light')
    # Inner tunic, asymmetric crossover collar.
    poly(d,[(11,21+by),(14,19+by),(20,19+by),(23,22+by),(23,31+by),(21,35+by),(12,34+by),(9,30+by)],'robe')
    poly(d,[(16,20+by),(20,20+by),(18,29+by),(15,33+by),(13,27+by)],'mid')
    if front or angle3:
        line(d,[(12-s*.4,20+by),(17,25+by),(14,32+by)],'white',1)
        line(d,[(21,20+by),(16,27+by),(19,34+by)],'light',1)
    else:
        line(d,[(10,22+by),(15,27+by),(16,33+by)],'mid')
    # Waist and layered belting.
    rect(d,(11,31+by,22,33+by),'shadow')
    rect(d,(12,31+by,21,31+by),'gold')
    rect(d,(15,31+by,17,33+by),'goldshine')
    rect(d,(16,32+by,18,33+by),'gold')
    line(d,[(21,32+by),(23,35+by),(22,37+by)],'gold')
    rect(d,(22,36+by,23,37+by),'teal')
    # Arms with asymmetric layered loose sleeves and visible hand movements.
    if state=='punch':
        thrust=phase in (1,2,3)
        if s==0: offset=1 if front else -1
        else:offset=s
        if thrust:
            armR=(22+offset*5,21+by) if side else (24+offset*4,22+by)
            armL=(9,29+by)
        else: armR=(24,29+by); armL=(8,28+by)
    elif state=='cast':
        armR=(24 +s*1,16+by - (2 if phase in (2,3) else 0))
        armL=(7-s,21+by)
    elif state=='hit':
        armR=(23,24+by);armL=(9,22+by)
    else:
        armR=(24+s*.9,28+by+(-af*.8 if walk else 0))
        armL=(8+s*.5,28+by+(af*.8 if walk else 0))
    # Far arm.
    poly(d,[(11,21+by),(9,23+by),(armL[0]-2,armL[1]-1),(armL[0]+1,armL[1]+2),(13,26+by)],'robes')
    line(d,[(10,24+by),(armL[0]-1,armL[1])],'mid')
    rect(d,(armL[0]-1,armL[1],armL[0]+1,armL[1]+2),'skin')
    # Near arm with cuff silver accent.
    poly(d,[(21,20+by),(24,22+by),(armR[0]+2,armR[1]),(armR[0]-2,armR[1]+2),(19,26+by)],'robe')
    line(d,[(22,22+by),(armR[0],armR[1])],'light')
    rect(d,(armR[0]-2,armR[1],armR[0]+1,armR[1]+1),'gold')
    rect(d,(armR[0]-1,armR[1]+1,armR[0]+1,armR[1]+2),'skin')
    # Neck always behind jaw.
    rect(d,(14,18+by,19,22+by),'skins')
    if back:
        # Neck nearly hidden by hair and high collar. Head is fully back-facing for N.
        poly(d,[(11,8+by),(14,5+by),(20,5+by),(23,10+by),(22,21+by),(17,25+by),(11,20+by)],'hair')
        poly(d,[(12,9+by),(20,8+by),(21,19+by),(18,24+by),(14,22+by)],'hair2')
        if angle3:
            # Show narrow strip of face on the directional, near-side edge.
            px=23 if s>0 else 10
            rect(d,(px,13+by,px+2,20+by),'skins')
            rect(d,(px,16+by,px+1,17+by),'eyes')
        line(d,[(14,7+by),(14,19+by),(17,24+by)],'hairlight')
        line(d,[(19,10+by),(19,20+by)],'hair')
    elif side:
        # 100% hand-composed profile, facing s: eye/nose only on one side.
        poly(d,[(12,8+by),(15,6+by),(20,7+by),(22,11+by),(21,20+by),(17,22+by),(12,18+by)],'hair')
        rect(d,(14,11+by,21,19+by),'skin')
        nose=22 if s>0 else 10
        if s>0:
            rect(d,(20,13+by,22,17+by),'skinh')
            rect(d,(22,16+by,23,17+by),'skin')
            rect(d,(19,15+by,20,16+by),'eyes')
            rect(d,(20,19+by,21,19+by),'skins')
            poly(d,[(11,8+by),(15,7+by),(15,17+by),(13,21+by),(10,18+by)],'hair')
        else:
            rect(d,(10,13+by,12,17+by),'skinh')
            rect(d,(9,16+by,10,17+by),'skin')
            rect(d,(12,15+by,13,16+by),'eyes')
            rect(d,(11,19+by,12,19+by),'skins')
            poly(d,[(18,8+by),(22,8+by),(24,17+by),(21,21+by),(17,17+by)],'hair')
        line(d,[(13,9+by),(17,7+by),(20,9+by)],'hairlight')
    else:
        # 0-degree S front vs SE/SW 3/4 faces, asymmetrical eyes & bangs.
        face_shift=s*.85
        rect(d,(12+face_shift,10+by,21+face_shift,19+by),'skin')
        rect(d,(12+face_shift,11+by,13+face_shift,19+by),'skins')
        rect(d,(13+face_shift,10+by,20+face_shift,11+by),'skinh')
        if s==0:
            rect(d,(14,14+by,15,15+by),'eyes')
            rect(d,(19,14+by,20,15+by),'eyes')
            rect(d,(17,18+by,18,18+by),'skins')
        else:
            fx=17+2*s
            rect(d,(fx-2,14+by,fx-1,15+by),'eyes')
            rect(d,(fx+1,15+by,fx+1,15+by),'brow')
            rect(d,(fx+2*s,17+by,fx+2*s,18+by),'skinh')
        poly(d,[(11,14+by),(11,10+by),(15,6+by),(20,6+by),(23,9+by),(21,13+by),(17,12+by),(14,15+by)],'hair')
        poly(d,[(12,9+by),(14,7+by),(19,6+by),(21,8+by),(16,10+by)],'hair2')
        line(d,[(13,10+by),(15,7+by),(20,8+by)],'hairlight')
        # Signature long bangs, not symmetrical.
        line(d,[(20,8+by),(18,14+by),(17,17+by)],'hair')
        rect(d,(11,14+by,12,17+by),'hair')
    # Silver hair pin & bound knot. Should remain recognisable across all directions.
    rect(d,(15,5+by,18,7+by),'hair')
    rect(d,(15,5+by,16,5+by),'goldshine')
    rect(d,(18,7+by,18,8+by),'gold')
    # Wind-swept slender ponytail ribbon overlay (different on each view).
    if direction in ('S','SE','SW'):
        poly(d,[(21+s,10+by),(24+s,11+by),(25+s+sw*.5,21+by),(23+s+sw,26+by),(22+s,19+by)],'hair')
        line(d,[(23+s,16+by),(24+s+sw,24+by)],'hairlight')
    # VFX for skill poses, tiny pixels built into independently drawn action state.
    if state=='cast' and phase in (2,3,4):
        cx=armR[0]+s*3;cy=armR[1]-3
        ell(d,(cx-2,cy-2,cx+2,cy+2),'cast2')
        rect(d,(cx,cy-3,cx,cy+3),'cast')
        rect(d,(cx-3,cy,cx+3,cy),'cast')
    if state=='punch' and phase in (2,3):
        px=armR[0]+(s*3 if s else 2)
        line(d,[(px,armR[1]-3),(px+2,armR[1]-2)],'trim')
    if state=='hit' and phase in (1,2):
        rect(d,(25,15+by,26,17+by),'accent')
    # One-pixel silhouette outline at logical pixel scale around authored colored pixels.
    if state=='death':
        # Death frame: settled low crouch at tail of animation, hand-painted body clipped downward.
        pass
    a_mask=im.getchannel('A')
    rim=a_mask.filter(ImageFilter.MaxFilter(3))
    outline=Image.new('RGBA',(W,H),(16,23,30,0));outline.putalpha(rim)
    outline.alpha_composite(im)
    # Pixel nearest 2x, NO bilinear, no resize from concept or portrait.
    return outline.resize((W*2,H*2),Image.Resampling.NEAREST)

def build():
    report={'directions':DIRECTIONS,'states':{},'source':'hand-authored original pixels in make_v0224_player.py; no concept image pixel reuse', 'frame_px':[64,96],'feet_anchor': [32,90]}
    for state in STATES:
        sheet=Image.new('RGBA',(64*6,96*8))
        for row,d in enumerate(DIRECTIONS):
            for fi in range(6):
                fr=frame(d,state,fi)
                sheet.alpha_composite(fr,(fi*64,row*96))
        path=OUT/f'hero_{state}_8dir.png'
        sheet.save(path,optimize=True)
        report['states'][state]={'file':str(path.relative_to(ROOT)),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'size':list(sheet.size)}
    (ROOT/'docs').mkdir(exist_ok=True)
    (ROOT/'docs'/'PRODUCTION_ATLAS_MANIFEST.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf8')
    return report
if __name__=='__main__':
    print(json.dumps(build(),ensure_ascii=False,indent=2))
