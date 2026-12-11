#!/usr/bin/env python3
"""Apply the first-declared current asset to duplicate runtime destinations.

The prior P-Slice-only hash list describes historical UI files. This stage uses
current Plus UI sources and the retained song/stage assets in Project.xml order.
"""
from pathlib import Path
import hashlib,json,shutil,sys
ROOT=Path(__file__).resolve().parents[1]
def sha(p):
 h=hashlib.sha256()
 with p.open('rb') as f:
  for b in iter(lambda:f.read(1024*1024),b''):h.update(b)
 return h.hexdigest()
def stage(destination,platform):
 folders=[(name,name) for name in ['assets/data','assets/images','assets/sounds','assets/music','assets/languages','assets/shaders','assets/fonts','assets/shared','assets/embed','assets/videos','assets/songs']]+[('assets/week_assets','assets'),('assets/secrets','assets/shared'),('assets/translations','assets'),('assets/atsc_shared','assets/shared'),('assets/base_game','assets')]
 selected={}
 for source,prefix in folders:
  for p in sorted((ROOT/source).rglob('*')):
   if not p.is_file() or p.suffix.lower()=='.mp3':continue
   rel=p.relative_to(ROOT/source).as_posix()
   if platform=='android' and source=='assets/videos' and rel.startswith('commercials/'):continue
   selected.setdefault(prefix+'/'+rel,p)
 restored=0;records={}
 for relative,source in selected.items():
  digest=sha(source);target=destination/relative
  if not target.exists() or source.stat().st_size!=target.stat().st_size or sha(target)!=digest:
   target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source,target);restored+=1
  if sha(target)!=digest:raise RuntimeError('Runtime asset differs: '+relative)
  records[relative]={'source':source.relative_to(ROOT).as_posix(),'sha256':digest,'bytes':source.stat().st_size}
 report={'platform':platform,'status':'passed','destinations':len(records),'restored_files':restored,'selection':'Current Project.xml order; first declaration wins','files':records}
 (ROOT/'validation'/('current-assets-'+platform+'.json')).write_text(json.dumps(report,indent=2)+'\n')
 print(json.dumps({k:v for k,v in report.items() if k!='files'}))
if __name__=='__main__':stage(Path(sys.argv[1]).resolve(),sys.argv[2])
