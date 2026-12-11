#!/usr/bin/env python3
"""Preserve verified dependency metadata with resumable object caches.

A restored file receives its recorded build-time timestamp only when its bytes
still match SHA256. Changed or missing files keep fresh timestamps and rebuild.
No object or generated source timestamp is manufactured by this helper.
"""
from pathlib import Path
import hashlib,json,os
ROOT=Path(__file__).resolve().parents[1]
EXTENSIONS={'.h','.hpp','.hxx','.inc','.inl','.cpp','.c','.cc','.mm','.m','.xml'}
def snapshot():
 files={}
 for p in (ROOT/'.haxelib').rglob('*'):
  if not p.is_file() or p.suffix.lower() not in EXTENSIONS or '.git' in p.parts:continue
  files[p.relative_to(ROOT).as_posix()]={'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'mtime_ns':p.stat().st_mtime_ns}
 return {'dependency_lock_sha256':hashlib.sha256((ROOT/'tools/dependency-lock.json').read_bytes()).hexdigest(),'files':files}
def restore(path):
 data=json.loads(Path(path).read_text());changed=restored=0
 if data['dependency_lock_sha256']!=hashlib.sha256((ROOT/'tools/dependency-lock.json').read_bytes()).hexdigest():raise RuntimeError('Dependency lock changed; cannot restore cached metadata')
 for key,entry in data['files'].items():
  p=ROOT/key
  if p.is_file() and hashlib.sha256(p.read_bytes()).hexdigest()==entry['sha256']:
   os.utime(p,ns=(p.stat().st_atime_ns,entry['mtime_ns']));restored+=1
  else:changed+=1
 print(json.dumps({'restored_matching_files':restored,'changed_or_missing_files':changed}))
if __name__=='__main__':
 import sys
 restore(sys.argv[1])
