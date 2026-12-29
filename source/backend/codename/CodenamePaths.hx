package backend.codename;

import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flash.media.Sound;
using StringTools;

class CodenamePaths
{
 public static inline var SOUND_EXT:String = 'ogg';
 public static function image(key:String, ?library:String,checkForAtlas:Bool=false,?ext:Dynamic):String {
  var path=CodenameAssetPaths.get('images/'+CodenameData.safePath(key),library,ext,['png','jpg','jpeg','webp']);
  if(FileSystem.exists(path)) return path;
  return Paths.getPath(path,IMAGE,library);
 }
 public static function getFrames(key:String,assetsPath:Bool=false,?library:String,?ext:Dynamic):flixel.graphics.frames.FlxFramesCollection {
  if(!assetsPath && library==null && ext==null) return Paths.getAtlas(key);
  var path=assetsPath ? key : image(key,library,false,ext);
  var base=haxe.io.Path.withoutExtension(path);
  if(CodenameAssets.exists(base+'.xml',TEXT)) return FlxAtlasFrames.fromSparrow(path,CodenameAssets.getText(base+'.xml'));
  if(CodenameAssets.exists(base+'.txt',TEXT)) return FlxAtlasFrames.fromSpriteSheetPacker(path,CodenameAssets.getText(base+'.txt'));
  return flixel.graphics.frames.FlxImageFrame.fromImage(FlxG.bitmap.add(path));
 }
 public static function getSparrowAtlas(key:String,?library:String,?ext:Dynamic):FlxAtlasFrames {
  if(library==null && ext==null) return Paths.getSparrowAtlas(key);
  var path=image(key,library,false,ext);
  return FlxAtlasFrames.fromSparrow(path,CodenameAssets.getText(haxe.io.Path.withoutExtension(path)+'.xml'));
 }
 public static function getPackerAtlas(key:String,?library:String,?ext:Dynamic):FlxAtlasFrames {
  var path=image(key,library,false,ext);
  return FlxAtlasFrames.fromSpriteSheetPacker(path,CodenameAssets.getText(haxe.io.Path.withoutExtension(path)+'.txt'));
 }
 public static function sound(key:String,?library:String,?ext:Dynamic):String return typedPath('sounds/'+key,SOUND,library,ext,['ogg','wav','mp3']);
 public static function soundRandom(key:String,min:Int,max:Int,?library:String):String return sound(key+FlxG.random.int(min,max),library);
 public static function music(key:String,?library:String,?ext:Dynamic):String return typedPath('music/'+key,MUSIC,library,ext,['ogg','wav','mp3']);
 public static function inst(song:String, ?diff:String):String return CodenameCompat.audioPath('Inst');
 public static function voices(song:String, ?suffix:String):String return CodenameCompat.audioPath('Voices',suffix);
 public static function font(key:String):String {
  var native=CodenameModAssets.find('fonts/'+CodenameData.safePath(key));
  return native==null ? Paths.font(key) : getFontName(native);
 }
 public static function getFontName(font:String):String {
  var value=FileSystem.exists(font) ? openfl.text.Font.fromFile(font) : OpenFlAssets.exists(font,FONT) ? OpenFlAssets.getFont(font) : null;
  if(value==null) return font;
  openfl.text.Font.registerFont(value);
  return value.fontName;
 }
 public static function xml(key:String,?library:String):String return typedPath('data/'+key+'.xml',TEXT,library);
 public static function json(key:String,?library:String):String return typedPath('data/'+key+'.json',TEXT,library);
 public static function txt(key:String,?library:String):String return typedPath('data/'+key+'.txt',TEXT,library);
 public static function ini(key:String,?library:String):String return typedPath('data/'+key+'.ini',TEXT,library);
 public static function video(key:String,?extension:Dynamic):String {
  if(FileSystem.exists(key) && !FileSystem.isDirectory(key)) return key;
  key=CodenameData.safePath(key);
  var extensions:Array<String>=extension==null ? ['mp4','webm','mkv','mov'] : Std.isOfType(extension,Array) ? cast extension : [Std.string(extension)];
  extensions=extensions.map(ext->ext.toLowerCase().replace('.',''));
  if(extensions.length==0) extensions=['mp4'];
  var hasExtension=extensions.contains(haxe.io.Path.extension(key).toLowerCase());
  for(ext in extensions) {
   var path='videos/'+key+(hasExtension ? '' : '.'+ext);
   var file=CodenameModAssets.find(path);if(file!=null) return file;
   if(FileSystem.exists('assets/'+path)) return 'assets/'+path;
  }
  return CodenameCompat.active ? CodenameCompat.assetPath('videos/'+key+(hasExtension ? '' : '.'+extensions[0])) : Paths.video(key);
 }
 public static function script(key:String,?library:String,isAssetsPath:Bool=false):String
 {
  var path=CodenameModAssets.script(key);
  return path==null ? CodenameCompat.assetPath(CodenameData.safePath(key)+'.hx') : path;
 }
 public static function fragShader(key:String,?library:String):String return typedPath('shaders/'+key+'.frag',TEXT,library);
 public static function vertShader(key:String,?library:String):String return typedPath('shaders/'+key+'.vert',TEXT,library);
 public static function ndll(key:String):String return CodenameCompat.assetPath('ndlls/'+CodenameData.safePath(key)+'.ndll');
 public static function pack(key:String):String return script('data/'+key+'.pack');
 public static function getPath(key:String,?library:String,?ext:Dynamic):String return typedPath(key,null,library,ext);
 public static function file(key:String,?library:String):String return getPath(key,library);
 public static function getAssetsRoot():String return CodenameCompat.activeRoot==null ? 'assets' : CodenameModLayout.assetRoot(CodenameCompat.activeRoot);
 static function typedPath(key:String,type:AssetType,?library:String,?ext:Dynamic,?defaults:Array<String>):String {
  var path=CodenameAssetPaths.get(key,library,ext,defaults);
  return FileSystem.exists(path) ? path : Paths.getPath(path,type,library);
 }
}

class CodenameAssets
{
 static function resolve(path:String):String
 {
  if(CodenameCompat.active && !CodenameModAssets.owns(path))
   try {var file=CodenameModAssets.find(path);if(file!=null) return file;} catch(error:Dynamic) {}
  return path;
 }
 public static function getText(path:String):String {path=resolve(path);return FileSystem.exists(path) ? File.getContent(path) : OpenFlAssets.getText(path);}
 public static function getPath(path:String,?unused:Dynamic):String {
  path=resolve(path);return FileSystem.exists(path) ? FileSystem.fullPath(path) : OpenFlAssets.getPath(path);
 }
 public static function exists(path:String, ?type:AssetType):Bool {path=resolve(path);return FileSystem.exists(path) || OpenFlAssets.exists(path,type);}
 public static function getSound(path:Dynamic):Sound {
  if(Std.isOfType(path,Sound)) return cast path;
  var file=resolve(Std.string(path));return FileSystem.exists(file) ? Sound.fromFile(file) : OpenFlAssets.getSound(file);
 }
 public static function getMusic(path:Dynamic):Sound {
  if(Std.isOfType(path,Sound)) return cast path;
  var file=resolve(Std.string(path));
  #if (lime_vorbis && !lime_miniaudio)
  if(FileSystem.exists(file) && haxe.io.Path.extension(file).toLowerCase()=='ogg') {
   var vorbis=lime.media.vorbis.VorbisFile.fromFile(file);
   if(vorbis!=null) return Sound.fromAudioBuffer(lime.media.AudioBuffer.fromVorbisFile(vorbis));
  }
  #end
  return FileSystem.exists(file) ? Sound.fromFile(file) : OpenFlAssets.getMusic(file);
 }
 public static function getBytes(path:Dynamic):openfl.utils.ByteArray {
  if(Std.isOfType(path,FlxGraphic)) return cast(path,FlxGraphic).bitmap.encode(cast(path,FlxGraphic).bitmap.rect,new openfl.display.PNGEncoderOptions());
  var file=resolve(Std.string(path));
  return FileSystem.exists(file) ? openfl.utils.ByteArray.fromBytes(File.getBytes(file)) : OpenFlAssets.getBytes(file);
 }
 public static function getBitmapData(path:Dynamic):openfl.display.BitmapData {
  if(Std.isOfType(path,FlxGraphic)) return cast(path,FlxGraphic).bitmap;
  if(Std.isOfType(path,openfl.display.BitmapData)) return cast path;
  var file=resolve(Std.string(path));return FileSystem.exists(file) ? openfl.display.BitmapData.fromFile(file) : OpenFlAssets.getBitmapData(file);
 }
}

@:access(backend.MusicBeatState)
class CodenameConductor
{
 public static var songPosition(get,set):Float;
 static function get_songPosition():Float return Conductor.songPosition;
 static function set_songPosition(v:Float):Float return Conductor.songPosition=v;
 public static var bpm(get,set):Float;
 static function get_bpm():Float return Conductor.bpm;
 static function set_bpm(v:Float):Float return Conductor.bpm=v;
 public static var crochet(get,never):Float;
 static function get_crochet():Float return Conductor.crochet;
 public static var stepCrochet(get,never):Float;
 static function get_stepCrochet():Float return Conductor.stepCrochet;
 public static var curStep(get,never):Int;
 static function get_curStep():Int return Std.int(Reflect.getProperty(FlxG.state,'curStep'));
 public static var curBeat(get,never):Int;
 static function get_curBeat():Int return Std.int(Reflect.getProperty(FlxG.state,'curBeat'));
 public static var curMeasure(get,never):Int;
 static function get_curMeasure():Int return Std.int(curBeat/4);
 public static function changeBPM(v:Float):Void Conductor.bpm=v;
 public static function getStepForTime(time:Float):Float return Conductor.getStep(time);
 public static function getBeatForTime(time:Float):Float return Conductor.getBeat(time);
 public static function getTimeForStep(step:Float):Float return Conductor.beatToSeconds(step/4);
}

@:keep
class CodenameOptions
{
 public static var quality(get,set):Int;
 static function get_quality():Int return ClientPrefs.data.codenameQuality;
 static function set_quality(value:Int):Int {
  ClientPrefs.data.codenameQuality=Std.int(FlxMath.bound(value,0,2));applyQuality();return quality;
 }
 public static function applyQuality():Void {
  switch(quality) {
   case 0: antialiasing=false;lowMemoryMode=true;gameplayShaders=false;
   case 1: antialiasing=true;lowMemoryMode=false;gameplayShaders=true;
   default:
  }
 }
 public static var devMode(get,set):Bool;
 static function get_devMode():Bool return ClientPrefs.data.codenameDevMode;
 static function set_devMode(v:Bool):Bool return ClientPrefs.data.codenameDevMode=v;
 public static var allowConfigWarning(get,set):Bool;
 static function get_allowConfigWarning():Bool return ClientPrefs.data.codenameAllowConfigWarning;
 static function set_allowConfigWarning(v:Bool):Bool return ClientPrefs.data.codenameAllowConfigWarning=v;
 public static var maxFrameRate(get,never):Int;
 static function get_maxFrameRate():Int return #if mobile mobile.backend.AndroidBridge.maximumRefreshRate() #else 500 #end;
 public static function applySettings():Void {
  applyQuality();autoPause=autoPause;volumeMusic=volumeMusic;volumeSFX=volumeSFX;framerate=framerate;fpsCounter=fpsCounter;
 }
 public static var lowMemoryMode(get,set):Bool;
 static function get_lowMemoryMode():Bool return ClientPrefs.data.lowQuality;
 static function set_lowMemoryMode(v:Bool):Bool return ClientPrefs.data.lowQuality=v;
 public static var gameplayShaders(get,set):Bool;
 static function get_gameplayShaders():Bool return ClientPrefs.data.shaders;
 static function set_gameplayShaders(v:Bool):Bool return ClientPrefs.data.shaders=v;
 public static var camZoomOnBeat(get,set):Bool;
 static function get_camZoomOnBeat():Bool return ClientPrefs.data.camZooms;
 static function set_camZoomOnBeat(v:Bool):Bool return ClientPrefs.data.camZooms=v;
 public static var week6PixelPerfect(get,set):Bool;
 static function get_week6PixelPerfect():Bool return ClientPrefs.data.codenamePixelPerfect;
 static function set_week6PixelPerfect(v:Bool):Bool return ClientPrefs.data.codenamePixelPerfect=v;
 public static var centeredFields(get,set):Bool;
 static function get_centeredFields():Bool return ClientPrefs.data.middleScroll;
 static function set_centeredFields(v:Bool):Bool return ClientPrefs.data.middleScroll=v;
 public static var naughtyness(get,set):Bool;
 static function get_naughtyness():Bool return ClientPrefs.data.cursing;
 static function set_naughtyness(v:Bool):Bool {ClientPrefs.data.violence=v;return ClientPrefs.data.cursing=v;}
 public static var flashingMenu(get,set):Bool;
 static function get_flashingMenu():Bool return ClientPrefs.data.flashing;
 static function set_flashingMenu(v:Bool):Bool return ClientPrefs.data.flashing=v;
 public static var fpsCounter(get,set):Bool;
 static function get_fpsCounter():Bool return ClientPrefs.data.showFPS;
 static function set_fpsCounter(v:Bool):Bool {funkin.backend.system.framerate.Framerate.debugMode=v ? 1 : 0;return ClientPrefs.data.showFPS=v;}
 public static var autoPause(get,set):Bool;
 static function get_autoPause():Bool return ClientPrefs.data.autoPause;
 static function set_autoPause(v:Bool):Bool {FlxG.autoPause=v;return ClientPrefs.data.autoPause=v;}
 public static var colorHealthBar(get,set):Bool;
 static function get_colorHealthBar():Bool return ClientPrefs.data.codenameColorHealthBar;
 static function set_colorHealthBar(v:Bool):Bool {ClientPrefs.data.codenameColorHealthBar=v;if(PlayState.instance!=null && PlayState.instance.healthBar!=null) PlayState.instance.reloadHealthBarColors();return v;}
 public static var splashesEnabled(get,set):Bool;
 static function get_splashesEnabled():Bool return ClientPrefs.data.splashAlpha>0;
 static function set_splashesEnabled(v:Bool):Bool {ClientPrefs.data.splashAlpha=v ? 0.6 : 0;return v;}
 public static var songOffset(get,set):Float;
 static function get_songOffset():Float return ClientPrefs.data.noteOffset;
 static function set_songOffset(v:Float):Float return ClientPrefs.data.noteOffset=Std.int(v);
 public static var gpuOnlyBitmaps(get,set):Bool;
 static function get_gpuOnlyBitmaps():Bool return ClientPrefs.data.cacheOnGPU;
 static function set_gpuOnlyBitmaps(v:Bool):Bool return ClientPrefs.data.cacheOnGPU=v;
 public static var discordRPC(get,set):Bool;
 static function get_discordRPC():Bool return ClientPrefs.data.discordRPC;
 static function set_discordRPC(v:Bool):Bool return ClientPrefs.data.discordRPC=v;
 public static var volumeMusic(get,set):Float;
 static function get_volumeMusic():Float return ClientPrefs.data.musicVolume;
 static function set_volumeMusic(v:Float):Float {ClientPrefs.data.musicVolume=FlxMath.bound(v,0,1);return FlxG.sound.defaultMusicGroup.volume=ClientPrefs.data.musicVolume;}
 public static var volumeSFX(get,set):Float;
 static function get_volumeSFX():Float return ClientPrefs.data.sfxVolume;
 static function set_volumeSFX(v:Float):Float {ClientPrefs.data.sfxVolume=FlxMath.bound(v,0,1);return FlxG.sound.defaultSoundGroup.volume=ClientPrefs.data.sfxVolume;}
 public static var volume(get,set):Float;
 static function get_volume():Float return FlxG.sound.volume;
 static function set_volume(v:Float):Float return FlxG.sound.volume=FlxMath.bound(v,0,1);
 public static var streamedMusic(get,set):Bool;
 static function get_streamedMusic():Bool return ClientPrefs.data.codenameStreamedMusic;
 static function set_streamedMusic(v:Bool):Bool return ClientPrefs.data.codenameStreamedMusic=v;
 public static var streamedVocals(get,set):Bool;
 static function get_streamedVocals():Bool return ClientPrefs.data.codenameStreamedVocals;
 static function set_streamedVocals(v:Bool):Bool return ClientPrefs.data.codenameStreamedVocals=v;
 public static var downscroll(get,set):Bool;
 static function get_downscroll():Bool return ClientPrefs.data.downScroll;
 static function set_downscroll(v:Bool):Bool return ClientPrefs.data.downScroll=v;
 public static var antialiasing(get,set):Bool;
 static function get_antialiasing():Bool return ClientPrefs.data.antialiasing;
 static function set_antialiasing(v:Bool):Bool return ClientPrefs.data.antialiasing=v;
 public static var ghostTapping(get,set):Bool;
 static function get_ghostTapping():Bool return ClientPrefs.data.ghostTapping;
 static function set_ghostTapping(v:Bool):Bool return ClientPrefs.data.ghostTapping=v;
 public static var camZooms(get,set):Bool;
 static function get_camZooms():Bool return ClientPrefs.data.camZooms;
 static function set_camZooms(v:Bool):Bool return ClientPrefs.data.camZooms=v;
 public static var botplay(get,never):Bool;
 static function get_botplay():Bool return PlayState.instance!=null && PlayState.instance.cpuControlled;
 public static var framerate(get,set):Int;
 static function get_framerate():Int return ClientPrefs.data.framerate;
 static function set_framerate(v:Int):Int {
  ClientPrefs.data.framerate=v;
  #if mobile
  ClientPrefs.data.mobileAutoFPS=false;mobile.backend.MobileRuntime.apply();
  #else
  backend.PSliceSettings.manualFramerate();
  #end
  return ClientPrefs.data.framerate;
 }
 public static function save():Void ClientPrefs.saveSettings();
}

class CodenameUtil
{
 public static function fpsLerp(a:Float,b:Float,ratio:Float):Float
  return FlxMath.lerp(a,b,1-Math.pow(1-FlxMath.bound(ratio,0,1),FlxG.elapsed*60));
 public static function playMusic(path:Dynamic,persist:Bool=false,volume:Float=1,looped:Bool=true,defaultBPM:Float=102,?group:flixel.sound.FlxSoundGroup):FlxSound {
  var sound=CodenameOptions.streamedMusic ? CodenameAssets.getMusic(path) : CodenameAssets.getSound(path);
  FlxG.sound.playMusic(sound,volume,looped,group);
  FlxG.sound.music.persist=persist;
  Conductor.songPosition=0;Conductor.bpm=defaultBPM;
  return FlxG.sound.music;
 }
 public static function numberArray(max:Int,min:Int=0):Array<Int> return [for(i in min...max) i];
 public static function getColorFromDynamic(value:Dynamic):Int
 {
  if (Std.isOfType(value,Int)) return cast value;
  var color = FlxColor.fromString(Std.string(value));
  return color == null ? FlxColor.WHITE : cast color;
 }
 public static function coolTextFile(path:String):Array<String> return CodenameAssets.getText(path).trim().split('\n').map(s -> s.trim());
 public static function boundTo(value:Float,min:Float,max:Float):Float return FlxMath.bound(value,min,max);
 public static function lerp(a:Float,b:Float,ratio:Float):Float return FlxMath.lerp(a,b,ratio);
 public static function flxeaseFromString(name:String, ?mode:String):Float->Float
 {
  var key = (name == null ? 'linear' : name).toLowerCase().replace('_','');
  if (key == 'classic') return FlxEase.quadOut;
  if (mode != null && key != 'linear') key += mode.toLowerCase().replace('_','');
  for (field in Type.getClassFields(FlxEase)) if (field.toLowerCase() == key) return Reflect.field(FlxEase,field);
  return FlxEase.linear;
 }
}

class CodenameSprite extends psychlua.ModchartSprite
{
 public var name:String = '';
 public var extra:Map<String,Dynamic> = [];
 public var beatInterval:Int=2;
 public var beatOffset:Int=0;
 public var beatAnims:Array<String>=[];
 var dancedBeat:Int=0;
 public function new(x:Float=0,y:Float=0,?graphic:Dynamic) {super(x,y);if(graphic!=null) loadSprite(graphic);}
 public function loadSprite(asset:Dynamic):CodenameSprite
 {
  var key:String = Std.isOfType(asset,String) ? cast asset : Std.isOfType(asset,FlxGraphic) ? (cast asset:FlxGraphic).key : null;
  if (key == null) throw 'loadSprite needs an image';
  if(key.indexOf('/images/')>=0) key=key.substr(key.indexOf('/images/')+8);
  if(key.startsWith('images/')) key=key.substr(7);
  if (key.endsWith('.png')) key = key.substr(0,key.length-4);
  if (Paths.fileExists('images/' + key + '.xml',TEXT) || Paths.fileExists('images/' + key + '.txt',TEXT))
   frames=Paths.getAtlas(key);
  else loadGraphic(Paths.image(key));
  return this;
 }
 public function hasAnim(anim:String):Bool return animation.exists(anim);
 public function makeSolid(width:Float,height:Float,color:FlxColor=FlxColor.WHITE):CodenameSprite {
  CodenameSpriteTools.method(this,'makeSolid')(width,height,color);return this;
 }
 public function getAnimName():String return animation.curAnim==null ? '' : animation.curAnim.name;
 public function isAnimFinished():Bool return animation.curAnim==null || animation.curAnim.finished;
 public function beatHit(beat:Int):Void {
  if(beat>=0 && beatAnims.length>0 && (beat+beatOffset)%Std.int(Math.max(1,beatInterval))==0)
   playAnim(beatAnims[dancedBeat++%beatAnims.length],true);
 }
 public function applyProperties(properties:Array<Dynamic>):Void for(property in properties) {
  var parts:String=property.name;var names=parts.split('.');var target:Dynamic=this;
  for(i in 0...names.length-1) target=Reflect.getProperty(target,names[i]);
  if(target==null) throw 'Missing sprite property: '+parts;
  Reflect.setProperty(target,names[names.length-1],property.value);
 }
}

class CodenameHudCamera extends backend.PsychCamera
{
 public static var instance(get,never):Dynamic;
 static function get_instance():Dynamic return PlayState.instance==null ? null : PlayState.instance.camHUD;
 public function new() super();
}
