from pathlib import Path
from PIL import Image,ImageDraw
import json
S=Path(__file__).resolve().parent;records=json.loads((S/'composition.json').read_text());out=Image.new('RGB',(800,1440),(77,83,94));draw=ImageDraw.Draw(out)
for j,(direction,record) in enumerate(records.items()):
 draw.text((5,j*180+3),direction,fill='white');im=Image.open(S/'parts'/direction/'assembled.png').crop((88,122,170,180)).resize((164,116),Image.Resampling.NEAREST);out.paste(im,(0,j*180+25),im)
 for k,name in enumerate(['arm_left','arm_right']):
  for z,folder in enumerate(['baseline_parts','parts']):
   im=Image.open(S/folder/direction/f'{name}.png');box=im.getbbox();im=im.crop(box).resize(((box[2]-box[0])*3,(box[3]-box[1])*3),Image.Resampling.NEAREST);x=180+k*300+z*135;out.paste(im,(x,j*180+30),im);draw.text((x,j*180+5),name+(' vorher' if z==0 else ' komplett'),fill='white')
out.save(S/'inspection/arm_parts_repaired.png')
