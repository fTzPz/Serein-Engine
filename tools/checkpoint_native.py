#!/usr/bin/env python3
"""Save stable generated files and compiled objects for resuming interrupted builds."""
from pathlib import Path
import zipfile,time,sys,os,json
from record_build_inputs import ROOT,source_inputs
from dependency_metadata import snapshot
name=sys.argv[1];out=Path(sys.argv[2]);temp=out.with_suffix('.partial');cut=time.time()-12
proof=ROOT/'validation'/('jslice-'+name+'-success.json')
complete=proof.exists() and json.loads(proof.read_text()).get('source_sha256')==source_inputs()['sha256']
if complete:cut=float('inf')
base={'windows':'windows','android-armv7':'android','android-arm64':'android'}[name]
obj='obj-v7' if name=='android-armv7' else 'obj'
folders=[f'export/release/{base}/{obj}',f'export/release/{base}/haxe']
with zipfile.ZipFile(temp,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
 z.writestr('Source/validation/dependency-metadata-'+name+'.json',json.dumps(snapshot(),separators=(',',':')))
 for folder in folders:
  for p in sorted((ROOT/folder).rglob('*')):
   if p.is_file() and p.stat().st_mtime<cut:z.write(p,'Source/'+p.relative_to(ROOT).as_posix())
 for p in (ROOT/'validation').glob('jslice-'+name+'-success.json'):z.write(p,'Source/'+p.relative_to(ROOT).as_posix())
 for p in (ROOT/'validation').glob('jslice-build-inputs-'+name+'.json'):z.write(p,'Source/'+p.relative_to(ROOT).as_posix())
 if name=='android-arm64':
  p=ROOT/'.haxelib/lime/pinned/ndll/Android/liblime-64.so';z.write(p,'Source/.haxelib/lime/pinned/ndll/Android/liblime-64.so')
 z.writestr('checkpoint.json',json.dumps({'target':name,'source_sha256':source_inputs()['sha256'],'checkpoint_time':time.time(),'complete_native_build':complete},indent=2))
os.replace(temp,out);print(json.dumps({'target':name,'bytes':out.stat().st_size,'path':str(out)}))
