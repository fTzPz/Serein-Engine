#!/usr/bin/env python3
"""Optional regeneration of typographic Erect menu assets (requires Pillow)."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
from convert_erect import GROUPS,ROOT

def label(path,text,size,color,max_width):
    font=ImageFont.truetype(str(ROOT/'assets/fonts/vcr.ttf'),size)
    box=font.getbbox(text,stroke_width=6)
    image=Image.new('RGBA',(box[2]-box[0]+16,box[3]-box[1]+16))
    ImageDraw.Draw(image).text((8-box[0],8-box[1]),text,font=font,fill=color,
                              stroke_width=6,stroke_fill=(0,0,0,255))
    if image.width>max_width:
        image=image.resize((max_width,round(image.height*max_width/image.width)),Image.Resampling.LANCZOS)
    path.parent.mkdir(parents=True,exist_ok=True)
    image.save(path)

if __name__=='__main__':
    images=ROOT/'example_mods/erect/images'
    for filename,title,_ in GROUPS:
        label(images/'storymenu'/(filename+'.png'),title.upper(),56,(255,255,255,255),640)
    label(images/'menudifficulties/erect.png','ERECT',52,(182,126,255,255),200)
    label(images/'menudifficulties/nightmare.png','NIGHTMARE',40,(255,76,102,255),260)
