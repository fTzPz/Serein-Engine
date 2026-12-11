#!/usr/bin/env python3
"""Check actual OpenFL/Lime PNG decoding, crop and selection pixels under Neko.

Only asset path resolution is doubled. BitmapData and PNG decoding are real.
The GPU-only cache condition is reproduced without a window or GPU context.
"""
from pathlib import Path
import os
import shutil
import struct
import subprocess
import tempfile
import zlib

ROOT = Path(__file__).resolve().parents[1]

def fixture_png(path, pixels):
    def chunk(kind, data):
        return struct.pack('>I', len(data))+kind+data+struct.pack('>I', zlib.crc32(kind+data))
    rows = b''.join(b'\0'+b''.join(bytes(pixel) for pixel in row) for row in pixels)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR', struct.pack('>IIBBBBB', 4, 3, 8, 6, 0, 0, 0))
                     +chunk(b'IDAT', zlib.compress(rows))+chunk(b'IEND', b''))

HARNESS = r'''import openfl.display.BitmapData;
import backend.ui.MainMenuArt;
import backend.Paths;
@:access(openfl.display.BitmapData)
class BitmapTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function main():Void {
  var args=Sys.args();Paths.file=args[0];
  var gpuOnly=new BitmapData(4,3,true,0xFFFFFFFF);gpuOnly.image=null;gpuOnly.readable=true;
  var failed=false;try gpuOnly.getColorBoundsRect(0xFF000000,0,false) catch(e:Dynamic) failed=true;
  check(failed,"original GPU-only bitmap reproduces the reported getColorBoundsRect crash");
  Paths.cached=gpuOnly;
  var sheet=MainMenuArt.storySheet();
  check(sheet.width==4 && sheet.height==1,"transparent border is cropped into two frames");
  check(sheet.image!=null,"sheet retains readable pixels");
  check(sheet.getPixel32(0,0)==0xFF123456 && sheet.getPixel32(1,0)==0xFFABCDEF,"idle frame pixels unchanged");
  check(sheet.getPixel32(2,0)==0xFFEDCBA9 && sheet.getPixel32(3,0)==0xFF543210,"selected frame RGB inverted with alpha preserved");
  check(Paths.cached==gpuOnly && gpuOnly.image==null,"GPU-only sprite cache remains valid and is never read for pixels");
  check(Paths.lastKey=="images/mainmenu106/story-mode.png" && Paths.modsAllowed,"uses normal translated asset and mod path resolution");
  sheet.dispose();sheet=MainMenuArt.storySheet();
  check(sheet.width==4 && sheet.getPixel32(0,0)==0xFF123456,"returning to menu reloads usable pixels");sheet.dispose();
  Paths.file=args[1];sheet=MainMenuArt.storySheet();
  check(sheet.width==8 && sheet.height==3,"transparent custom artwork retains nonzero frame dimensions");sheet.dispose();
  Paths.file=args[2];sheet=MainMenuArt.storySheet();
  check(sheet.width==Std.parseInt(args[3])*2 && sheet.height==Std.parseInt(args[4]),"bundled Story Mode artwork decodes and crops with real OpenFL");
  sheet.dispose();
  Sys.println("PASS: "+count+" actual OpenFL bitmap regression checks");
 }
}'''

if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='psych-mainmenu-bitmap-') as temporary:
        dest = Path(temporary)
        package = dest/'backend/ui'
        package.mkdir(parents=True)
        shutil.copy2(ROOT/'source/backend/ui/MainMenuArt.hx', package/'MainMenuArt.hx')
        (dest/'backend/Language.hx').write_text('package backend;class Language {public static function getFileTranslation(key:String):String return key;}')
        (dest/'backend/Paths.hx').write_text('''package backend;import openfl.display.BitmapData;import openfl.utils.AssetType;
class Paths {public static var file:String;public static var cached:BitmapData;public static var lastKey:String;public static var modsAllowed=false;
public static function getPath(key:String,type:AssetType,parent:String,allowMods:Bool):String {lastKey=key;modsAllowed=allowMods;return file;}
public static function image(key:String):Dynamic throw "Pixel crop must not use the GPU-only image cache";}''')
        (dest/'BitmapTests.hx').write_text(HARNESS)
        pixels = [[(0, 0, 0, 0) for x in range(4)] for y in range(3)]
        fixture_png(dest/'transparent.png', pixels)
        pixels[1][1] = (0x12, 0x34, 0x56, 255)
        pixels[1][2] = (0xAB, 0xCD, 0xEF, 255)
        fixture_png(dest/'art.png', pixels)
        original = ROOT/'assets/shared/images/mainmenu106/story-mode.png'
        width, height = 1810, 711  # Alpha bounds of the preserved shipped artwork.
        subprocess.run(['haxe', '-lib', 'openfl', '-lib', 'lime', '-cp', str(dest), '-D', 'lime_cffi',
                        '-D', 'lime-native', '-main', 'BitmapTests', '-neko', str(dest/'tests.n')], cwd=ROOT, check=True)
        env = os.environ.copy()
        lime = subprocess.check_output(['haxelib', 'path', 'lime'], cwd=ROOT, text=True).splitlines()[0]
        native = Path(lime).parent/'ndll'/('Windows64' if os.name == 'nt' else 'Linux64')
        env['NEKOPATH'] = str(native)+os.pathsep+env.get('NEKOPATH', '')
        subprocess.run(['neko', str(dest/'tests.n'), str(dest/'art.png'), str(dest/'transparent.png'),
            str(original), str(width), str(height)], cwd=ROOT, env=env, check=True)
