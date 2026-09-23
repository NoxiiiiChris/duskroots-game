#!/usr/bin/env python3
"""Read-only Codex app-server skills/list probe. No model turn or config edits."""
import argparse, json, selectors, subprocess, time
from pathlib import Path

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--codex',default='codex');ap.add_argument('--output',type=Path,required=True)
    ap.add_argument('cwds',nargs='+',type=Path);a=ap.parse_args()
    if a.output.exists(): ap.error('output exists; select a new report path')
    p=subprocess.Popen([a.codex,'app-server','--stdio'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True,bufsize=1)
    def send(x): p.stdin.write(json.dumps(x)+'\n');p.stdin.flush()
    def receive(id):
        sel=selectors.DefaultSelector();sel.register(p.stdout,selectors.EVENT_READ);deadline=time.monotonic()+25
        try:
            while time.monotonic()<deadline:
                if not sel.select(max(0,deadline-time.monotonic())):break
                line=p.stdout.readline()
                if not line:raise RuntimeError('app-server closed')
                x=json.loads(line)
                if x.get('id')==id:
                    if 'error' in x:raise RuntimeError(str(x['error']))
                    return x['result']
            raise RuntimeError('app-server response timeout')
        finally:sel.close()
    try:
        send({'id':1,'method':'initialize','params':{'clientInfo':{'name':'duskroot-skill-probe','version':'1.0'},'capabilities':{'experimentalApi':True}}});init=receive(1)
        send({'method':'initialized','params':{}})
        send({'id':2,'method':'skills/list','params':{'cwds':[str(x.resolve()) for x in a.cwds],'forceReload':True}});result=receive(2)
        # Persist only this project's skill names, paths and errors; no user-wide inventory.
        records=[]
        for row in result.get('data',[]):
            records.append({'cwd':row.get('cwd'),'skills':[{k:s.get(k) for k in ['name','path','scope','enabled']} for s in row.get('skills',[]) if s.get('name','').startswith('duskroot-')],'errors':[e for e in row.get('errors',[]) if 'Farming' in str(e)]})
        a.output.parent.mkdir(parents=True,exist_ok=True)
        with a.output.open('x') as f:json.dump({'method':'skills/list','cwds':records},f,indent=2)
        print(json.dumps(records,indent=2))
    finally:
        p.terminate()
        try:p.wait(timeout=5)
        except subprocess.TimeoutExpired:p.kill();p.wait()
if __name__=='__main__':main()
