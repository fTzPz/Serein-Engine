#!/usr/bin/env python3
"""Run Collection's unmodified Shadow class against real Flixel matrices and draw hooks."""
from pathlib import Path
import sys, tempfile, shutil, subprocess
ROOT=Path(__file__).resolve().parents[1]
CODE=r'''
import flixel.FlxG;
import flixel.FlxGame;
import flixel.FlxCamera;
import flixel.graphics.frames.FlxFrame;
import flixel.math.FlxMatrix;
import openfl.display.BitmapData;
import openfl.geom.ColorTransform;
import openfl.display.BlendMode;
import flixel.graphics.tile.FlxGraphicsShader;
import backend.codename.CodenameSkewedSprite;
import backend.codename.CodenameSpriteTools;
import flixel.graphics.frames.FlxAtlasFrames;
class RecordingCamera extends FlxCamera {
 public var count=0;
 public function new() super(0,0,4096,4096,1);
 override public function drawPixels(?frame:FlxFrame,?pixels:BitmapData,matrix:FlxMatrix,?transform:ColorTransform,?blend:BlendMode,?smoothing:Bool=false,?shader:FlxGraphicsShader):Void {count++;}
}
@:access(flixel.FlxG)
class ShadowHookTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function main():Void {
  FlxG.game=Type.createEmptyInstance(FlxGame);@:bypassAccessor FlxG.updateFramerate=60;
  FlxG.width=1280;FlxG.height=720;FlxG.renderBlit=false;FlxG.renderTile=true;FlxG.scaleMode.scale.set(1,1);
  var camera=new RecordingCamera();
  var sprite=new CodenameSkewedSprite(100,200);sprite.loadGraphic(new BitmapData(8,4,true,0xFFFFFFFF),true,4,4);
  sprite.cameras=[camera];sprite.offset.set(7,9);sprite.frameOffset.set(2,3);sprite.alpha=0.8;
  var parser=new hscript.Parser();parser.allowTypes=true;parser.allowMetadata=true;
  var interp=new hscript.Interp();
  var point=Type.resolveClass("flixel.math.FlxPoint_HSC");
  check(point!=null,"native FlxPoint scripting class retained");
  interp.variables.set("FlxPoint",point);interp.variables.set("FlxColor",{});
  interp.variables.set("FlxSkewedSprite",CodenameSkewedSprite);interp.variables.set("FlxMatrix",FlxMatrix);
  interp.variables.set("target",sprite);
  interp.execute(parser.parseString(sys.io.File.getContent(Sys.args()[0])));
  interp.expr(parser.parseString("var shadow = new Shadow(target);"));
  check(sprite.onDraw!=null,"original Shadow constructor installs native draw hook");
  camera.count=0;sprite.draw();
  check(camera.count==2,"unmodified Shadow draws shadow and character once each");
  check(sprite.x==100 && sprite.y==200 && sprite.offset.x==7 && sprite.offset.y==9 && sprite.frameOffset.x==2 && sprite.frameOffset.y==3,"Shadow restores position and independent offsets");
  check(Math.abs(sprite.alpha-0.8)<0.00001,"Shadow restores opacity");
  check(!sprite.forceIsOnScreen,"Shadow restores culling state");
  sprite.draw();check(camera.count==4,"hook is reusable on the following frame");
  sprite.onDraw=null;camera.count=0;sprite.draw();check(camera.count==1,"ordinary sprites keep one draw call");
  var solid=new flixel.FlxSprite();
  var make=CodenameSpriteTools.method(solid,"makeSolid");
  make(120,80,0xFFFF0000);
  check(solid.width==120 && solid.height==80,"Collection's plain FlxSprite makeSolid call creates its requested bounds");
  check(solid.graphic.bitmap.getPixel32(0,0)==0xFFFF0000,"makeSolid keeps its requested color");
  check(solid.graphic.bitmap.width==1 && solid.graphic.bitmap.height==1,"makeSolid uses Codename's single-pixel scaled bitmap");
  var xml=Xml.parse('<TextureAtlas><SubTexture name="intro0000" x="0" y="0" width="4" height="4"/><SubTexture name="intro0001" x="4" y="0" width="4" height="4"/></TextureAtlas>');
  sprite.frames=FlxAtlasFrames.fromSparrow(new BitmapData(8,4,true,0xFFFFFFFF),xml);
  CodenameSpriteTools.method(sprite,"addAnim")("intro","intro",24,true);
  check(sprite.animation.exists("intro") && sprite.animation.getByName("intro").frames.length==2,"Collection addAnim resolves actual Sparrow frames");
  CodenameSpriteTools.method(sprite,"playAnim")("intro",true);
  check(sprite.animation.curAnim.name=="intro" && sprite.animation.curAnim.looped,"sprite animation helper starts the loaded looping animation");
  Sys.println("PASS: "+count+" actual Collection Shadow/native draw checks");
 }
}
'''
with tempfile.TemporaryDirectory(prefix="codename-shadow-") as d:
 dest=Path(d);sub=dest/"backend/codename";sub.mkdir(parents=True)
 shutil.copy2(ROOT/"source/backend/codename/CodenameSkewedSprite.hx",sub)
 shutil.copy2(ROOT/"source/backend/codename/CodenameSpriteTools.hx",sub)
 (dest/"ShadowHookTests.hx").write_text(CODE)
 subprocess.run(["haxe","-lib","lime","-lib","openfl","-lib","flixel","-lib","flixel-addons","-cp",str(ROOT/"vendor/hscript-improved"),"-cp",str(dest),"-D","HSCRIPT_ABSTRACT_SUPPORT","--macro","hscript.macros.AbstractHandler.init()","--run","ShadowHookTests",*sys.argv[1:]],cwd=ROOT,check=True)

