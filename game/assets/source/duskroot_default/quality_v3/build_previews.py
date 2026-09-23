from pathlib import Path
from PIL import Image,ImageDraw
import json
A=Path(__file__).resolve().parent.parent
ACTIONS=['jump','walk','sprint','sprint_jump','sleep','fight_left','fight_right'];D=['south','southwest','west','northwest','north','northeast','east','southeast'];cfg={}
for action in ACTIONS:
 rel='fight/'+action.split('_')[1] if action.startswith('fight_') else action
 root=A/rel
 m=json.loads((root/'manifest.json').read_text());cfg[action]={'path':rel,'durations':m['frame_durations_ms'],'loop':m['loop']};frames=[];contact=Image.new('RGB',(1024,1408),(77,83,94));cd=ImageDraw.Draw(contact);cd.fontmode='1'
 for i in range(8):
  im=Image.new('RGB',(1024,700),(77,83,94));draw=ImageDraw.Draw(im);draw.fontmode='1'
  for j,d in enumerate(D):
   f=Image.open(root/d/'frames'/f'frame_{i:02}.png').convert('RGBA');c=f.crop((64,48,192,208));contact.paste(c,(i*128,j*176+16),c);cd.text((i*128+3,j*176+3),f'{d} / {i:02}',fill='white');up=c.resize((256,320),Image.Resampling.NEAREST);x=(j%4)*256;y=(j//4)*350;im.paste(up,(x,y+20),up);draw.text((x+6,y+4),f'{d} / {action} / {i:02}',fill='white')
  frames.append(im)
 pv=root/'_preview';contact.save(pv/'all_frames.png');frames[4].save(pv/'all_directions_peak.png');frames[0].save(pv/'all_directions.apng',format='PNG',save_all=True,append_images=frames[1:],duration=m['frame_durations_ms'],loop=0,disposal=0,blend=0)
 colors=sorted(set(c for im in frames for _,c in im.getcolors(100000)));pal=Image.new('P',(1,1));flat=[v for c in colors for v in c];pal.putpalette(flat+[0]*(768-len(flat)));gif=[f.quantize(palette=pal,dither=Image.Dither.NONE) for f in frames];gif[0].save(pv/'all_directions.gif',save_all=True,append_images=gif[1:],duration=m['frame_durations_ms'],loop=0,disposal=2,optimize=False)
cfg['breathing_idle']={'path':'../../breathing_idle','durations':[300]*8,'loop':True}
html='''<!doctype html><html lang="de"><meta charset="utf-8"><title>Duskroot – Qualitätskorrektur v3</title>
<style>*{box-sizing:border-box}body{margin:0;background:#303540;color:#f8f8fa;font:12px system-ui}header{height:46px;padding:5px 10px;display:flex;align-items:center;gap:10px}button,select{font:inherit;padding:4px}#stage{display:grid;grid-template-columns:repeat(4,256px);width:1024px;margin:auto}article{position:relative;height:336px;background:#4d535e}article p{height:16px;margin:0;text-align:center}canvas{display:block;image-rendering:pixelated}footer{font-size:11px;text-align:center}#timeline{width:100px}</style>
<header><b>Duskroot · v3</b><label>Animation <select id="action"></select></label><label>Maßstab <select id="scale"><option value="2">2×</option><option value="1">1×</option></select></label><button id="play">Pause</button><button id="step">+1 Frame</button><input aria-label="Frame" id="timeline" type="range" min="0" max="7" value="0"><label><input id="ground" type="checkbox">Untergrund</label><span id="status">Lädt…</span></header><main id="stage"></main><footer>Sprünge und Schläge: einmalige Spielclips, nur zur Prüfung wiederholt. Registrierpunkt [128,192]. Originalgröße oder Nearest Neighbor.</footer>
<script>
const config=CONFIG;const dirs=DIRS;const by=id=>document.getElementById(id);let action='jump',scale=2,paused=false,t0=0,frame=0,cycles=0,last=-1,visits=Array(8).fill(0);const images={},ctx={};
for(const a in config){let opt=document.createElement('option');opt.value=a;opt.textContent=a;by('action').append(opt)}
for(const d of dirs){let art=document.createElement('article');let title=document.createElement('p');title.textContent=d;art.append(title);let cv=document.createElement('canvas');cv.width=256;cv.height=320;art.append(cv);by('stage').append(art);ctx[d]=cv.getContext('2d')}
const load=src=>new Promise((res,rej)=>{let im=new Image();im.onload=()=>res(im);im.onerror=()=>rej(src);im.src=src});
async function prepare(a){if(!images[a]){images[a]={};await Promise.all(dirs.map(async d=>images[a][d]=await Promise.all(Array.from({length:8},(_,i)=>load(`${config[a].path}/${d}/frames/frame_${String(i).padStart(2,'0')}.png`)))))}t0=performance.now();last=-1;frame=0;visits=Array(8).fill(0);draw();document.body.dataset.loaded=64}
function draw(){for(const d of dirs){const c=ctx[d],im=images[action]?.[d]?.[frame];if(!im)continue;c.imageSmoothingEnabled=false;c.clearRect(0,0,c.canvas.width,c.canvas.height);if(by('ground').checked&&['walk','sprint'].includes(action)){let speed=action==='walk'?28:52;let shift=(cycles+frame/8)*speed;let v=dirs.indexOf(d);let vec=[[0,.55],[-.707,.389],[-1,0],[-.707,-.389],[0,-.55],[.707,-.389],[1,0],[.707,.389]][v];c.strokeStyle='#656d7b';c.lineWidth=1;for(let n=-8;n<12;n++){let y=144*scale+((n*12-shift*vec[1])%32)*scale;c.beginPath();c.moveTo(0,y);c.lineTo(128*scale,y);c.stroke()}for(let n=-8;n<12;n++){let x=((n*16-shift*vec[0])%144)*scale;c.beginPath();c.moveTo(x,138*scale);c.lineTo(x,160*scale);c.stroke()}}c.drawImage(im,64,48,128,160,0,0,128*scale,160*scale)}by('timeline').value=frame;by('status').textContent=`${frame.toString().padStart(2,'0')} · ${cycles} Durchläufe · ${paused?'Pause':'läuft'}`;Object.assign(document.body.dataset,{action,frame,cycles,scale,visits:JSON.stringify(visits)})}
function tick(now){if(!paused&&images[action]?.[dirs[7]]){const ds=config[action].durations,total=ds.reduce((a,b)=>a+b,0),e=now-t0;cycles=Math.floor(e/total);let t=e%total,i=0;while(i<7&&t>=ds[i]){t-=ds[i];i++}frame=i;if(last!==i){visits[i]++;last=i;draw()}}requestAnimationFrame(tick)}
by('action').onchange=async e=>{action=e.target.value;paused=true;await prepare(action);paused=false;by('play').textContent='Pause'};
by('scale').onchange=e=>{scale=+e.target.value;by('stage').style.gridTemplateColumns=`repeat(${scale===2?4:8},${128*scale}px)`;for(const c of Object.values(ctx)){c.canvas.width=128*scale;c.canvas.height=160*scale;c.canvas.parentElement.style.height=(160*scale+16)+'px'}draw()};
by('play').onclick=()=>{paused=!paused;by('play').textContent=paused?'Abspielen':'Pause';if(!paused)t0=performance.now()-config[action].durations.slice(0,frame).reduce((a,b)=>a+b,0);draw()};by('step').onclick=()=>{paused=true;by('play').textContent='Abspielen';frame=(frame+1)%8;draw()};by('timeline').oninput=e=>{paused=true;frame=+e.target.value;by('play').textContent='Abspielen';draw()};by('ground').onchange=draw;
prepare(action).then(()=>requestAnimationFrame(tick));
</script></html>'''.replace('CONFIG',json.dumps(cfg)).replace('DIRS',json.dumps(D))
(A/'motion_review.html').write_text(html)
print('Preview matrices, synchronized animations and interactive review exported.')
