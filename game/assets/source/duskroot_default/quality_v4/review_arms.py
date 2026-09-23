from pathlib import Path
from PIL import Image,ImageDraw
import json
from audit import components,internal_holes
S=Path(__file__).resolve().parent
summary={}
for action in ['jump','walk','sprint','sprint_jump','fight_left','fight_right']:
 poses=json.loads((S/f'{action}_poses.json').read_text());out=Image.new('RGB',(1536,1024),(77,83,94));dr=ImageDraw.Draw(out);summary[action]={}
 for j,(d,rows) in enumerate(poses.items()):
  summary[action][d]=[]
  for i,pose in enumerate(rows):
   result={}
   for k,n in enumerate(['arm_left','arm_right']):
    im=Image.open(S/pose['parts_directory']/f'{n}.png').convert('RGBA');bb=im.getbbox();cx=(bb[0]+bb[2])//2;cy=(bb[1]+bb[3])//2;crop=im.crop((cx-24,cy-28,cx+24,cy+28)).resize((96,112),Image.Resampling.NEAREST);out.paste(crop,(i*192+k*96,j*128+16),crop);dr.text((i*192+k*96+2,j*128+2),f'{d} {i:02} {n[4:5].upper()}',fill='white')
    result[n]={'components':len(components(im)),'enclosed_transparent_pixels':len(internal_holes(im)),'bbox':bb,'palette_colors':len(im.getcolors(100000))-1}
   summary[action][d].append(result)
 out.save(S/'inspection'/f'{action}_arms_all_frames.png')
(S/'arm_frame_validation.json').write_text(json.dumps(summary,indent=2)+'\n')
