#!/usr/bin/env python3
"""Exercise production shadow settings and real Flixel frame/matrix handling.

OpenFL BitmapData, FlxSkewedSprite and the Animate parser are real. Final camera
drawing is recorded; the unused GPU filter renderer is replaced by a fail-fast
double. This does not open the editor or Windows.
"""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
from audit_serein_content import Audit

ROOT = Path(__file__).resolve().parents[1]
HARNESS = r'''import backend.CharacterShadowData as Data;
import objects.CharacterShadow;
import flixel.FlxSprite;
import flixel.FlxG;
import flixel.FlxGame;
import flixel.FlxCamera;
import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.math.FlxMatrix;
import openfl.display.BitmapData;
import openfl.geom.ColorTransform;
import openfl.display.BlendMode;
import flixel.graphics.tile.FlxGraphicsShader;
import flxanimate.PsychFlxAnimate;
import sys.io.File;
class RecordingCamera extends FlxCamera {
 public var count=0;public var lastMatrix:FlxMatrix;public var lastFrame:FlxFrame;public var lastTint:ColorTransform;
 public var fail=false;
 public function new() super(0,0,4096,4096,1);
 override public function drawPixels(?frame:FlxFrame,?pixels:BitmapData,matrix:FlxMatrix,?transform:ColorTransform,?blend:BlendMode,?smoothing:Bool=false,?shader:FlxGraphicsShader):Void {
  if(fail) throw "fixture render failure";
  count++;lastFrame=frame;lastMatrix=new FlxMatrix();lastMatrix.copyFrom(matrix);lastTint=transform;
 }
}
@:access(flixel.FlxG)
@:access(flixel.FlxGame)
@:access(flxanimate.animate.FlxAnim)
class ShadowTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function close(a:Float,b:Float,message:String):Void check(Math.abs(a-b)<0.000001,message);
 static function sameTexture(a:FlxFrame,b:FlxFrame):Bool {
  return a!=null && b!=null && a.parent==b.parent && a.frame.x==b.frame.x && a.frame.y==b.frame.y
   && a.frame.width==b.frame.width && a.frame.height==b.frame.height;
 }
 static function main():Void {
  var old:Dynamic={image:"characters/BOYFRIEND",scale:1};var off=Data.read(old);
  check(!off.enabled,"existing characters do not gain shadows automatically");
  check(off.reflection==false && Data.opacity(off)==0.35,"legacy silhouette defaults remain unchanged");
  var ground=Data.preset("ground"),mirror=Data.preset("mirror");
  check(ground.enabled && !ground.reflection && mirror.enabled && mirror.reflection,"distinct projection presets");
  check(Data.component(null,0,1,0,10)==1 && Data.component([Math.NaN],0,5,-10,10)==5,"invalid script components tolerated");
  check(Data.component([100],0,0,-89,89)==89,"no singular skews");
  var colored=Data.read({shadow:true,shadow_reflection:true,shadow_alpha:0.65});
  check(colored.reflection==true,"reflection mode is opt-in");
  close(Data.opacity(colored),0.65,"custom opacity reads");
  var saved:Dynamic={};Data.write(saved,colored);
  var reopened=Data.read(haxe.Json.parse(haxe.Json.stringify(saved)));
  check(reopened.reflection==true,"reflection mode survives save/reload");
  close(Data.opacity(reopened),0.65,"opacity survives save/reload");
  check(Data.opacity(Data.read({shadow_alpha:2}))==1 && Data.opacity(Data.read({shadow_alpha:-1}))==0,"opacity is bounded");
  close(Data.opacity(Data.read({shadow_alpha:"NaN"})),0.35,"invalid opacity falls back");
  check(!Data.read({shadow_reflection:true}).enabled,"color flag does not enable effects on existing characters");
  check(off.offset[0]==5 && off.offset[1]==240 && off.scale[1]==0.4 && off.skew[0]==50,"new editor controls match photo values");
  off.scale[0]=3;check(Data.defaults().scale[0]==1,"defaults never share mutable arrays");
  var raw:Dynamic={shadow:true,shadow_flip_x:true,shadow_flip_y:true,shadow_offset:[5,240],shadow_scale:[1,0.4],shadow_skew:[50,0]};
  var settings=Data.read(raw);check(settings.enabled && settings.flipX && settings.flipY,"enable and both flips load");
  Data.write(old,settings);var round=Data.read(haxe.Json.parse(haxe.Json.stringify(old)));
  check(round.offset[0]==5 && round.offset[1]==240 && round.scale[1]==0.4 && round.skew[0]==50,"photo settings survive JSON save and reload");
  check(old.image=="characters/BOYFRIEND" && old.scale==1,"shadow save preserves base character fields");
  settings.offset[0]=123;check(old.shadow_offset[0]==5,"saved arrays do not alias live editor settings");
  var invalid=Data.read(haxe.Json.parse('{"shadow_offset":["NaN",99999],"shadow_scale":[-1,"Infinity"],"shadow_skew":[90,-120]}'));
  check(invalid.offset[0]==5 && invalid.offset[1]==9000,"invalid and excessive offset normalization");
  check(invalid.scale[0]==0 && invalid.scale[1]==0.4,"invalid scale normalization");
  check(invalid.skew[0]==89 && invalid.skew[1]==-89,"singular skew angles bounded");
  check(!Data.read(null).enabled && Data.read({shadow_scale:[]}).scale[0]==1,"missing optional settings");
  check(!Data.read({shadow:1}).enabled,"non-boolean enabled value cannot activate a shadow");
  FlxG.game=Type.createEmptyInstance(FlxGame);@:bypassAccessor FlxG.updateFramerate=60;
  FlxG.width=1280;FlxG.height=720;FlxG.renderBlit=false;FlxG.renderTile=true;FlxG.scaleMode.scale.set(1,1);
  var camera=new RecordingCamera();
  var owner=new FlxSprite(100,200).loadGraphic(new BitmapData(8,4,true,0xFFFFFFFF),true,4,4);
  owner.cameras=[camera];owner.scale.set(2,2);owner.alpha=0.8;owner.offset.set(7,9);owner.flipX=true;
  owner.scrollFactor.set(0.9,0.8);owner.antialiasing=true;
  settings=Data.read(raw);var shadow=new CharacterShadow();shadow.syncFrom(owner,settings);
  check(shadow.frame==owner.frame && shadow.frames==owner.frames,"shadow shares the exact current frame and atlas");
  check(shadow.x==105 && shadow.y==440,"shadow offsets are relative to the current character position");
  close(shadow.scale.x,2,"horizontal owner scale");close(shadow.scale.y,0.8,"vertical projection scale");
  check(!shadow.flipX && shadow.flipY,"shadow flips combine with current owner facing");
  check(shadow.skew.x==50 && shadow.skew.y==0,"both skew controls reach the actual skewed sprite");
  close(shadow.alpha,0.28,"shadow opacity follows character opacity");
  check(shadow.color==0xFF000000 && shadow.cameras[0]==camera,"black silhouette uses the same camera");
  check(shadow.origin!=owner.origin && shadow.offset!=owner.offset && shadow.scrollFactor!=owner.scrollFactor,"shadow owns its transform points");
  close(shadow.scrollFactor.x,0.9,"character parallax");
  shadow.draw();check(camera.count==1 && sameTexture(camera.lastFrame,owner.frame),"real Flixel draw sends current texture region to the camera");
  check(camera.lastMatrix.c!=0 && camera.lastMatrix.d<0,"draw matrix contains skew and vertical reflection");
  check(camera.lastTint.redMultiplier==0 && camera.lastTint.greenMultiplier==0 && camera.lastTint.blueMultiplier==0,"silhouette draw zeros RGB channels");
  settings.reflection=true;settings.opacity=0.65;
  owner.color=0xFF80C0FF;shadow.syncFrom(owner,settings);shadow.draw();
  check(shadow.color==owner.color && shadow.frame==owner.frame,"color reflection uses the current tinted frame");
  close(shadow.alpha,0.52,"reflection opacity follows source opacity");
  check(camera.lastTint.redMultiplier>0 && camera.lastTint.greenMultiplier>0 && camera.lastTint.blueMultiplier>0,"reflection keeps nonzero RGB");
  settings.reflection=false;settings.opacity=0.35;owner.color=0xFFFFFFFF;
  shadow.syncFrom(owner,settings);check(shadow.color==0xFF000000,"switching back restores silhouette");
  owner.animation.frameIndex=1;shadow.syncFrom(owner,settings);shadow.draw();
  check(shadow.frame==owner.frame && sameTexture(camera.lastFrame,owner.frames.frames[1]),"frame stepping changes shadow immediately");
  owner.x=250;owner.flipX=false;shadow.syncFrom(owner,settings);
  check(shadow.x==255 && shadow.flipX,"live movement and facing propagate");
  var draws=camera.count;settings.enabled=false;shadow.syncFrom(owner,settings);shadow.draw();
  check(camera.count==draws,"disabling the shadow stops draw calls");
  shadow.destroy();check(owner.graphic.bitmap!=null && owner.frames!=null,"destroying shadow leaves shared owner graphics alive");
  owner.destroy();
  // This Animate asset uses translated stage coordinates. Include its mirrored
  // projection in the recording viewport so culling does not hide draw calls.
  camera.scroll.set(-2048,-2048);
  // The archive keeps obsolete JSON duplicates under base_game, while the
  // texture is in the shared tree selected by Project.xml. Use one resolved
  // production asset set rather than a historical physical directory.
  var animationPath=Sys.args()[0], mapPath=Sys.args()[1], texturePath=Sys.args()[2];
  var atlas=new PsychFlxAnimate(100,200);
  // Neko exposes UTF-8 BOM bytes individually, unlike the Windows C++ string API.
  var map=File.getContent(mapPath);if(map.charCodeAt(0)==239 && map.charCodeAt(1)==187 && map.charCodeAt(2)==191) map=map.substr(3);
  atlas.anim._loadAtlas(haxe.Json.parse(File.getContent(animationPath)));
  // Load the real texture regions through Flixel; flxanimate's file loader uses
  // a C++-specific Dynamic-to-String coercion that is unrelated to drawShadow.
  var texture=Xml.createElement("TextureAtlas");var regions:Array<Dynamic>=haxe.Json.parse(map).ATLAS.SPRITES;
  for(region in regions) {
   var sprite=region.SPRITE, node=Xml.createElement("SubTexture");node.set("name",sprite.name);
   node.set("x",Std.string(sprite.x));node.set("y",Std.string(sprite.y));
   node.set("width",Std.string(sprite.w));node.set("height",Std.string(sprite.h));node.set("rotated",Std.string(sprite.rotated));texture.addChild(node);
  }
  var document=Xml.createDocument();document.addChild(texture);
  var atlasBitmap=BitmapData.fromFile(texturePath);
  check(atlasBitmap!=null && atlasBitmap.width>0 && atlasBitmap.height>0,"selected atlas PNG decodes before drawing");
  atlas.frames=FlxAtlasFrames.fromSparrow(atlasBitmap,document);
  check(atlas.frames!=null && atlas.frames.frames.length==regions.length,"selected spritemap creates every real texture region");
  atlas.cameras=[camera];atlas.alpha=0.8;settings=Data.read(raw);
  atlas.anim.update(0);
  atlas.draw();
  var frame=atlas.anim.curFrame, oldX=atlas.x, oldY=atlas.y;
  var oldWidth=atlas.width, oldHeight=atlas.height, oldFrameWidth=atlas.frameWidth, oldFrameHeight=atlas.frameHeight;
  var oldFilters=atlas.anim.metadata.skipFilters;
  draws=camera.count;atlas.drawShadow(settings);
  check(camera.count>draws,"real Animate atlas emits a projected silhouette");
  check(camera.lastTint.redMultiplier==0 && camera.lastTint.greenMultiplier==0 && camera.lastTint.blueMultiplier==0,"Animate projection draws black texture components");
  close(camera.lastTint.alphaMultiplier,0.28,"Animate projection follows character opacity");
  check(atlas.x==oldX && atlas.y==oldY && atlas.anim.curFrame==frame,"Animate shadow preserves position and animation time");
  check(atlas.width==oldWidth && atlas.height==oldHeight && atlas.frameWidth==oldFrameWidth && atlas.frameHeight==oldFrameHeight,"Animate shadow restores normal bounds");
  check(atlas.anim.metadata.skipFilters==oldFilters,"Animate shadow restores filter state");
  draws=camera.count;atlas.draw();check(camera.count>draws,"normal Animate character still draws after its shadow");
  check(camera.lastTint.redMultiplier!=0 && camera.lastTint.alphaMultiplier>0.28,"normal atlas tint and opacity survive shadow projection");
  settings.reflection=true;settings.opacity=0.65;
  draws=camera.count;atlas.drawShadow(settings);
  check(camera.count>draws,"same live Animate instance draws a color reflection");
  check(camera.lastTint.redMultiplier>0 && camera.lastTint.greenMultiplier>0 && camera.lastTint.blueMultiplier>0,"Animate reflection keeps RGB");
  close(camera.lastTint.alphaMultiplier,0.52,"Animate reflection uses configured opacity");
  check(atlas.x==oldX && atlas.y==oldY && atlas.anim.curFrame==frame,"reflection preserves original animation time");
  settings.reflection=false;settings.opacity=0.35;
  camera.fail=true;var threw=false;try atlas.drawShadow(settings) catch(e:Dynamic) {threw=e=="fixture render failure";}
  camera.fail=false;check(threw,"Animate draw error is propagated");
  check(atlas.x==oldX && atlas.y==oldY && atlas.anim.curFrame==frame && atlas.anim.metadata.skipFilters==oldFilters,"Animate render error also restores character state");
  draws=camera.count;settings.enabled=false;atlas.drawShadow(settings);check(camera.count==draws,"disabled Animate shadow emits no draws");
  // Full Animate destruction depends on GPU/cache state outside this harness.
  // Ordinary shared-frame ownership was checked above; this process now exits.
  camera.destroy();
  Sys.println("PASS: "+count+" production character-shadow data and real Flixel draw checks");
 }
}'''

if __name__ == '__main__':
    audit = Audit(ROOT, 'android')
    audit.project_assets()
    atlas_files = []
    for name in ['Animation.json', 'spritemap1.json', 'spritemap1.png']:
        resolved = audit.resolve('images/characters/picoExplosionDeath/' + name)
        if resolved is None or not (ROOT/resolved).is_file():
            raise RuntimeError('Missing selected character shadow fixture asset: ' + name)
        atlas_files.append(str(ROOT/resolved))
    with tempfile.TemporaryDirectory(prefix='psych-character-shadow-') as temporary:
        dest = Path(temporary)
        for relative in ['backend/CharacterShadowData.hx', 'objects/CharacterShadow.hx', 'flxanimate/PsychFlxAnimate.hx']:
            target = dest/relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT/'source'/relative, target)
        (dest/'ShadowTests.hx').write_text(HARNESS)
        (dest/'import.hx').write_text('import sys.io.File;\nusing StringTools;\n')
        renderer = dest/'flxanimate/display/FlxAnimateFilterRenderer.hx'
        renderer.parent.mkdir(parents=True, exist_ok=True)
        renderer.write_text('''package flxanimate.display;
class FlxAnimateFilterRenderer {
 public function new() {}
 public function graphicstoBitmapData(graphics:Dynamic,?bitmap:Dynamic):openfl.display.BitmapData throw "GPU filter rendering is outside this test";
 public function applyFilter(a:Dynamic,b:Dynamic,c:Dynamic,d:Dynamic,e:Dynamic,f:Dynamic,?g:Dynamic,?h:Dynamic):Void throw "GPU filter rendering is outside this test";
}''')
        # Match C++'s zero-initialized Int field. Neko otherwise starts this
        # upstream field at null and fails inside the untouched duration setter.
        animate = Path(subprocess.check_output(['haxelib', 'path', 'flxanimate'], cwd=ROOT, text=True).splitlines()[0])
        keyframe = dest/'flxanimate/animate/FlxKeyFrame.hx'
        keyframe.parent.mkdir(parents=True, exist_ok=True)
        code = (animate/'flxanimate/animate/FlxKeyFrame.hx').read_text()
        declaration = 'public var duration(default, set):Int;'
        if code.count(declaration) != 1:
            raise RuntimeError('Unexpected pinned FlxKeyFrame duration declaration')
        keyframe.write_text(code.replace(declaration, 'public var duration(default, set):Int = 0;'))
        subprocess.run(['haxe', '-lib', 'flixel', '-lib', 'flixel-addons', '-lib', 'flxanimate', '-lib', 'openfl', '-lib', 'lime',
                        '-cp', str(dest), '-D', 'lime_cffi', '-D', 'lime-native', '-D', 'FLX_MOUSE', '-main', 'ShadowTests',
                        '-neko', str(dest/'tests.n')], cwd=ROOT, check=True)
        env = os.environ.copy()
        lime = subprocess.check_output(['haxelib', 'path', 'lime'], cwd=ROOT, text=True).splitlines()[0]
        native = Path(lime).parent/'ndll'/('Windows64' if os.name == 'nt' else 'Linux64')
        env['NEKOPATH'] = str(native)+os.pathsep+env.get('NEKOPATH', '')
        subprocess.run(['neko', str(dest/'tests.n'), *atlas_files], cwd=ROOT, env=env, check=True)
