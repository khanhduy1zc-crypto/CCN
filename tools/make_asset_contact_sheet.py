from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
p=Path(__file__).resolve().parents[1]
w,h=1120,740
img=Image.new('RGB',(w,h),'#101a1d')
d=ImageDraw.Draw(img)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
try:
 title=ImageFont.truetype(font,25);label=ImageFont.truetype(font,16)
except: title=ImageFont.load_default();label=title

def paste_picture(file, box, label_text):
    photo=Image.open(p/'assets'/file).convert('RGBA')
    maxw,maxh=box[2]-box[0],box[3]-box[1]
    ratio=min(maxw/photo.width,maxh/photo.height)
    photo=photo.resize((int(photo.width*ratio),int(photo.height*ratio)), Image.Resampling.NEAREST)
    b=Image.new('RGBA',photo.size,(30,46,46,255));b.alpha_composite(photo)
    img.paste(b.convert('RGB'),(box[0]+(maxw-photo.width)//2,box[1]+(maxh-photo.height)//2))
    d.text((box[0]+8,box[3]+7),label_text,font=label,fill='#ded1a9')

d.text((28,18),'CO TRUNG v0.21 — ACTUAL ASSET SHEETS (NOT A GAME SCREENSHOT)',font=title,fill='#e6d5a9')
paste_picture('hero_walk_8dir.png',(30,64,290,585),'Phuong Nguyen: 8-dir walk / reused v0.20')
paste_picture('wolf_8dir.png',(320,64,580,585),'Wolf: 8-dir placeholder / new art')
paste_picture('cave.png',(615,82,1050,330),'Cave entrance: placeholder')
for i,n in enumerate(['item_stone.png','item_herb.png','item_gu_material.png','item_fang.png','item_wood.png']):
 paste_picture(n,(625+i*85,400,690+i*85,465),'')
d.text((625,492),'5 collected-material icons; new placeholders',font=label,fill='#ded1a9')
d.text((28,690),'Sprite sheets are game assets. Godot native runtime still requires import + QA.',font=label,fill='#bed0c4')
img.save(p/'docs'/'Asset_Sheets_v021.png')
