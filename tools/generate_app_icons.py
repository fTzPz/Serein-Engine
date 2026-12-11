#!/usr/bin/env python3
"""Convert the generated Serein artwork into launcher PNG and Windows ICO sizes."""
from pathlib import Path
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'art/serein/icon-source.png'
OUTPUT = ROOT / 'art/icons'


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    artwork = Image.open(SOURCE).convert('RGBA')
    # Keep a launcher-mask safe margin without altering the generated artwork.
    fitted = ImageOps.contain(artwork, (800, 800), Image.Resampling.LANCZOS)
    master = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
    master.alpha_composite(fitted, ((1024 - fitted.width) // 2, (1024 - fitted.height) // 2))
    master.save(OUTPUT / 'iconOG.png')
    for size in (16, 32, 64, 512):
        master.resize((size, size), Image.Resampling.LANCZOS).save(OUTPUT / f'icon{size}.png')
    sizes = [(n, n) for n in (16, 24, 32, 48, 64, 128, 256)]
    master.save(ROOT / 'art/serein/icon.ico', format='ICO', sizes=sizes)
    print('Created five launcher PNGs and a seven-size Windows ICO.')


if __name__ == '__main__':
    main()
