from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
P=Path(__file__).resolve().parents[1]
DOC=P/'docs'; DOC.mkdir(exist_ok=True)
A=P/'assets/production'
FONT='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
FONTB='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
font=lambda size,b=False:ImageFont.truetype(FONTB if b else FONT,size)
COLORS={'bg':'#10191e','panel':'#1c2e34','line':'#597076','gold':'#d8c8a5','muted':'#9eb0ad','stone':'#283a3d'}
DIRECTIONS=['S','SE','E','NE','N','NW','W','SW']

def make_card(draw, cx, y0, name):
 draw.rounded_rectangle((cx-79,y0,cx+79,y0+302),radius=14,fill=COLORS['panel'],outline=COLORS['line'],width=2)
 draw.text((cx,y0+12),name,fill=COLORS['gold'],font=font(22,True),anchor='ma')
 draw.line((cx-55,y0+262,cx+55,y0+262),fill=COLORS['line'],width=2)

def build_still():
 img=Image.new('RGB',(1560,530),COLORS['bg']);d=ImageDraw.Draw(img)
 d.text((60,35),'PHƯƠNG NGUYÊN  /  WORLD SPRITE v0.22.4',font=font(30,True),fill=COLORS['gold'])
 d.text((60,81),'8 góc nhìn vẽ riêng  •  PNG RGBA trong suốt  •  64 × 96 mỗi frame  •  hiển thị nearest-neighbor',font=font(17),fill=COLORS['muted'])
 s=Image.open(A/'hero_walk_8dir.png').convert('RGBA')
 for i,name in enumerate(DIRECTIONS):
  cx=104+i*193
  make_card(d,cx,140,name)
  fr=s.crop((128,i*96,192,(i+1)*96)).resize((128,192),Image.Resampling.NEAREST)
  img.paste(fr,(cx-64,206),fr)
 d.text((60,484),'Sprite gốc tạo mới từng pixel; không cắt/thu nhỏ từ concept. Trang phục xanh than, tóc đen, điểm neo chân thống nhất.',font=font(17),fill=COLORS['muted'])
 img.save(DOC/'Phuong_Nguyen_8_huong_0224.png',optimize=True)

def build_animation():
 src=Image.open(A/'hero_walk_8dir.png').convert('RGBA')
 bg=Image.new('RGB',(1280,350),COLORS['bg']);dr=ImageDraw.Draw(bg)
 dr.text((30,16),'CỔ TRÙNG / WALK 8 HƯỚNG  •  6 KHUNG / HƯỚNG',font=font(24,True),fill=COLORS['gold'])
 for j,dir in enumerate(DIRECTIONS):
  cx=80+j*154
  dr.text((cx,63),dir,font=font(22,True),fill=COLORS['gold'],anchor='ma')
  dr.rounded_rectangle((cx-67,95,cx+66,317),radius=10,fill=COLORS['panel'])
  dr.line((cx-48,292,cx+48,292), fill=COLORS['line'],width=2)
 frames=[]
 for phase in range(6):
  f=bg.copy()
  for j in range(8):
   sprite=src.crop((phase*64,j*96,(phase+1)*64,(j+1)*96)).resize((128,192),Image.Resampling.NEAREST)
   cx=80+j*154
   f.paste(sprite,(cx-64,108),sprite)
  frames.append(f)
 frames[0].save(DOC/'Walk_8_huong_0224.gif',save_all=True,append_images=frames[1:],duration=115,loop=0,optimize=False)

def create_strip():
 img=Image.new('RGB',(1580,800),COLORS['bg']);d=ImageDraw.Draw(img)
 d.text((40,20),'KIỂM TRA KHUNG HÌNH WALK / PHƯƠNG NGUYÊN',font=font(26,True),fill=COLORS['gold'])
 dirs=['S','E','N','W']
 src=Image.open(A/'hero_walk_8dir.png').convert('RGBA')
 for r,name in enumerate(dirs):
  i=DIRECTIONS.index(name);y=90+r*170
  d.text((40,y+50),name,font=font(22,True),fill=COLORS['gold'])
  for j in range(6):
   x=120+j*230
   d.rounded_rectangle((x-8,y-12,x+125,y+139),fill=COLORS['panel'],outline=COLORS['line'],radius=9)
   im=src.crop((j*64,i*96,(j+1)*64,(i+1)*96))
   enlarged=im.resize((96,144),Image.Resampling.NEAREST)
   img.paste(enlarged,(x+8,y-8),enlarged)
   d.text((x+104,y+98),str(j+1),font=font(18,True),fill=COLORS['gold'])
 img.save(DOC/'Walk_frames_4_huong_0224.png',optimize=True)

if __name__=='__main__':
 build_still();build_animation();create_strip()
 print('made previews')
