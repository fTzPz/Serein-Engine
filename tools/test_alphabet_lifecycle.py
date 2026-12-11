#!/usr/bin/env python3
"""Use production Alphabet and real OpenFL/Flixel to recreate disposed menu glyphs.

Only disk resolution and preferences are doubled; bitmap decoding, atlas parsing,
sprites, frame cleanup and the replacement label use the real libraries.
"""
from pathlib import Path
import os,shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
FILES={'AlphabetProbe.hx': "import objects.Alphabet;import objects.Alphabet.AlphaCharacter;import backend.Paths;\nclass AlphabetProbe {static function main(){\n @:privateAccess flixel.FlxG.bitmap=new flixel.system.frontEnds.BitmapFrontEnd();\n AlphaCharacter.loadAlphabetData();\n var frames=AlphaCharacter.getAlphabetFrames();if(frames.frames.length!=1056) throw 'bundled atlas frame count';\n var first=new Alphabet(0,0,'Graphics Settings',true);var count=0;for(letter in first.letters){if(letter.animation.curAnim==null || letter.frame==null)throw 'missing glyph';count++;}if(count!=16) throw 'settings label glyph count';\n var old=frames.parent;first.destroy();flixel.FlxG.bitmap.remove(old);\n if(old.bitmap!=null && old.bitmap.width>0)throw 'cleanup did not dispose bitmap';\n var second=new Alphabet(0,0,'Gameplay Settings',true);\n for(letter in second.letters){if(letter.frame==null || letter.frame.parent==old || letter.frame.parent.bitmap==null || letter.frame.parent.bitmap.width==0)throw 'stale glyph after cleanup';}\n Sys.println('PASS: real Alphabet reload after Flixel texture cleanup; 1056 frames and both settings labels');\n}}\n", 'import.hx': 'import flixel.FlxG;import flixel.FlxSprite;import flixel.group.FlxSpriteGroup;import flixel.group.FlxGroup.FlxTypedGroup;import flixel.math.FlxPoint;import flixel.math.FlxMath;import backend.Paths;import backend.ClientPrefs;import openfl.utils.AssetType;using StringTools;\n', 'backend/ClientPrefs.hx': 'package backend;class ClientPrefs {public static var data={antialiasing:true};}\n', 'backend/AssetLoader.hx': 'package backend;class AssetLoader {public static function exists(path:String,type:Dynamic):Bool return sys.FileSystem.exists(path);public static function loadText(path:String):String return sys.io.File.getContent(path);}\n', 'backend/Paths.hx': "package backend;\nimport flixel.graphics.FlxGraphic;import flixel.graphics.frames.FlxAtlasFrames;import openfl.display.BitmapData;import openfl.utils.AssetType;\nclass Paths {\n public static var graphic:FlxGraphic;public static var touches=0;\n public static function getPath(key:String,?type:AssetType):String return Sys.args()[0]+'/'+key;\n public static function image(key:String):FlxGraphic {touches++;if(graphic==null || graphic.bitmap==null || graphic.bitmap.width==0) graphic=FlxGraphic.fromBitmapData(BitmapData.fromFile(getPath('images/'+key+'.png')),false,'alphabet-reload-'+touches);graphic.persist=true;graphic.destroyOnNoUse=false;return graphic;}\n public static function getSparrowAtlas(key:String):FlxAtlasFrames return FlxAtlasFrames.fromSparrow(image(key),sys.io.File.getContent(getPath('images/'+key+'.xml')));\n}\n"}
if __name__=='__main__':
 with tempfile.TemporaryDirectory(prefix='jslice-alphabet-') as tmp:
  dest=Path(tmp)
  for name,value in FILES.items():
   path=dest/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(value)
  (dest/'objects').mkdir(exist_ok=True)
  shutil.copy2(ROOT/'source/objects/Alphabet.hx',dest/'objects/Alphabet.hx')
  subprocess.run(['haxe','-lib','openfl','-lib','lime','-lib','flixel','-cp',str(dest),'-D','lime_cffi','-D','lime-native','-main','AlphabetProbe','-neko',str(dest/'probe.n')],cwd=ROOT,check=True)
  env=os.environ.copy()
  lime=Path(subprocess.check_output(['haxelib','path','lime'],cwd=ROOT,text=True).splitlines()[0])
  env['NEKOPATH']=str(lime.parent/'ndll'/('Windows64' if os.name=='nt' else 'Linux64'))+os.pathsep+env.get('NEKOPATH','')
  subprocess.run(['neko',str(dest/'probe.n'),str(ROOT/'assets/shared')],cwd=ROOT,env=env,check=True)
