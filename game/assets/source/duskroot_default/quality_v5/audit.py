from pathlib import Path
from PIL import Image
import json,collections
A=Path(__file__).resolve().parent.parent

def components(im):
 opaque={(x,y) for y in range(im.height) for x in range(im.width) if im.getpixel((x,y))[3]};groups=[]
 while opaque:
  q=[opaque.pop()];g=[]
  while q:
   x,y=q.pop();g.append((x,y))
   for dx in [-1,0,1]:
    for dy in [-1,0,1]:
     p=(x+dx,y+dy)
     if p in opaque:opaque.remove(p);q.append(p)
  groups.append(g)
 return sorted(groups,key=len,reverse=True)
if __name__=='__main__':
 for action in ['jump','walk','sprint','sprint_jump','fight_left','fight_right','sleep']:
  defects=[]
  for f in (A/action).glob('*/frames/*.png'):
   im=Image.open(f).convert('RGBA');g=components(im)
   if len(g)>1:defects.append((f.parent.parent.name,f.stem,[len(x) for x in g]))
  print(action,defects)

def internal_holes(im):
 a=im.getchannel('A');bb=im.getbbox();remaining={(x,y) for y in range(bb[1]-1,bb[3]+1) for x in range(bb[0]-1,bb[2]+1) if not a.getpixel((x,y))};todo=[(bb[0]-1,bb[1]-1)];remaining.remove(todo[0])
 while todo:
  x,y=todo.pop()
  for p in [(x-1,y),(x+1,y),(x,y-1),(x,y+1)]:
   if p in remaining:remaining.remove(p);todo.append(p)
 return remaining
