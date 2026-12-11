from PIL import Image,ImageDraw,ImageFilter
from pathlib import Path
import math,json,hashlib
ROOT=Path(__file__).resolve().parents[1]; OUT=ROOT/'assets/production';OUT.mkdir(exist_ok=True,parents=True)
D=['S','SE','E','NE','N','NW','W','SW']; HUMAN_STATES=['idle','walk','run','punch','kick','cast','hit','death','ride_idle','ride_move']
# This generator is deliberately drawn at native frame resolution. No concept/portrait input is opened.
INK='#121c27';HAIR='#111c29';HAIR_LIGHT='#334c54';FAC='#d6b79b';FAC_SH='#a98c7b';NAVY='#263c4b';COAT='#162a39';HEM='#10212e';HILITE='#59747a';BELT='#ad9871'
def pdraw(im):return ImageDraw.Draw(im)
def line(d,pts,c,w=1):d.line([(int(x),int(y)) for x,y in pts],fill=c,width=w)
def poly(d,pts,c):d.polygon([(int(x),int(y)) for x,y in pts],fill=c)
def rect(d,box,c):d.rectangle(tuple(map(int,box)),fill=c)
def hero(direction,state,phase):
    im=Image.new('RGBA',(64,96));d=pdraw(im)
    direction_index=D.index(direction); right=direction in ('SE','E','NE');left=direction in ('SW','W','NW')
    front=direction in ('S','SE','SW');back=direction in ('N','NE','NW');side=direction in ('E','W'); sx=1 if right else -1 if left else 0
    move=state in ('walk','run','ride_move'); locomotion=2 if state=='walk' else 4 if state=='run' else 1
    gait=[0,1,2,1,0,-1][phase]*locomotion if move else 0
    bob=[0,-1,-2,-1,0,1][phase] if move else [0,0,-1,0,0,0][phase]
    if state=='hit':bob=2 if phase in (1,2) else 0
    if state=='death':bob=5 if phase>=3 else 1
    # Character is intentionally human-proportioned, head ~17px of 75px height.
    cx=32; by=bob
    # Ground contact comes from feet only; independent walking leg articulation.
    legl=(27+sx*2-gait,82+by); legr=(37+sx*2+gait,82+by)
    for j,(lx,ly) in enumerate([legl,legr]):
        lift=abs(gait)//2 if j==(phase//2)%2 else 0
        poly(d,[(lx-3,71+by),(lx+3,71+by),(lx+3,89+by-lift),(lx-2,89+by-lift)],HEM if j==0 else NAVY)
        rect(d,(lx-4,87+by-lift,lx+4,90+by-lift),INK)
        line(d,[(lx-4,87+by-lift),(lx+2,87+by-lift)],'#50626a')
    sway=(phase-2)*0.8 if move else 0
    # Back hair tails below the robe, with persistent asymmetry.
    hx=32-4*sx
    poly(d,[(hx-5,26+by),(hx+5,26+by),(hx+5+sway,65+by),(hx+2+sway,72+by),(hx-5+sway,61+by)],HAIR)
    line(d,[(hx-2,34+by),(hx-2+sway,62+by)],HAIR_LIGHT)
    # Slim layered robe and weighted hem, narrow shoulders / high collar.
    poly(d,[(26,43+by),(38,43+by),(43+sx+sway,76+by),(38+sx+sway,81+by),(32+sway,76+by),(25+sway,81+by),(20+sway,76+by)],HEM)
    poly(d,[(25,44+by),(37,44+by),(39+sx+sway,73+by),(34+sway,77+by),(28+sway,74+by),(23+sway,76+by)],COAT)
    line(d,[(24,66+by),(21+sway,76+by),(27+sway,78+by)],NAVY,2)
    line(d,[(37,65+by),(40+sway,75+by)],HILITE)
    # Torso, asymmetrical fabric collar for all 8 direction views.
    poly(d,[(25,39+by),(29,36+by),(37,36+by),(41,41+by),(40,62+by),(37,68+by),(25,68+by),(23,61+by)],NAVY)
    poly(d,[(30,37+by),(38,38+by),(33,52+by),(29,60+by),(27,49+by)],COAT)
    if front:
        line(d,[(26,40+by),(33,47+by),(30,57+by)],'#aec2ba',2)
        line(d,[(38,39+by),(33,49+by),(37,59+by)],HILITE,2)
    elif back:
        line(d,[(28,41+by),(29,62+by)],HILITE)
    else:
        line(d,[(26,41+by),(33+sx,53+by),(34+sx,65+by)],HILITE)
    rect(d,(23,60+by,41,64+by),INK);line(d,[(25,61+by),(40,61+by)],BELT,2)
    rect(d,(32+sx*3,61+by,35+sx*3,64+by),'#e4cf9c')
    line(d,[(40,63+by),(42+sx,70+by),(41+sx,73+by)],BELT)
    # Arms animate as independent limbs, with deliberate attacking anticipation.
    wind=phase in (2,3)
    arm_left=(21-sx,61+by+(gait//2 if move else 0)); arm_right=(44+sx,59+by-(gait//2 if move else 0))
    if state in ('punch','attack') and wind:arm_right=(49+sx*8,42+by);arm_left=(20,51+by)
    if state=='kick' and wind:arm_right=(42+sx*4,46+by);arm_left=(21,46+by)
    if state=='cast':arm_right=(45+sx*5,34+by- (6 if wind else 0));arm_left=(19-sx,44+by)
    if state=='hit':arm_left=(22,43+by);arm_right=(44,46+by)
    for endpoint,near in ((arm_left,False),(arm_right,True)):
        shoulder=39 if near else 25
        cuff='#2a4956' if near else COAT
        poly(d,[(shoulder-2,42+by),(shoulder+2,42+by),(endpoint[0]+3,endpoint[1]-4),(endpoint[0]+1,endpoint[1]+3),(endpoint[0]-3,endpoint[1]+3)],cuff)
        line(d,[(shoulder+1,43+by),(endpoint[0],endpoint[1])],HILITE if near else NAVY)
        rect(d,(endpoint[0]-3,endpoint[1],endpoint[0]+2,endpoint[1]+2),BELT)
        rect(d,(endpoint[0]-2,endpoint[1]+2,endpoint[0]+2,endpoint[1]+4),FAC)
    # Head/neck, real perspective-specific facial features (not mirrored/rotated source).
    rect(d,(30,33+by,34,41+by),FAC_SH)
    if back:
        poly(d,[(25,22+by),(27,13+by),(32,10+by),(38,13+by),(40,23+by),(39,38+by),(34,42+by),(27,35+by)],HAIR)
        poly(d,[(27,18+by),(37,18+by),(37,35+by),(31,40+by),(27,34+by)],'#273743')
        if sx!=0:
            tx=39 if sx>0 else 24
            rect(d,(tx,24+by,tx+3,33+by),FAC_SH)
            rect(d,(tx+1,27+by,tx+2,28+by),INK)
        line(d,[(30,15+by),(30,37+by),(34,40+by)],HAIR_LIGHT)
    elif side:
        poly(d,[(25,16+by),(30,10+by),(37,12+by),(40,18+by),(39,35+by),(30,39+by),(24,32+by)],HAIR)
        rect(d,(28,19+by,39,34+by),FAC_SH)
        if sx>0:
            poly(d,[(38,23+by),(42,26+by),(39,30+by),(37,30+by)],FAC)
            rect(d,(36,25+by,38,26+by),INK)
            line(d,[(31,19+by),(38,20+by)],HAIR_LIGHT)
            poly(d,[(24,20+by),(28,13+by),(31,18+by),(29,32+by)],HAIR)
        else:
            poly(d,[(26,23+by),(22,26+by),(25,30+by),(27,30+by)],FAC)
            rect(d,(27,25+by,29,26+by),INK)
            poly(d,[(35,16+by),(40,17+by),(40,30+by),(36,39+by)],HAIR)
            line(d,[(34,17+by),(28,19+by)],HAIR_LIGHT)
    else:
        hxshift=sx*2
        rect(d,(26+hxshift,17+by,38+hxshift,34+by),FAC)
        rect(d,(27+hxshift,21+by,27+hxshift,33+by),FAC_SH)
        if sx==0:
            rect(d,(29,26+by,30,27+by),INK);rect(d,(36,26+by,37,27+by),INK)
            rect(d,(33,32+by,35,32+by),FAC_SH)
        else:
            rect(d,(32+hxshift,26+by,34+hxshift,27+by),INK)
            rect(d,(36+hxshift,28+by,37+hxshift,29+by),INK)
        poly(d,[(25,25+by),(25,18+by),(29,13+by),(36,12+by),(41,18+by),(39,24+by),(34,22+by),(30,28+by)],HAIR)
        poly(d,[(25,19+by),(30,12+by),(37,13+by),(35,19+by),(29,22+by)],'#2c3e4b')
        line(d,[(29,16+by),(35,15+by),(39,19+by)],HAIR_LIGHT)
        line(d,[(38,20+by),(34,30+by)],HAIR,2)
    # Hair clasp and flowing asymmetrical ribbon.
    rect(d,(30,11+by,34,13+by),INK);rect(d,(31,11+by,32,11+by),'#e9dfb5')
    if front:
        poly(d,[(38+sx,18+by),(42+sx,22+by),(45+sx+sway,44+by),(42+sx+sway,50+by),(39+sx,39+by)],HAIR)
        line(d,[(42+sx,26+by),(43+sx+sway,42+by)],HAIR_LIGHT)
    if state=='cast' and phase in (2,3,4):
        ex,ey=arm_right
        line(d,[(ex,ey-9),(ex,ey+3)],'#86d6cf',2);line(d,[(ex-5,ey-3),(ex+5,ey-3)],'#5caba6',2)
    if state in ('punch','kick') and phase in (2,3):
        ex,ey=arm_right
        line(d,[(ex+4*sx,ey-4),(ex+9*sx+3,ey-5)],'#b2d3cb')
    if state=='death' and phase>=3:
        # Explicit prone frame, rather than rotating entire portrait.
        flat=Image.new('RGBA',(64,96));f=pdraw(flat)
        poly(f,[(14,78),(23,72),(42,73),(50,81),(44,88),(17,88)],COAT)
        rect(f,(30,74,44,81),HAIR);rect(f,(41,78,46,83),FAC_SH)
        im=flat
    # 1px opaque outline, no resampling and fully transparent outside.
    a=im.getchannel('A'); rim=a.filter(ImageFilter.MaxFilter(3))
    shell=Image.new('RGBA',(64,96),(12,21,29,0));shell.putalpha(rim);shell.alpha_composite(im)
    return shell

ANIMALS={
'wolf':('#676b6b','#303943','#a1a7a0','#343d42','#e6bc73'),
'wolf_crazy':('#74625c','#392b31','#b48a78','#754043','#ff5b58'),
'wolf_king':('#5b6074','#282b3b','#a6aab4','#34354d','#f8b76c'),
'boar':('#51483f','#2e2629','#9a8270','#352b2a','#df8e50')}
def animal(kind,direction,state,phase):
    body,shadow,light,mane,eye=ANIMALS[kind];boar=kind=='boar'
    im=Image.new('RGBA',(64,48));p=pdraw(im);idx=D.index(direction)
    right=direction in ('SE','NE','E');left=direction in ('SW','NW','W');side=direction in ('E','W')
    front=direction in ('S','SW','SE');back=direction in ('N','NE','NW')
    sx=1 if right else -1 if left else 0
    stride=[0,2,4,2,0,-2][phase] if state in ('walk','run','charge') else 0
    bob=[0,-1,-1,0,1,0][phase] if state in ('walk','run','charge') else [0,0,-1,0,0,0][phase]
    if state=='hit':bob = 2 if phase in (1,2) else 0
    cx,cy=32,26+bob
    if side or sx!=0:
        # Wolf has low-slung, LONG athletic torso; boar has deep/heavy rounded shoulders.
        if boar:
            p.ellipse((10,12+bob,50,38+bob),fill=shadow)
            p.ellipse((12,11+bob,50,35+bob),fill=body)
            p.ellipse((22,11+bob,53,37+bob),fill=body)
            p.polygon([(12,20+bob),(7,17+bob),(11,27+bob)],fill=shadow) # short tail
        else:
            p.polygon([(12,19+bob),(6,14+bob),(2,9+bob),(5,23+bob),(16,27+bob)],fill=shadow)
            p.line([(7,18+bob),(2,11+bob)],fill=light, width=2)
            p.ellipse((11,16+bob,49,32+bob),fill=shadow)
            p.ellipse((15,14+bob,47,28+bob),fill=body)
            p.polygon([(18,16+bob),(29,12+bob),(39,14+bob),(42,23+bob),(22,26+bob)],fill=light)
        # Thick short boar feet vs slender long wolf legs. Different stride/hoof.
        for fx in ((20,32,40,47) if boar else (18,29,39,47)):
            shift = int(stride/3) * (1 if fx in (20,18,40,39) else -1)
            if boar:
                p.polygon([(fx-5,31+bob),(fx+3,30+bob),(fx+3+shift,43+bob),(fx-5+shift,43+bob)],fill=shadow)
                p.rectangle((fx-5+shift,42+bob,fx+3+shift,44+bob),fill='#211f22')
            else:
                p.polygon([(fx-3,26+bob),(fx+2,27+bob),(fx+1+shift,43+bob),(fx-2+shift,43+bob)],fill=shadow)
                p.line([(fx-3+shift,42+bob),(fx+3+shift,42+bob)],fill='#202a31',width=2)
        if boar:
            # Big neck, shoulders and deep snout, clearly arched white tusk.
            p.ellipse((35,16+bob,57,37+bob),fill=body)
            p.polygon([(47,24+bob),(61,25+bob),(61,34+bob),(49,35+bob)],fill='#85685e') if sx>=0 else p.polygon([(12,24+bob),(2,25+bob),(2,34+bob),(14,35+bob)],fill='#85685e')
            tx=52 if sx>=0 else 10
            p.polygon([(tx-3,32+bob),(tx+3,24+bob),(tx+5,19+bob),(tx+5,34+bob)],fill='#fff0ce') if sx>=0 else p.polygon([(tx+3,32+bob),(tx-3,24+bob),(tx-5,19+bob),(tx-5,34+bob)],fill='#fff0ce')
            for q in range(12):
                xx=22+q*2
                p.polygon([(xx-2,17+bob),(xx,8+bob-(q%3)),(xx+2,19+bob)],fill=mane)
            p.ellipse((50 if sx>=0 else 12,22+bob,52 if sx>=0 else 14,24+bob),fill=eye)
            p.rectangle((60 if sx>=0 else 2,29+bob,61 if sx>=0 else 3,30+bob),fill='#372a28')
        else:
            # Long tapered muzzle, two sharp ears, back mane and keen eye.
            p.polygon([(42,20+bob),(54,16+bob),(60,23+bob),(51,28+bob),(41,26+bob)],fill=body) if sx>=0 else p.polygon([(21,20+bob),(9,16+bob),(3,23+bob),(12,28+bob),(22,26+bob)],fill=body)
            headx=46 if sx>=0 else 16
            p.polygon([(headx-8,20+bob),(headx-5,5+bob),(headx+1,19+bob)],fill=mane)
            p.polygon([(headx+1,19+bob),(headx+8,7+bob),(headx+9,23+bob)],fill=shadow)
            p.polygon([(headx-8,22+bob),(headx,13+bob),(headx+7,26+bob)],fill=body)
            p.point((headx+5 if sx>=0 else headx-5,21+bob),fill=eye)
            p.rectangle((60 if sx>=0 else 3,23+bob,61 if sx>=0 else 4,24+bob),fill='#141e27')
            for q in range(8):
                xx=27+q*2
                p.polygon([(xx-2,16+bob),(xx,11+bob),(xx+2,18+bob)],fill=mane)
    else:
        # Frontal/back views show wide head for boar, narrower wolf and real depth.
        bw=24 if boar else 17
        p.ellipse((32-bw,9+bob,32+bw,35+bob),fill=shadow)
        p.ellipse((32-bw+3,11+bob,32+bw-3,34+bob),fill=body)
        for fx in ((18,43) if boar else (22,42)):
            sh=int(stride/3) if fx<32 else -int(stride/3)
            p.polygon([(fx-5,32+bob),(fx+5,32+bob),(fx+5+sh,44+bob),(fx-5+sh,44+bob)],fill=shadow)
        if front:
            hw=20 if boar else 13
            p.ellipse((32-hw,15+bob,32+hw,38+bob),fill=body)
            if boar:
                p.rectangle((20,28+bob,44,38+bob),fill='#886c61')
                p.ellipse((26,32+bob,29,35+bob),fill='#4a3735');p.ellipse((36,32+bob,39,35+bob),fill='#4a3735')
                for tx in (14,48):p.polygon([(tx-4,36+bob),(tx-2,25+bob),(tx+3,33+bob)],fill='#f9e8c5')
                for a in range(9):
                    x=17+a*4
                    p.polygon([(x-2,18+bob),(x,7+bob-a%3),(x+3,19+bob)],fill=mane)
            else:
                p.polygon([(25,27+bob),(32,43+bob),(39,27+bob)],fill=light)
                p.polygon([(23,20+bob),(20,6+bob),(30,17+bob)],fill=mane)
                p.polygon([(34,17+bob),(43,5+bob),(41,22+bob)],fill=shadow)
            for ex in ((22,42) if boar else (27,37)):
                p.rectangle((ex,24+bob,ex+2,26+bob),fill=eye)
        else:
            # No eyes in fully backwards N view, asymmetric hair ridge in rear quarter.
            for v in range(5):
                x=22+v*5
                p.polygon([(x-3,14+bob),(x,5+bob),(x+4,15+bob)],fill=mane)
            p.line([(28,24+bob),(34,31+bob)],fill=light,width=1)
            if not boar:
                p.polygon([(22,32+bob),(16,25+bob),(11,20+bob),(15,36+bob)],fill=shadow)
    # Front/rear quarter views are separately drawn, not the same profile
    # relabelled. Closer muzzle, shoulder overlap and foreshortened paws
    # establish actual diagonal facing even from a distant camera.
    if direction in ('SE','SW'):
        sgn = 1 if right else -1
        if boar:
            p.ellipse((31 if sgn>0 else 13,19+bob,55 if sgn>0 else 37,35+bob),fill=body)
            p.polygon([(49 if sgn>0 else 14,33+bob),(53 if sgn>0 else 10,25+bob),(56 if sgn>0 else 8,31+bob)],fill='#f9e8c5')
            p.line([(31 if sgn>0 else 32,36+bob),(48 if sgn>0 else 16,40+bob)],fill=shadow,width=3)
        else:
            p.polygon([(32 if sgn>0 else 32,24+bob),(50 if sgn>0 else 14,18+bob),(57 if sgn>0 else 7,28+bob),(46 if sgn>0 else 18,32+bob)],fill=body)
            p.polygon([(42 if sgn>0 else 22,30+bob),(50 if sgn>0 else 14,38+bob),(38 if sgn>0 else 26,35+bob)],fill=light)
            p.line([(21,36+bob),(24,44+bob)],fill=shadow,width=3)
    elif direction in ('NE','NW'):
        sgn = 1 if right else -1
        if boar:
            p.polygon([(21,14+bob),(36,9+bob),(46,19+bob),(37,29+bob),(24,25+bob)],fill=mane)
            p.line([(13,32+bob),(41,33+bob)],fill=shadow,width=2)
        else:
            p.polygon([(20,15+bob),(32,9+bob),(43,15+bob),(34,28+bob),(24,24+bob)],fill=mane)
            p.line([(19,27+bob),(31,31+bob)],fill=light,width=2)
    elif direction=='E':
        p.line([(22,11+bob),(34,13+bob)],fill=light,width=2)
    elif direction=='W':
        p.line([(30,10+bob),(43,13+bob)],fill=light,width=2)
    if state in ('attack','charge') and phase in (2,3):
        p.line([(55,22+bob),(62,19+bob)],fill='#e5be8a',width=2)
    if state=='hit' and phase in (1,2):
        p.line([(22,12+bob),(18,7+bob)],fill='#eeddb2',width=2)
    if state=='death' and phase>=3:
        # Distinct low silhouette death animation drawn anew, NOT rotating/scaling.
        dead=Image.new('RGBA',(64,48));z=pdraw(dead)
        z.ellipse((11,32,55,43),fill=shadow);z.ellipse((15,31,54,40),fill=body)
        z.polygon([(44,33),(53,27),(58,39)],fill=body)
        im=dead
    alpha=im.getchannel('A'); rim=alpha.filter(ImageFilter.MaxFilter(3))
    out=Image.new('RGBA',(64,48),(16,21,27,0));out.putalpha(rim);out.alpha_composite(im)
    return out.resize((128,96),Image.Resampling.NEAREST)

def atlas(make,states,root_prefix,fw,fh):
    for state in states:
        sheet=Image.new('RGBA',(fw*6,fh*8))
        for r,dir in enumerate(D):
            for k in range(6):sheet.alpha_composite(make(dir,state,k),(k*fw,r*fh))
        sheet.save(OUT/f'{root_prefix}_{state}_8dir.png',optimize=True)

atlas(hero,HUMAN_STATES,'hero',64,96)
for kind in ANIMALS:
    atlas(lambda dir,state,k:animal(kind,dir,state,k),['idle','walk','run','attack','charge','hit','death'],kind,128,96)
# Flame icon drawn at pixel grid, separate from world fire projectile.
icon=Image.new('RGBA',(48,48));dr=pdraw(icon)
dr.polygon([(24,3),(34,19),(40,11),(37,31),(30,43),(14,41),(10,30),(17,15)],fill='#af331f')
dr.polygon([(25,11),(31,22),(34,30),(28,40),(18,37),(17,29)],fill='#f77c25')
dr.polygon([(25,21),(28,31),(25,39),(21,33)],fill='#ffe29b')
icon.save(ROOT/'assets/gu_hoa_tien.png')
# Presentation is only an art preview, never used as game texture.
from PIL import ImageFont
W,H=1080,565; preview=Image.new('RGB',(W,H),'#111e25');pd=pdraw(preview)
for col,(name,kind) in enumerate([('PHƯƠNG NGUYÊN','hero'),('DÃ LANG','wolf'),('LỢN RỪNG','boar')]):
    x0=20+col*355
    pd.text((x0+10,14),name,fill='#e7d4a6')
    for row,dir in enumerate(D):
        if kind=='hero':
            cell=Image.open(OUT/f'hero_walk_8dir.png'); fw,fh=64,96
        else:
            cell=Image.open(OUT/f'{kind}_walk_8dir.png');fw,fh=128,96
        frag=cell.crop((fw*2,fh*row,fw*3,fh*(row+1)))
        if kind=='hero': frag=frag.resize((80,120),Image.Resampling.NEAREST)
        else:frag=frag.resize((128,96),Image.Resampling.NEAREST)
        y0=52+row*62
        thumb=frag.resize((frag.width//2,frag.height//2),Image.Resampling.NEAREST)
        preview.paste(thumb,(x0+56,y0-3),thumb)
        pd.text((x0+8,y0+12),dir,fill='#d4ddd2')
    pd.line([(x0+345,12),(x0+345,H-10)],fill='#364a4c',width=1)
preview.save(ROOT/'docs/v0231_sprites_preview.png')
report={'directions':D,'human_frame':[64,96],'beast_frame':[128,96],'frames_each':6,'states_human':HUMAN_STATES,'states_beast':['idle','walk','run','attack','charge','hit','death'],'source':'new native-pixel authored PIL shapes; no pasted concept textures','sha256':{f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in OUT.glob('*_8dir.png') if f.name.startswith(('hero_','wolf_','wolf_crazy_','wolf_king_','boar_'))}}
(ROOT/'docs/v0231_sprite_manifest.json').write_text(json.dumps(report,ensure_ascii=False,indent=2))
print('Generated',len(report['sha256']),'atlases')
