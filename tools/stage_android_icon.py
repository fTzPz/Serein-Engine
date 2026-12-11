#!/usr/bin/env python3
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1];res=ROOT/'export/release/android/bin/app/src/main/res'
im=Image.open(ROOT/'art/icons/iconOG.png').convert('RGBA')
for density,size in [('ldpi',36),('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
 p=res/('mipmap-'+density)/'ic_launcher.png';p.parent.mkdir(parents=True,exist_ok=True);im.resize((size,size),Image.Resampling.LANCZOS).save(p)
print('Android launcher icon staged at six densities')
