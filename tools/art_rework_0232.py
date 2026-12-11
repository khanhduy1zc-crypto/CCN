"""Pixel-native detail pass, NOT an upscale or a resized concept portrait.

Reads v0.23.1 production frames, keeps their alpha/silhouette/coordinates, and
adds hand-tuned palette + fabric/fur details without interpolation.
Requires Pillow for authoring only; no Python dependency at game runtime.
"""
from PIL import Image
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'assets' / 'production'
BACKUP = ROOT / 'assets' / 'production_v0231_backup'
BACKUP.mkdir(exist_ok=True)

HERO_ROBE = {(22,42,57),(38,60,75),(17,28,41),(16,33,46),(42,73,86),(39,55,67),(44,62,75),(51,76,84)}
HERO_HAIR = {(12,21,29),(18,28,39),(16,33,46)}
WOLF_FUR = {(48,57,67),(103,107,107),(52,61,66),(161,167,160),(32,42,49)}
BOAR_FUR = {(81,72,63),(46,38,41),(53,43,42),(33,31,34),(133,104,94),(136,108,97),(74,55,53),(55,42,40)}

def clamp(n): return max(0,min(255, int(n)))
def tint(rgb, amount, blue_bias=0):
    return (clamp(rgb[0]+amount), clamp(rgb[1]+amount), clamp(rgb[2]+amount+blue_bias), 255)

def detail(im, family):
    px=im.load(); fw=64 if family=='human' else 128; fh=96
    fw_count=im.width//fw; rows=im.height//fh
    assert fw_count==6 and rows==8, (family, im.size)
    # Use the native frame pixel grid. No resize, rotation, blur or antialiasing.
    for row in range(rows):
      for frame in range(fw_count):
        x0=frame*fw; y0=row*fh
        for yy in range(5,fh-4):
          for xx in range(5,fw-5):
            x=x0+xx;y=y0+yy
            r,g,b,a=px[x,y]
            if a==0: continue
            rgb=(r,g,b)
            pattern=(xx*13+yy*17+row*7+frame*3) % 31
            if family=='human':
                # Tiny robe weave, folds and embroidered cuffs only where robe exists.
                if rgb in HERO_ROBE and 33<=yy<=81:
                    if (xx*3-yy*2+row)%21 in (0,1) and pattern<8:
                        px[x,y] = tint(rgb, 15, 4)
                    elif (xx+2*yy+frame)%25==3 and 53<yy<82:
                        px[x,y] = tint(rgb,-10)
                elif rgb in HERO_HAIR and yy<49:
                    if (xx*2+yy+row)%17==0 and pattern<12:
                        px[x,y]=tint(rgb,9,6)
                elif rgb==(214,183,155):
                    if (xx+2*yy)%19==0: px[x,y] = tint(rgb, -11)
            elif family=='wolf':
                if rgb in WOLF_FUR:
                    # Staggered fur tufts and belly shading, each mark stays inside silhouette.
                    if (xx*3+yy*2+row*5)%23 in (0,1) and pattern<12:
                        px[x,y] = tint(rgb, 15)
                    elif (xx*2-yy+frame)%29==0 and pattern<6:
                        px[x,y] = tint(rgb, -17)
            elif family=='boar':
                if rgb in BOAR_FUR:
                    if (xx*2+yy*3+row)%19 in (0,1) and pattern<11:
                        px[x,y] = tint(rgb, 13, -3)
                    elif (xx+yy*2+frame*5)%31==1:
                        px[x,y] = tint(rgb, -12)
        if family=='boar':
            # Individual coarse bristles just above the existing dark back profile.
            for xx in range(19,fw-20,7):
                x=x0+xx
                ys=[yy for yy in range(10,62) if px[x,y0+yy][3]>0]
                if not ys: continue
                edge=min(ys)
                if edge<11: continue
                old=px[x,y0+edge]
                if old[:3] not in BOAR_FUR and old[:3]!=(16,21,27): continue
                if row in (0,4): # the front/back silhouette should stay wide, not spiky
                    continue
                px[x,y0+edge-1]=(37,32,32,255)
                if (xx+frame)%3==0 and edge>=12:
                    px[x,y0+edge-2]=(52,40,40,255)
    return im

stats=[]
for path in sorted(SRC.glob('*_8dir.png')):
    name=path.name
    fam= 'human' if name.startswith(('hero_', 'npc_')) else ('wolf' if name.startswith(('wolf_', 'wolf_crazy_', 'wolf_king_')) else ('boar' if name.startswith('boar_') else ''))
    if not fam: continue
    if not (BACKUP/name).exists(): shutil.copy2(path, BACKUP/name)
    image=Image.open(path).convert('RGBA')
    original_alpha=image.getchannel('A').tobytes()
    detail(image,fam)
    # Rework preserves collision anchors and exactly the preexisting nontransparent region,
    # except a handful of intentional bristle pixels for wild boar.
    if fam!='boar': assert image.getchannel('A').tobytes()==original_alpha
    image.save(path, optimize=True)
    stats.append((name,fam))
print('Polished existing production atlases:',len(stats), 'human:',sum(f=='human' for _,f in stats),'wolf:',sum(f=='wolf' for _,f in stats),'boar:',sum(f=='boar' for _,f in stats))
