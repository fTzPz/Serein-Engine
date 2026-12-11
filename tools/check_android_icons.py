"""Check APK launcher resources after Android's resource name optimization."""
import io
import re
import zipfile
from PIL import Image
from record_build_inputs import ROOT


def visible_pixels(image):
    pixels=bytearray(image.convert('RGBA').tobytes())
    for offset in range(0,len(pixels),4):
        if pixels[offset+3]==0:pixels[offset:offset+3]=b'\0\0\0'
    return bytes(pixels)


def check(apk,badging):
    source=Image.open(ROOT/'art/icons/iconOG.png').convert('RGBA')
    checks=[]
    with zipfile.ZipFile(apk) as package:
        for line in badging:
            match=re.fullmatch(r"application-icon-([0-9]+):'([^']+)'",line)
            if not match:continue
            density=int(match[1]);name=match[2]
            icon=Image.open(io.BytesIO(package.read(name))).convert('RGBA')
            expected_size=round(48*density/160)
            if icon.size!=(expected_size,expected_size):raise RuntimeError('Wrong launcher icon size: '+name)
            expected=source.resize(icon.size,Image.Resampling.LANCZOS)
            # AAPT may clear RGB values in fully transparent pixels.
            if visible_pixels(icon)!=visible_pixels(expected):raise RuntimeError('APK icon differs visibly from source: '+name)
            checks.append({'density':density,'resource':name,'size':list(icon.size),
                           'source_visible_pixels_and_alpha_match':True})
    if {x['density'] for x in checks}!={120,160,240,320,480,640}:
        raise RuntimeError('Incomplete launcher icon density set')
    return checks
