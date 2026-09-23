from pathlib import Path
from PIL import Image,ImageDraw
from collections import defaultdict,Counter
import json
R=Path('/Users/christiandreger/Desktop/Websites - Projekte/Farming');P=R/'game/art/2d/characters/player/duskroot/rigging_test/body_parts';ref=Image.open(R/'game/art/references/character/Idle/rotations/south.png').convert('RGBA');rp=ref.load();index=defaultdict(list)
for y in range(256):
 for x in range(256):
  if rp[x,y][3]:index[rp[x,y]].append((x,y))
D={};imgs=[('south reference',ref)]
for f in P.rglob('south.png'):
 im=Image.open(f).convert('RGBA');ip=im.load();pts=[(x,y,ip[x,y]) for y in range(im.height) for x in range(im.width) if ip[x,y][3]];votes=Counter()
 for x,y,c in pts:
  if max(c[:3])>=45 and len(index[c])<500:
   for xx,yy in index[c]:votes[xx-x,yy-y]+=1
 scores=[]
 for (dx,dy),v in votes.most_common(20):scores.append((sum(0<=x+dx<256 and 0<=y+dy<256 and rp[x+dx,y+dy]==c for x,y,c in pts),dx,dy))
 exact,dx,dy=max(scores);n=str(f.parent.relative_to(P));D[n]={'source':str(f),'offset':[dx,dy],'exact':exact,'opaque':len(pts),'size':list(im.size),'bbox':list(im.getbbox())};imgs.append((n,im));print(n,D[n])
out=Image.new('RGB',(1820,620),(77,83,94));d=ImageDraw.Draw(out)
for i,(n,im) in enumerate(imgs):
 d.text((i*260+8,8),n,fill='white');crop=im.crop(im.getbbox());up=crop.resize((crop.width*4,crop.height*4),Image.Resampling.NEAREST);out.paste(up,(i*260+8,30),up)
out.save('/tmp/duskroot-breathing-work/south_parts.png');Path('/tmp/duskroot-breathing-work/south_alignment.json').write_text(json.dumps(D,indent=2))
print('ref bounds',ref.getbbox())
