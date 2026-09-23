from pathlib import Path
from PIL import Image,ImageDraw
S=Path(__file__).resolve().parent;A=S.parent
out=Image.new('RGB',(2048,720),(77,83,94));draw=ImageDraw.Draw(out)
for i in range(8):
 ref=Image.open(S/'godot_reference_lab'/f'reference_pose_{i:02}.png').crop((300,150,660,555)).resize((240,270),Image.Resampling.NEAREST);out.paste(ref,(i*256+8,30));draw.text((i*256+4,8),f'Godot phase {i:02} (with display arc)',fill='white')
 frame=Image.open(A/'jump/south/frames'/f'frame_{i:02}.png').crop((64,48,192,208)).resize((256,320),Image.Resampling.NEAREST);out.paste(frame,(i*256,380),frame);draw.text((i*256+4,355),f'PNG pose {i:02} (without arc)',fill='white')
out.save(A/'jump/_preview/godot_reference_comparison.png')
