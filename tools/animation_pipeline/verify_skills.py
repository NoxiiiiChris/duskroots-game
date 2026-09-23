#!/usr/bin/env python3
"""Check local skill links and exact reference files without scanning unrelated project trees."""
import argparse, hashlib, json, re
from pathlib import Path

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[2]);p.add_argument('--output',required=True,type=Path);a=p.parse_args()
    if a.output.exists():p.error('report exists; choose a new output')
    root=a.root.resolve();failures=[];links=0;hashes=0
    for doc in [*sorted((root/'.agents/skills').glob('*/SKILL.md')),*sorted((root/'docs/animation-pipeline').glob('*.md'))]:
        for link in re.findall(r'\]\(([^)]+)\)',doc.read_text()):
            if re.match(r'^[a-zA-Z][a-zA-Z0-9+.-]*:',link) or link.startswith('#'):continue
            links+=1;target=(doc.parent/link.strip('<>').split('#')[0]).resolve()
            if not target.exists():failures.append({'file':str(doc.relative_to(root)),'missing_link':link})
    registry=json.loads((root/'docs/animation-pipeline/reference-register.json').read_text())
    for entry in registry['entries']:
        for file in [entry,*entry.get('files',[])]:
            target=root/file['path'];hashes+=1
            if not target.is_file() or hashlib.sha256(target.read_bytes()).hexdigest()!=file['sha256']:failures.append({'id':entry['id'],'changed_reference':file['path']})
    report={'status':'FAIL' if failures else 'PASS','links_checked':links,'reference_hashes_checked':hashes,'failures':failures}
    a.output.parent.mkdir(parents=True,exist_ok=True)
    with a.output.open('x') as f:json.dump(report,f,indent=2)
    print(json.dumps(report,indent=2));return bool(failures)
if __name__=='__main__':raise SystemExit(main())
