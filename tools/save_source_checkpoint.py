#!/usr/bin/env python3
from pathlib import Path
import zipfile,sys,os
root=Path(__file__).resolve().parents[1];out=Path(sys.argv[1]);temp=out.with_suffix('.partial')
with zipfile.ZipFile(temp,'w',zipfile.ZIP_DEFLATED,compresslevel=2) as z:
 for folder in ['source','tools','vendor','art','licenses','docs','setup','validation']:
  for p in sorted((root/folder).rglob('*')):
   if p.is_file() and not any(n in p.parts for n in ['.git','__pycache__']):z.write(p,'Source/'+p.relative_to(root).as_posix())
 for p in sorted(root.iterdir()):
  if p.is_file():z.write(p,'Source/'+p.name)
 for name in ['env20.sh','bootstrap21.py','finish21.py']:
  p=root.parent/'Recovery'/name
  if p.exists():z.write(p,'Recovery/'+name)
os.replace(temp,out);print(out.stat().st_size)
