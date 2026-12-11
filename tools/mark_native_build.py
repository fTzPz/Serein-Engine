#!/usr/bin/env python3
from datetime import datetime,timezone
import hashlib,json,sys,xml.etree.ElementTree as ET
from record_build_inputs import ROOT,source_inputs
name=sys.argv[1]
p=ROOT/({'windows':'export/release/windows/obj/ApplicationMain.exe','android-armv7':'export/release/android/obj-v7/libApplicationMain-v7.so','android-arm64':'export/release/android/obj/libApplicationMain-64.so'}[name])
record_path=ROOT/'validation'/('jslice-build-inputs-'+name+'.json')
record=json.loads(record_path.read_text())
if record['sha256']!=source_inputs()['sha256']:raise RuntimeError('Source changed during native compilation')
if not p.is_file():raise FileNotFoundError(p)
started=record.get('recorded_at_ns',record_path.stat().st_mtime_ns)
if p.stat().st_mtime_ns<started:
 previous=ROOT/'validation'/('jslice-'+name+'-success.json')
 old=json.loads(previous.read_text()) if previous.exists() else {}
 if old.get('source_sha256')!=record['sha256'] or old.get('output_sha256')!=hashlib.sha256(p.read_bytes()).hexdigest():
  raise RuntimeError('Native output predates this source generation; refusing stale cached binary: '+name)
project=ET.parse(ROOT/'Project.xml').getroot()
out={'target':name,'version':project.find('app').attrib['version'],'build':int(project.find('meta').attrib['build-number']),'native_compile_and_link':'passed','source_sha256':record['sha256'],'output_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'bytes':p.stat().st_size,'completed_at':datetime.now(timezone.utc).isoformat()}
(ROOT/'validation'/('jslice-'+name+'-success.json')).write_text(json.dumps(out,indent=2)+'\n');print(json.dumps(out),flush=True)
