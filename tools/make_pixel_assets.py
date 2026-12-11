from PIL import Image,ImageDraw
from pathlib import Path
import math,random
random.seed(23)
base=Path(__file__).resolve().parents[1]/'assets'

# Handmade-by-code directional wolf sheet; VALID PLACEHOLDER, not final bespoke sprites.
sheet=Image.new('RGBA',(384,768))
for direction in range(8):
    angle=math.radians(90-45*direction)
    # angle here varies direction; show front/back when facing toward camera.
    for frame in range(6):
        im=Image.new('RGBA',(64,96))
        dr=ImageDraw.Draw(im)
        jitter=[0,2,3,1,-2,-1][frame]
        # body and tail: quadruped with long snout, 4 different leg phases
        cx=31; cy=55+jitter//2
        facingright = direction in (1,2,3)
        facingleft=direction in (5,6,7)
        front = direction in (0,1,7)
        back = direction in (3,4,5)
        side=facingright or facingleft
        outline='#17222a'; dark='#394651';mid='#667480';light='#9ca6a2';eye='#b4ddac'
        # shadow
        dr.ellipse((13,77,54,87),fill=(1,8,10,55))
        if side:
            sign=1 if facingright else -1
            # feet
            for idx, leg in enumerate((21,30,42,48)):
                swing=[0,2,3,1,-1,-2][(frame+idx*2)%6]
                dr.polygon([(leg-4,cy+12),(leg+2,cy+12),(leg+3+swing,79),(leg-3+swing,79)],fill=outline)
                dr.line((leg-2,cy+15,leg-1+swing,76),fill=mid,width=2)
            # tail at behind
            tx=14 if facingright else 51
            dr.polygon([(tx,cy-7),(tx-12*sign,cy-21),(tx-16*sign,cy-20),(tx-6*sign,cy+2)],fill=dark)
            dr.polygon([(tx-5*sign,cy-9),(tx-12*sign,cy-19),(tx-17*sign,cy-20),(tx-10*sign,cy-10)],fill=light)
            dr.ellipse((17,cy-16,49,cy+16),fill=outline)
            dr.ellipse((19,cy-14,47,cy+13),fill=mid)
            dr.polygon([(23,cy-13),(30,cy-20),(35,cy-15),(47,cy-9),(43,cy)],fill=dark)
            head_x=47 if facingright else 18
            dr.ellipse((head_x-11,cy-23,head_x+9,cy-3),fill=outline)
            dr.ellipse((head_x-9,cy-21,head_x+7,cy-5),fill=mid)
            dr.polygon([(head_x-7,cy-18),(head_x-2,cy-32),(head_x+2,cy-22)],fill=outline)
            dr.polygon([(head_x+1,cy-18),(head_x+7,cy-30),(head_x+9,cy-14)],fill=outline)
            dr.polygon([(head_x+3*sign,cy-12),(head_x+18*sign,cy-10),(head_x+12*sign,cy-2),(head_x,cy-4)],fill=light)
            dr.rectangle((min(head_x+6*sign,head_x+7*sign),cy-17,max(head_x+6*sign,head_x+7*sign),cy-15),fill=eye)
            dr.ellipse((head_x+13*sign-2,cy-11,head_x+13*sign+2,cy-8),fill=outline)
        else:
            # frontal/rear wolf: different silhouette, no sprite mirror
            for legx in (22,28,38,44):
                shift=[-2,0,2,1,0,-1][(frame+legx)%6]
                dr.polygon([(legx-3,cy+12),(legx+3,cy+12),(legx+2+shift,81),(legx-3+shift,81)],fill=outline)
            dr.ellipse((15,cy-14,49,cy+16),fill=outline)
            dr.ellipse((18,cy-13,46,cy+13),fill=mid)
            if front:
                dr.polygon([(23,cy-18),(18,cy-31),(28,cy-23),(38,cy-23),(46,cy-31),(43,cy-14)],fill=outline)
                dr.ellipse((21,cy-24,44,cy-2),fill=mid)
                dr.polygon([(25,cy-11),(38,cy-11),(36,cy+2),(28,cy+2)],fill=light)
                dr.ellipse((24,cy-16,27,cy-14),fill=eye)
                dr.ellipse((38,cy-16,41,cy-14),fill=eye)
                dr.ellipse((31,cy-3,35,cy+1),fill=outline)
            else:
                dr.ellipse((22,cy-24,42,cy-7),fill=dark)
                dr.polygon([(23,cy-18),(21,cy-30),(28,cy-22),(37,cy-22),(43,cy-31),(41,cy-18)],fill=outline)
                dr.line((27,cy-13,37,cy-13),fill=light,width=1)
        # fur highlights pixellated texture
        for k in range(5):
            x=25+(k*7)%18; y=cy-10+(k*9)%17
            dr.rectangle((x,y,x+2,y+2),fill=(155,170,166,140))
        sheet.alpha_composite(im,(frame*64,direction*96))
sheet.save(base/'wolf_8dir.png')


def icon(name,kind):
 im=Image.new('RGBA',(64,64),(0,0,0,0));d=ImageDraw.Draw(im)
 d.rounded_rectangle((4,4,59,59),8,fill='#122726',outline='#a99868',width=3)
 if kind=='stone':
  d.polygon([(17,45),(18,22),(32,13),(48,23),(47,42),(33,52)],fill='#436e70',outline='#9fd0c4',width=3)
  d.polygon([(32,13),(35,37),(17,45)],fill='#6bbfb8')
  d.line((18,22,35,37,48,23),fill='#d2f5db',width=2)
 elif kind=='herb':
  d.line((30,49,32,19),fill='#92c36c',width=4)
  d.ellipse((15,19,34,32),fill='#58995c',outline='#d2e49a',width=2)
  d.ellipse((31,27,52,41),fill='#76aa72',outline='#e6f4b4',width=2)
 elif kind=='gu':
  d.ellipse((17,19,48,43),fill='#5a7585',outline='#c6a96a',width=3)
  d.ellipse((23,25,41,35),fill='#d6d2a7')
  d.line((16,13,27,21,40,13,50,20),fill='#d9c37a',width=2)
 elif kind=='fang':
  d.polygon([(19,12),(44,16),(38,33),(29,51),(26,31)],fill='#eee0bd',outline='#a49475')
  d.line((22,18,28,29,29,45),fill='#ffffff',width=2)
 elif kind=='wood':
  d.polygon([(17,20),(43,15),(51,27),(48,47),(23,51),(13,41)],fill='#715338',outline='#ba8b52',width=3)
  d.line((18,26,46,23),fill='#c5a073',width=3)
  d.line((22,44,44,40),fill='#c5a073',width=2)
 im.save(base/('item_'+name+'.png'))
for name,kind in [('stone','stone'),('herb','herb'),('gu_material','gu'),('fang','fang'),('wood','wood')]: icon(name,kind)
print('Generated wolf directional sheet and 5 item icons')
