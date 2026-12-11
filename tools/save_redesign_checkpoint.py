from pathlib import Path
import hashlib,json,sys,zipfile
from record_build_inputs import source_inputs
ROOT=Path(__file__).resolve().parents[1]
out=Path('/workspace/scratch/261e635be93d/redesign/J-slice-v2.0.1-redesign-source-WIP.zip')
complete='--complete' in sys.argv
current=source_inputs()['sha256']
if complete:
 report=json.loads((ROOT/'validation/jslice-verification.json').read_text())
 if report['status']!='passed' or report['source_sha256']!=current:raise RuntimeError('Native release verification is not current')
 out=out.with_name('J-slice-v2.0.1-source-update.zip')
out.parent.mkdir(parents=True,exist_ok=True)
files=set()
for name in ['source','tools','art/jslice','assets/shared/images/jslice','templates']:
 files.update(p for p in (ROOT/name).rglob('*') if p.is_file() and '__pycache__' not in p.parts)
for f in ['Project.xml','README_JSLICE_RU.md','assets/shared/music/freakyMenu.ogg','art/icons/icon16.png','art/icons/icon32.png','art/icons/icon64.png','art/icons/icon512.png','art/icons/iconOG.png']:files.add(ROOT/f)
imports=ROOT/'tools/codename-imports.json'
if imports.exists():
 files.update(ROOT/name for name in json.loads(imports.read_text())['files'])
 files.update(p for p in (ROOT/'imports').rglob('*') if p.is_file())
for f in ['jslice-test-results.json','jslice-verification.json','current-assets-windows.json','current-assets-android.json','jslice-hotfix-real-mod.json','alphabet-old-cache-reproduction.log','shucks-hotfix-data.log','shucks-hotfix-parser.log','shucks-hotfix-options.log']:
 p=ROOT/'validation'/f
 if p.exists():files.add(p)
manifest={p.relative_to(ROOT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(files)}
with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
 for p in sorted(files):z.write(p,'Source/'+p.relative_to(ROOT).as_posix())
 z.writestr('REDESIGN-STATE.json',json.dumps({'status':'native release verified' if complete else 'source checkpoint; native release work in progress','version':'2.0.1','build':20003,'source_sha256':current,'base_drive_id':'1_OkIhEQqVcdRQQsyU52PIQcmwtbOJV8G','files':manifest},indent=2))
with zipfile.ZipFile(out) as z:assert z.testzip() is None
print(out,out.stat().st_size)
