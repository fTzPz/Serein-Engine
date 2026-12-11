#!/usr/bin/env python3
"""Read supplied resource files and check their format and container integrity.

Validation dependencies: Pillow, mutagen, fonttools, ffprobe and LuaJIT. This
does not validate shaders on a GPU or execute arbitrary HScript/Lua gameplay.
"""
import argparse
from collections import Counter
import json
from pathlib import Path
import subprocess
import tempfile
import zipfile
import wave

from PIL import Image
from fontTools.ttLib import TTFont
from mutagen.oggvorbis import OggVorbis


def verify(roots, luajit):
    errors = []
    counts = Counter()
    inventory = Counter()
    with tempfile.TemporaryDirectory(prefix='psych-resource-verify-') as temporary:
        temp = Path(temporary)
        # Use the engine's parser. Original FNF atlases contain literal & and <
        # in attributes and are accepted by Haxe Xml, unlike strict XML tools.
        xml_files = [str(p) for root in roots for p in root.rglob('*.xml') if p.is_file()]
        (temp/'xml-files.json').write_text(json.dumps(xml_files))
        (temp/'XmlAssetHealth.hx').write_text('import sys.io.File;class XmlAssetHealth {static function main(){var files:Array<String>=haxe.Json.parse(File.getContent(Sys.args()[0]));var errors:Array<Dynamic>=[];for(path in files)try Xml.parse(File.getContent(path)) catch(e:Dynamic)errors.push({file:path,error:Std.string(e)});Sys.println(haxe.Json.stringify(errors));}}')
        parsed = subprocess.run(['haxe','-cp',str(temp),'--run','XmlAssetHealth',str(temp/'xml-files.json')],
                                text=True,capture_output=True,check=True)
        xml_errors = {item['file']:item['error'] for item in json.loads(parsed.stdout)}

        def lua_syntax(path):
            # loadfile parses without running mod code and needs no JIT modules.
            subprocess.run([luajit,'-e','local f,e=loadfile(io.read("*l")); assert(f,e)'],
                           input=str(path)+'\n',text=True,capture_output=True,check=True)

        for root in roots:
            for path in sorted(root.rglob('*')):
                if not path.is_file():
                    continue
                extension = path.suffix.lower()
                inventory[extension] += 1
                try:
                    if extension == '.json':
                        json.loads(path.read_text(encoding='utf-8-sig'))
                    elif extension == '.xml':
                        if str(path) in xml_errors:
                            raise ValueError(xml_errors[str(path)])
                    elif extension in ('.png', '.gif'):
                        with Image.open(path) as image:
                            image.verify()
                    elif extension == '.ogg':
                        if path.read_bytes()[:4]==b'RIFF':
                            # Lime detects WAV by its header; this upstream hitsound uses an .ogg name.
                            with wave.open(str(path)) as audio:
                                if audio.getnframes()<=0 or audio.getnchannels()<=0 or audio.getframerate()<=0:raise ValueError('Invalid WAV audio')
                            counts['wav_named_ogg']+=1
                        else:
                            audio=OggVorbis(path)
                            if audio.info.length<=0 or audio.info.channels<=0:raise ValueError('Invalid Ogg audio')
                    elif extension in ('.ttf','.otf'):
                        with TTFont(path) as font:
                            if not font.getBestCmap():
                                raise ValueError('Font has no character mapping')
                    elif extension in ('.mp4', '.webm'):
                        result = subprocess.run(['ffprobe', '-v', 'error', '-show_streams', '-of', 'json', str(path)],
                                                text=True, capture_output=True, check=True)
                        streams = json.loads(result.stdout)['streams']
                        if not any(s.get('codec_type') == 'video' for s in streams):
                            raise ValueError('Video has no video stream')
                    elif extension == '.lua':
                        lua_syntax(path)
                    elif extension == '.zip':
                        with zipfile.ZipFile(path) as archive:
                            damaged = archive.testzip()
                            if damaged:
                                raise ValueError('Damaged archive member: ' + damaged)
                            for member in archive.infolist():
                                if not member.is_dir() and member.filename.lower().endswith('.lua'):
                                    (temp/'script.lua').write_bytes(archive.read(member))
                                    lua_syntax(temp/'script.lua')
                                    counts['archived_lua'] += 1
                    else:
                        continue
                    counts[extension] += 1
                except Exception as error:
                    detail = getattr(error, 'stderr', None) or str(error)
                    errors.append({'file': str(path), 'error': detail.strip()})
    return {'status': 'passed' if not errors else 'failed', 'file_inventory': dict(sorted(inventory.items())),
            'format_checks': dict(sorted(counts.items())), 'errors': errors,
            'scope': 'Resource format/header/container checks; HScript parsing and callbacks are separate tests; no GPU/Windows gameplay'}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('roots', nargs='+', type=Path)
    parser.add_argument('--luajit', default='luajit')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    result = verify([r.resolve() for r in args.roots], args.luajit)
    rendered = json.dumps(result, ensure_ascii=False, indent=2) + '\n'
    if args.output:
        args.output.write_text(rendered)
    print(rendered)
    raise SystemExit(0 if result['status'] == 'passed' else 1)
