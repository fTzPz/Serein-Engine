#!/usr/bin/env python3
"""Verify binary magic, freshness and package all runtime files. Never fake EXE/APK."""
from pathlib import Path
import argparse,hashlib,json,zipfile,struct

def sha256(p):
    h=hashlib.sha256()
    with p.open('rb') as fp:
     for chunk in iter(lambda:fp.read(4*1024*1024),b''):h.update(chunk)
    return h.hexdigest()

def main():
 ap=argparse.ArgumentParser()
 ap.add_argument('--target',choices=('windows','android'),required=True)
 args=ap.parse_args()
 base=Path(__file__).resolve().parents[1]
 mark=base/'.serein-build-start'
 if not mark.is_file(): raise SystemExit('Missing build-start marker; refusing stale EXE/APK')
 candidates=list((base/'export').rglob('SereinEngine.exe' if args.target=='windows' else '*.apk')) if (base/'export').is_dir() else []
 valid=[f for f in candidates if f.stat().st_size>32768 and f.stat().st_mtime>=mark.stat().st_mtime - 2]
 if len(valid)!=1:raise SystemExit('Expected exactly one fresh compiled target; found '+str([(x.name,x.stat().st_size) for x in valid]))
 binary=valid[0]
 if args.target=='windows':
  with binary.open('rb') as fp:
   head=fp.read(0x1000)
  if len(head)<0x80 or head[:2]!=b'MZ':raise SystemExit('Windows binary missing MZ header')
  offset=struct.unpack_from('<I',head,0x3c)[0]
  if offset+4>len(head) or head[offset:offset+4]!=b'PE\x00\x00':raise SystemExit('Windows binary missing PE signature')
  release=base/'dist/SereinEngine-Windows.zip'
  files=[f for f in binary.parent.rglob('*') if f.is_file()]
  if len(files)<2:print('WARNING: Windows runtime has no additional files; may be missing DLL/assets')
  release.parent.mkdir(parents=True,exist_ok=True)
  with zipfile.ZipFile(release,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=5) as output:
   for f in files:output.write(f,f.relative_to(binary.parent))
 else:
  with zipfile.ZipFile(binary,'r') as apkin:
   names=set(apkin.namelist())
   if apkin.testzip() is not None or 'AndroidManifest.xml' not in names or not any(x.startswith('classes') and x.endswith('.dex') for x in names):
    raise SystemExit('APK missing AndroidManifest.xml or classes.dex, or invalid ZIP')
  release=base/'dist/SereinEngine-Android-UNTESTED.apk'
  release.parent.mkdir(parents=True,exist_ok=True)
  import shutil
  shutil.copy2(binary,release)
 meta={'target':args.target,'compiled_binary':str(binary),'compiled_binary_size':binary.stat().st_size,
       'binary_sha256':sha256(binary),'package':str(release),'package_sha256':sha256(release),
       'runtime_tested':False,'audio_assets_complete':False}
 (base/('dist/SereinEngine-'+args.target+'-build-report.json')).write_text(json.dumps(meta,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
 print(json.dumps(meta,ensure_ascii=False,indent=2))
if __name__=='__main__':main()
