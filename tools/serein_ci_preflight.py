#!/usr/bin/env python3
"""Serein CI structural preflight: does NOT claim compilation succeeded."""
from pathlib import Path
import argparse, datetime, hashlib, json, xml.etree.ElementTree as ET

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--target',choices=('windows','android'),required=True)
    args=parser.parse_args()
    root=Path(__file__).resolve().parents[1]
    required=['Project.xml','source/Main.hx','tools/dependency-lock.json',
       'Serein_Dual_Platform_Installer/INSTALL_CORE.ps1',
       'vendor/hscript-improved/hscript/Interp.hx',
       'vendor/SScript-7.7.0/src/tea/SScript.hx']
    missing=[name for name in required if not (root/name).is_file()]
    data={ 'target':args.target,'timestamp':datetime.datetime.now(datetime.timezone.utc).isoformat(),
     'complete_gameplay_assets':False,'native_compiled':False,'missing_source_files':missing,
     'source_file_count':sum(1 for f in (root/'source').rglob('*.hx')),
     'warnings':[]}
    project=root/'Project.xml'
    if project.is_file():
      xml=ET.parse(project)
      app=xml.find('app')
      data['app_file']=app.attrib.get('file') if app is not None else None
      if data['app_file']!='SereinEngine': missing.append('Project.xml app file SereinEngine')
      for asset in xml.iter('assets'):
       name=asset.attrib.get('path')
       if name and not (root/name).exists(): data['warnings'].append('Missing asset path: '+name)
    audio=list((root/'assets').rglob('*.ogg')) if (root/'assets').exists() else []
    data['ogg_count']=len(audio)
    if not audio:data['warnings'].append('No original OGG audio: complete FNF game cannot be validated until audio assets are restored')
    if not (root/'mods').is_dir():data['warnings'].append('mods/ not present')
    output=root/('validation/ci-preflight-'+args.target+'.json')
    output.parent.mkdir(parents=True,exist_ok=True)
    output.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(data,ensure_ascii=False,indent=2))
    if missing:raise SystemExit('Preflight failed: missing required source files: '+', '.join(missing))
if __name__=='__main__':main()
