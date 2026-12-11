#!/usr/bin/env python3
"""Reproducible original J-slice vector art, rasterised for native OpenFL."""
from pathlib import Path
import argparse
import cairosvg
from PIL import Image

parser = argparse.ArgumentParser()
parser.add_argument('source', type=Path)
args = parser.parse_args()
art = args.source / 'art/jslice'
out = args.source / 'assets/shared/images/jslice'
art.mkdir(parents=True, exist_ok=True)
out.mkdir(parents=True, exist_ok=True)

def svg(name, body, width=1280, height=720):
    data = f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">{body}</svg>'
    (art / f'{name}.svg').write_text(data)
    cairosvg.svg2png(bytestring=data.encode(), write_to=str(out / f'{name}.png'))

svg('menu-bg', '''
<defs><linearGradient id="ink" x2="1" y2="1"><stop stop-color="#17151e"/><stop offset="1" stop-color="#090b10"/></linearGradient>
<linearGradient id="red" x2="0" y2="1"><stop stop-color="#ca2540"/><stop offset="1" stop-color="#510e24"/></linearGradient>
<pattern id="dots" width="14" height="14" patternUnits="userSpaceOnUse"><circle cx="1" cy="1" r="1" fill="#f7e9db" opacity=".07"/></pattern></defs>
<path fill="url(#ink)" d="M0 0H1280V720H0z"/>
<path fill="url(#red)" d="M1025 0H1280V720H660z"/>
<path fill="#100e16" d="M1220 0H1280V720H858z" opacity=".52"/>
<path d="M1003 0L640 720M1011 0L648 720" stroke="#fa425d" stroke-width="2" opacity=".48"/>
<path fill="url(#dots)" d="M0 0H1280V720H0z"/>
<path d="M0 104H657L709 52H1280M0 632H690L741 683H1280" fill="none" stroke="#efe3d5" stroke-width="1" opacity=".12"/>
<g fill="#ee3654"><path d="M52 39h39l-9 9H43z"/><path d="M97 39h17l-9 9H88z"/><path d="M119 39h9l-9 9h-9z"/></g>
<g stroke="#fff0df" stroke-width="2" opacity=".18"><path d="M1244 34h12m-6-6v12M1244 686h12m-6-6v12M24 686h12m-6-6v12"/></g>
''')

svg('emblem', '''
<defs><linearGradient id="plate" x2="0" y2="1"><stop stop-color="#25212b"/><stop offset="1" stop-color="#0c0e14"/></linearGradient></defs>
<path d="M121 32H416L480 96V391L391 480H96L32 416V121z" fill="#080a10" stroke="#ec3151" stroke-width="8"/>
<path d="M129 48H409L464 104V384L384 464H103L48 409V129z" fill="url(#plate)" stroke="#56313d" stroke-width="2"/>
<path d="M153 115H372L341 175H302V309L241 374H145L105 334L133 279L175 316H211L237 287V175H122z" fill="#f6ecdc"/>
<path d="M70 334L405 133L445 175L91 386z" fill="#100e16"/>
<path d="M68 333L407 130L425 149L78 354z" fill="#f13653"/>
<path d="M117 431H200l-10 10h-83z" fill="#ef3654"/>
<path d="M311 74h83l10 10h-83z" fill="#f8eddc" opacity=".5"/>
''', 512, 512)

# Complementary opaque curtains fill the screen at y=0. Their seam is a cut,
# not a flame silhouette; there is no painted percentage pretending to load.
svg('transition-top', '''
<path d="M0 0H1280V351L1090 365L870 345L620 365L390 348L170 369L0 353z" fill="#121119"/>
<path d="M0 351L170 367L390 346L620 363L870 343L1090 363L1280 349" fill="none" stroke="#ed3151" stroke-width="6"/>
<path d="M1100 0H1280V235L1010 352H865z" fill="#4d1426"/>
<path d="M1135 0L940 342" stroke="#a5233f" stroke-width="2"/>
<path d="M0 88H420L468 40H702" fill="none" stroke="#f0e4d4" opacity=".11"/>
''')
svg('transition-bottom', '''
<path d="M0 351L170 367L390 346L620 363L870 343L1090 363L1280 349V720H0z" fill="#121119"/>
<path d="M0 355L170 371L390 350L620 367L870 347L1090 367L1280 353" fill="none" stroke="#ed3151" stroke-width="6"/>
<path d="M0 483L250 361L410 349L212 720H0z" fill="#3f1322"/>
<path d="M0 655H808L860 603H1280" fill="none" stroke="#f0e4d4" opacity=".12"/>
''')

icon = Image.open(out / 'emblem.png')
icon.save(art / 'icon.ico', sizes=[(16,16),(32,32),(48,48),(64,64),(128,128),(256,256)])
icon.save(art / 'icon.png')
project_icons = args.source / 'art/icons'
project_icons.mkdir(parents=True, exist_ok=True)
for size in [16,32,64,512]:
    icon.resize((size,size), Image.Resampling.LANCZOS).save(project_icons / f'icon{size}.png')
icon.save(project_icons / 'iconOG.png')
print('J-slice original vector and PNG assets:', out)
