#!/usr/bin/env python3
"""Record bounded compatibility checks against unchanged external mod archives."""
from pathlib import Path
from datetime import datetime,timezone
import argparse,hashlib,json,subprocess,sys
from record_build_inputs import ROOT,source_inputs

def main():
 p=argparse.ArgumentParser();p.add_argument('psych_mod',type=Path);p.add_argument('codename_mod',type=Path);p.add_argument('psych_zip',type=Path);p.add_argument('codename_zip',type=Path);a=p.parse_args()
 jobs=[('resources','test_real_mod_files',[a.psych_mod,a.codename_mod]),('imports','test_mod_archive',[a.psych_zip,a.codename_zip]),('scripts','test_codename_platform_and_touch',[a.codename_mod]),('shaders','test_mod_shader_compile',sorted(a.codename_mod.glob('shaders/*.frag')))]
 rows=[]
 for name,script,args in jobs:
  result=subprocess.run([sys.executable,str(ROOT/'tools'/(script+'.py')),*[str(x.resolve()) for x in args]],cwd=ROOT,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
  log=ROOT/'validation'/('jslice-real-'+name+'.log');log.write_text(result.stdout)
  row={'check':name,'exit_code':result.returncode,'status':'passed' if result.returncode==0 else 'failed','log':log.relative_to(ROOT).as_posix(),'summary':[s for s in result.stdout.splitlines() if s.startswith('PASS:')]};rows.append(row);print(json.dumps(row),flush=True)
 report={'source_sha256':source_inputs()['sha256'],'executed_at':datetime.now(timezone.utc).isoformat(),'status':'passed' if all(r['status']=='passed' for r in rows) else 'failed','checks':rows,'archives':[{'name':x.name,'bytes':x.stat().st_size,'sha256':hashlib.file_digest(x.open('rb'),'sha256').hexdigest()} for x in [a.psych_zip,a.codename_zip]],'limits':['Resource and format checks use production resolver/parser/adapter methods with display/audio doubles.','glslang validates shader syntax, not device GPU behavior.','Full mod gameplay and custom-menu callbacks were not executed on physical Windows/Android devices.']}
 (ROOT/'validation/jslice-real-mod-results.json').write_text(json.dumps(report,indent=2)+'\n')
 return report['status']!='passed'
if __name__=='__main__':raise SystemExit(main())
