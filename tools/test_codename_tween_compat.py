#!/usr/bin/env python3
"""Execute actual Flixel tween/group behavior with a display-free shader double."""
from pathlib import Path
import shutil, subprocess, tempfile
from test_codename_native_api import FILES as NATIVE
ROOT=Path(__file__).resolve().parents[1]
HARNESS=r'''
import flixel.FlxG;
import flixel.FlxBasic;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxTween.FlxTweenManager;
import backend.codename.CodenameShader;
import backend.codename.CodenameSpriteTools;
class TweenCompatTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function listeners(signal:Dynamic):Int return (cast Reflect.field(signal,'handlers'):Array<Dynamic>).length;
 static function main():Void {
  FlxTween.globalManager=new FlxTweenManager();
  var signal=FlxG.signals.postUpdate,initial=listeners(signal);
  var shader=new CodenameShader();shader.hset('amount',0.0);
  check(shader.hget('data')==shader.data,'HScript data access exposes actual uniform parameters');
  var updates=0,completions=0;
  var tween=CodenameShader.tweenUniforms(shader,{amount:1.0},1.0,{onUpdate:(_)->updates++,onComplete:(_)->completions++});
  check(Std.isOfType(tween,flixel.tweens.misc.VarTween),'uniform adapter returns the real cancellable VarTween');
  FlxTween.globalManager.update(0.5);signal.dispatch();
  check(Math.abs(shader.hget('amount')-0.5)<0.00001,'uniform follows the real tween value after half its duration');
  FlxTween.globalManager.update(0.5);signal.dispatch();
  check(shader.hget('amount')==1.0 && updates>=1 && completions==1,'uniform reaches its endpoint and callbacks retain native behavior: '+shader.hget('amount')+', '+updates+', '+completions);
  check(listeners(signal)==initial,'completed tween removes its publication callback');
  shader.hset('amount',0.0);
  tween=CodenameShader.tweenUniforms(shader,{amount:1.0},1.0);
  FlxTween.globalManager.update(0.25);signal.dispatch();tween.cancel();signal.dispatch();
  check(Math.abs(shader.hget('amount')-0.25)<0.00001 && listeners(signal)==initial,'cancellation keeps the current value and removes its callback');
  var root=new FlxTypedGroup<FlxBasic>(),child=new FlxTypedGroup<FlxBasic>(),object=new FlxBasic();root.add(child);child.add(object);
  check(CodenameSpriteTools.owner(object,root)==child,'Character swap can find an existing nested owner group');
  check(CodenameSpriteTools.owner(new FlxBasic(),root)==null,'uncached characters have no owner group');
  Sys.println('PASS: '+count+' real Flixel shader tween/group checks');
 }
}
'''
with tempfile.TemporaryDirectory(prefix='codename-tween-') as d:
 dest=Path(d)
 for name in ['import.hx','backend/ClientPrefs.hx','shaders/ErrorHandledShader.hx']:
  p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(NATIVE[name])
 for name in ['backend/AssetLoader.hx','backend/codename/CodenameShader.hx','backend/codename/CodenameShaderSource.hx','backend/codename/CodenameSpriteTools.hx','backend/codename/CodenameModAssets.hx','backend/codename/CodenameModLayout.hx','backend/codename/CodenameData.hx','mobile/backend/MobileShader.hx']:
  p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/'source'/name,p)
 (dest/'TweenCompatTests.hx').write_text(HARNESS)
 subprocess.run(['haxe','-lib','lime','-lib','openfl','-lib','flixel','-cp',str(ROOT/'vendor/hscript-improved'),'-cp',str(dest),'-D','HSCRIPT_ALLOWED','--run','TweenCompatTests'],cwd=ROOT,check=True)
