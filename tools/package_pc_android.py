#!/usr/bin/env python3
"""Make one ZIP32/STORED native PC + APK bundle after current-source verification."""
from pathlib import Path
from datetime import datetime,timezone
import hashlib,json,os,sys,zipfile
from record_build_inputs import ROOT,source_inputs

def sha(p):
 with Path(p).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()

def main():
 out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
 report=json.loads((ROOT/'validation/jslice-verification.json').read_text())
 if report['status']!='passed' or report['build_number']!=20003 or report['source_sha256']!=source_inputs()['sha256']:raise RuntimeError('Current native release is not verified')
 pc=ROOT.parent/'PC';apk=ROOT.parent/'Android/JSliceEngine-v2.0.1.apk'
 if sha(pc/'JSliceEngine.exe')!=report['windows']['exe_sha256'] or sha(apk)!=report['android']['apk_sha256']:raise RuntimeError('Native files differ from verified outputs')
 files=[]
 for p in sorted(pc.rglob('*')):
  if p.is_file() and not p.is_symlink():files.append((p,'PC/'+p.relative_to(pc).as_posix()))
 files.append((apk,'Android/JSliceEngine-v2.0.1.apk'))
 source_update=out/'J-slice-v2.0.1-source-update.zip'
 if source_update.exists():
  with zipfile.ZipFile(source_update) as z:
   state=json.loads(z.read('REDESIGN-STATE.json'))
   if state['status']!='native release verified' or state['source_sha256']!=report['source_sha256']:raise RuntimeError('Stale source update')
  files.append((source_update,'Source/J-slice-v2.0.1-source-update.zip'))
 for p in sorted((ROOT/'templates').rglob('*')):
  if p.is_file():files.append((p,'Templates/'+p.relative_to(ROOT/'templates').as_posix()))
 files.extend([(ROOT/'README_JSLICE_RU.md','README_RU.md'),(ROOT/'validation/jslice-verification.json','Verification.json')])
 if len({n for p,n in files})!=len(files):raise RuntimeError('Duplicate archive names')
 checksums=[sha(p)+'  '+name for p,name in files]
 target=out/'J-slice-Engine-v2.0.1-build20003-PC-Android.zip';temp=target.with_suffix('.partial')
 with zipfile.ZipFile(temp,'w',zipfile.ZIP_STORED,allowZip64=False) as z:
  for p,name in files:z.write(p,name)
  # Preserve the native assets/mods template structure even before resources are added.
  for p in sorted((ROOT/'templates').rglob('*')):
   if p.is_dir():z.write(p,'Templates/'+p.relative_to(ROOT/'templates').as_posix()+'/')
  z.writestr('SHA256SUMS.txt','\n'.join(checksums)+'\n')
 with zipfile.ZipFile(temp) as z:
  if z.testzip() is not None:raise RuntimeError('CRC validation failed')
  if any(i.extract_version>20 or i.flag_bits&1 for i in z.infolist()):raise RuntimeError('Unsupported ZIP extensions or encryption')
 os.replace(temp,target)
 result={'version':'2.0.1','build':20003,'created_at':datetime.now(timezone.utc).isoformat(),'source_sha256':report['source_sha256'],
 'archive':target.name,'bytes':target.stat().st_size,'sha256':sha(target),'zip_crc_passed':True,'zip_format':'ZIP32, STORED, no encryption',
 'windows_exe_sha256':report['windows']['exe_sha256'],'android_apk_sha256':report['android']['apk_sha256'],
 'physical_windows_execution_tested':False,'physical_android_execution_tested':False}
 (out/'RELEASE-2.0.1.json').write_text(json.dumps(result,indent=2)+'\n')
 (out/'SHA256SUMS.txt').write_text(result['sha256']+'  '+target.name+'\n')
 print(json.dumps(result,indent=2))
if __name__=='__main__':main()
