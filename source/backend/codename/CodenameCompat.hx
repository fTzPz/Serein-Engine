package backend.codename;

import haxe.Json;
import haxe.crypto.Md5;
import backend.Song.SwagSong;
import backend.StageData.StageFile;
import backend.StageData;
import backend.codename.CodenamePaths.CodenameUtil;
#if HSCRIPT_ALLOWED
import backend.codename.CodenameScript.CodenameEvent;
#end
import flixel.sound.FlxSound;
import flash.media.Sound;
using StringTools;

typedef CodenamePack = { var folder:String; var name:String; var songs:Array<CodenameSong>; var error:String; }
typedef CodenameSong = backend.codename.CodenameModCatalog.CodenameCatalogSong;

/** Separate asset namespace and direct chart loader for the Codename menu. */
@:access(states.PlayState)
class CodenameCompat
{
 public static inline var ROOT:String = '.';
 public static var activeRoot(default, null):String = null;
 public static var active(get, never):Bool;
 static inline function get_active():Bool return activeRoot != null;
 public static var packFolder(default, null):String = '';
 public static var songFolder(default, null):String = '';
 public static var difficulty(default, null):String = '';
 public static var chart(default, null):Dynamic;
 public static var meta(default, null):Dynamic;
 static var previousMod:String = '';
 public static var lastError:String = '';
 public static var cameraTarget:Int = 0;
 public static var stageZoom:Float = 1;
 static var cameraTweens:Map<String,FlxTween> = [];
 #if HSCRIPT_ALLOWED
 public static var scriptLines:backend.codename.CodenameScript.CodenameLines;
 #end
 static var cameraOffset:FlxPoint = new FlxPoint();
 static var warnings:Map<String,Bool> = [];

 public static function deactivate():Void
 {
  #if HSCRIPT_ALLOWED CodenameScripting.unmount(); #end
  CodenameModAssets.clear();
  CodenameModConfig.current=new CodenameModConfig();
  CodenameControls.definitions=[];
  if (active) Mods.currentModDirectory = previousMod;
  activeRoot = null;
  packFolder=songFolder=difficulty='';
  chart = meta = null;
  CodenameRuntime.clear();
  PlayState.opponentMode=false;PlayState.coopMode=false;
  for(tween in cameraTweens) tween.cancel(); cameraTweens.clear(); stageZoom=1;
  #if HSCRIPT_ALLOWED scriptLines=null; #end
  cameraTarget = 0; cameraOffset.set(); warnings.clear();
 }

 public static function mountPack(pack:String):Void
 {
  var root=ROOT+'/'+CodenameData.safePath(pack);
  if(!FileSystem.exists(root) || !FileSystem.isDirectory(root)) throw 'Missing mod: '+root;
  if(activeRoot==root) return;
  deactivate();previousMod=Mods.currentModDirectory;
  activeRoot=root;packFolder=pack;Mods.currentModDirectory='';
  try {
   CodenameModAssets.mount(root);
   CodenameModConfig.current=CodenameModConfig.read(CodenameModAssets.roots);
   CodenameStateRouting.init();
   CodenameControls.mount();
   #if HSCRIPT_ALLOWED
   CodenameScripting.mount(root);
   if(CodenameScripting.globals.errors.length>0) throw CodenameScripting.globals.errors.join('\n');
   #end
  } catch(error:Dynamic) {
   deactivate();
   throw error;
  }
 }

 public static function resetCamera(zoom:Float):Void
 {
  for(tween in cameraTweens) tween.cancel();cameraTweens.clear();
  stageZoom=zoom;cameraTarget=0;cameraOffset.set();
 }

 public static function packs():Array<CodenamePack>
 {
  var found:Array<CodenamePack> = [];
  for (folder in CodenameModLayout.installedPacks(ROOT))
  {
   var path = ROOT + '/' + folder;
   if (!FileSystem.isDirectory(path)) continue;
   var name = haxe.io.Path.withoutDirectory(folder);
   if(folder=='assets') name='Base Songs';
   try
   {
    var info = readJson(path + '/pack.json');
    if(info==null) info=readJson(path+'/mod.json');
    if (info != null && info.name != null) name = Std.string(info.name);
   }
   catch(e:Dynamic) {}
   try {
    var config=CodenameModConfig.read([CodenameModLayout.assetRoot(path)]);
    if(config.name!=null && config.name!='') name=config.name;
   } catch(e:Dynamic) {}
   var songs:Array<CodenameSong> = [];
   var error = '';
   try
   {
    songs=CodenameModCatalog.songs(path);
    if (songs.length == 0) error = 'No songs/*/charts/*.json found. Extract the mod folder into mods/MyMod.';
   }
   catch(e:Dynamic) error = Std.string(e);
   found.push({folder: folder, name: name, songs: songs, error: error});
  }
  return found;
 }

 public static function entries(path:String):Array<String>
 {
  if (!FileSystem.exists(path) || !FileSystem.isDirectory(path)) return [];
  var result = FileSystem.readDirectory(path).filter(f -> !f.startsWith('.') && f.indexOf('/') < 0 && f.indexOf('\\') < 0);
  result.sort((a,b) -> Reflect.compare(a.toLowerCase(),b.toLowerCase()));
  return result;
 }

 static function readJson(path:String):Dynamic return path!=null && FileSystem.exists(path) ? Json.parse(File.getContent(path)) : null;
 static function readOverlayJson(key:String):Dynamic return readJson(CodenameModAssets.find(key));

 public static function openChart(pack:String, song:String, diff:String):SwagSong
 {
  var root = ROOT + '/' + CodenameData.safePath(pack);
  var sf = CodenameData.safePath(song), df = CodenameData.safePath(diff);
  mountPack(pack);
  var oldRoot=activeRoot,oldPack=packFolder,oldSong=songFolder,oldDiff=difficulty,oldChart=chart,oldMeta=meta;
  var file = CodenameModAssets.find('songs/' + sf + '/charts/' + df + '.json');
  if(file==null) for(path in CodenameModAssets.files('songs/'+sf+'/charts','json'))
   if(haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(path)).toLowerCase()==df.toLowerCase()) {file=path;break;}
  if (file==null || !FileSystem.exists(file)) throw 'Missing chart: songs/' + sf + '/charts/' + df + '.json';
  var raw:Dynamic = Json.parse(File.getContent(file));
  var metadata = CodenameData.mergeMeta(raw, readOverlayJson('songs/' + sf + '/meta.json'));
  raw=CodenameData.legacyChart(raw,metadata,sf);
  if(metadata.name==null) metadata.name=sf;
  if (CodenameData.nativeChart(raw))
  {
   CodenameData.combineEvents(raw, readOverlayJson('songs/' + sf + '/events.json'));
   CodenameData.combineEvents(raw, readOverlayJson('songs/' + sf + '/charts/events.json'));
   var errors = CodenameData.issues(raw, metadata);
   if (errors.length > 0) throw errors.join('\n');
   raw.meta = metadata;
  }
  var swag:SwagSong = cast CodenameData.convert(raw, metadata, sf);
  if (swag == null || swag.notes == null) throw 'Unrecognized chart format';
  swag.song = sf; // Actual folder stays intact, including spaces and case.
  var wasActive = active;
  if (!wasActive) previousMod = Mods.currentModDirectory;
  activeRoot = root; packFolder = pack; songFolder = sf; difficulty = df; chart = raw; meta = metadata;
  CodenameModAssets.mount(root);
  Mods.currentModDirectory = '';
  try
  {
   var inst = audioPath('Inst');
   if (inst == null) throw 'Missing songs/' + sf + '/song/Inst.ogg';
   // Parse data and check resources now, before a PlayState can be created.
   var ids:Array<String>=[swag.player1,swag.player2,swag.gfVersion];
   if(CodenameData.nativeChart(raw)) for(line in CodenameData.list(raw.strumLines))
    for(id in CodenameData.list(line.characters)) ids.push(CodenameData.safePath(Std.string(id)));
   for (id in CodenameData.unique(ids))
   {
    if (id == null || id == '') continue;
    var data = characterFile(id);
    if (data != null)
    {
     if (!Paths.fileExists('images/' + data.image + '.png', IMAGE) && !Paths.fileExists('images/' + data.image + '/Animation.json', TEXT))
      throw 'Missing character image: images/' + data.image;
     var xml = Xml.parse(File.getContent(CodenameModAssets.find('data/characters/' + CodenameData.safePath(id) + '.xml'))).firstElement();
     for (node in xml.elements()) if (!['anim','property'].contains(node.nodeName)) throw 'Character node <' + node.nodeName + '> requires a port.';
    }
    else if(!Paths.fileExists('characters/' + CodenameData.safePath(id) + '.json',TEXT)) throw 'Missing character: data/characters/' + id + '.xml';
   }
   var stage = stageFile(swag.stage);
   if (stage != null) for (obj in stage.objects) if (obj.type == 'sprite' || obj.type == 'animatedSprite')
    if (!Paths.fileExists('images/' + obj.image + '.png', IMAGE)) throw 'Missing stage image: images/' + obj.image + '.png';
   PlayState.SONG = swag;
   Song.loadedSongName = sf;
   Song.chartPath = file;
   StageData.loadDirectory(swag);
   return swag;
  }
  catch(e:Dynamic)
  {
   if(wasActive) { activeRoot=oldRoot;packFolder=oldPack;songFolder=oldSong;difficulty=oldDiff;chart=oldChart;meta=oldMeta; }
   else deactivate();
   if(activeRoot!=null) CodenameModAssets.mount(activeRoot);
   throw e;
  }
 }

 public static function reloadChart():SwagSong return openChart(packFolder, songFolder, Difficulty.getString(null, false));

 public static function scoreKey():String return 'codename-' + Md5.encode(packFolder + '/' + songFolder);

 public static function assetPath(key:String):String
 {
  // Missing Codename files fall back to the bundled game, never an enabled Psych mod.
  try
  {
   key=CodenameModAssets.assetKey(key);
   var layered=CodenameModAssets.find(key);if(layered!=null) return layered;
   var direct=CodenameModLayout.assetRoot(activeRoot) + '/' + key;
   var fallback=vanillaAsset(key);
   if(fallback!=null) return fallback;
   if(key.startsWith('images/icons/icon-'))
   {
    var nativeIcon=CodenameModAssets.find('images/icons/' + key.substr('images/icons/icon-'.length));
    if(nativeIcon!=null) return nativeIcon;
   }
   if(key.startsWith('songs/') && key.indexOf('/song/') < 0)
   {
    var file=key.split('/').pop();
    if(file=='Inst.ogg') { var audio=audioPath('Inst'); if(audio!=null) return audio; }
    if(file.startsWith('Voices') && file.endsWith('.ogg'))
    {
     var postfix=file=='Voices.ogg' ? null : file.substr(7,file.length-11);
     var audio=audioPath('Voices',postfix); if(audio!=null) return audio;
    }
   }
   return direct;
  }
  catch(e:Dynamic) return '__missing_codename_asset__';
 }

 static function vanillaAsset(key:String):String
 {
  var chars:Map<String,String> = ['bf'=>'BOYFRIEND','dad'=>'DADDY_DEAREST','gf'=>'GF_assets','pico'=>'Pico_FNF_assetss','spooky'=>'spooky_kids_assets','mom'=>'Mom_Assets','monster'=>'Monster_Assets','bf-dead'=>'BF_DEATH'];
  var candidate:String=null;
  if(key.startsWith('images/characters/'))
  {
   var file=key.substr('images/characters/'.length),dot=file.lastIndexOf('.');
   var id=dot<0 ? file : file.substr(0,dot);
   if(chars.exists(id)) candidate='assets/shared/images/characters/' + chars.get(id) + (dot<0 ? '' : file.substr(dot));
  }
  else if(key.startsWith('images/stages/default/')) candidate='assets/week1/images/' + key.substr('images/stages/default/'.length);
  else if(key.startsWith('images/stages/philly/')) candidate='assets/week3/images/philly/' + key.substr('images/stages/philly/'.length);
  else if(key.startsWith('images/icons/') && !key.startsWith('images/icons/icon-')) candidate='assets/shared/images/icons/icon-' + key.substr('images/icons/'.length);
  return candidate!=null && FileSystem.exists(candidate) ? candidate : null;
 }

 public static function audioPath(kind:String, ?postfix:String):String
 {
  return CodenameAudio.find(active, songFolder, difficulty, chart, meta, kind, postfix);
 }

 public static function sound(kind:String, ?postfix:String):Sound
 {
  var path = audioPath(kind, postfix);
  if (path == null) return null;
  if (!Paths.currentTrackedSounds.exists(path)) Paths.currentTrackedSounds.set(path,
   ((kind=='Inst' && ClientPrefs.data.codenameStreamedMusic) || (kind=='Voices' && ClientPrefs.data.codenameStreamedVocals))
    ? CodenamePaths.CodenameAssets.getMusic(path) : Sound.fromFile(path));
  Paths.localTrackedAssets.push(path);
  return Paths.currentTrackedSounds.get(path);
 }

 public static function lineAudioPath(index:Int):String
 {
  return CodenameAudio.line(active, songFolder, difficulty, chart, index);
 }

 public static function lineCharacters(game:PlayState,id:Int,role:Int):Array<objects.Character>
 {
  var native=CodenameRuntime.getLine(id);
  if(native!=null) return native.characters;
  var actor=role==1 ? game.boyfriend : role==0 ? game.dad : game.gf;
  return actor==null ? [] : [actor];
 }
 public static function lineStrums(game:PlayState,id:Int,role:Int):Array<objects.StrumNote>
 {
  var native=CodenameRuntime.getLine(id);
  return native!=null ? native.strums.members : role==1 ? game.playerStrums.members : role==0 ? game.opponentStrums.members : [];
 }
 public static function lineInfo(id:Int):Dynamic return CodenameRuntime.getLine(id);
 public static function allCharacters(game:PlayState):Array<objects.Character>
  return CodenameRuntime.lines.length>0 ? CodenameRuntime.actors() : [game.gf,game.dad,game.boyfriend];

 public static function characterFile(id:String):Dynamic
 {
  if (!active) return null;
  var file = CodenameModAssets.find('data/characters/' + CodenameData.safePath(id) + '.xml');
  return file!=null && FileSystem.exists(file) ? CodenameData.character(File.getContent(file), id) : null;
 }

 public static function stageFile(id:String):StageFile
 {
  if (!active || id == null) return null;
  var file = CodenameModAssets.find('data/stages/' + CodenameData.safePath(id) + '.xml');
  if (file==null || !FileSystem.exists(file)) return null;
  var data:Dynamic = CodenameData.stage(File.getContent(file), chart);
  for (object in (cast data.objects:Array<Dynamic>))
   if (object.type == 'sprite' && (CodenameModAssets.find('images/' + object.image + '.xml')!=null || CodenameModAssets.find('images/' + object.image + '.txt')!=null))
   {
    object.type = 'animatedSprite'; object.animations = [{anim:'idle',name:'',fps:24,loop:object.codenameMode=='loop',indices:[],offsets:[0,0]}]; object.firstAnimation = 'idle';
   }
  return cast data;
 }

 #if HSCRIPT_ALLOWED
 public static function loadScripts(game:PlayState):Void
 {
  CodenameScripting.beginGameplay(game);
 }
 #end

 public static function applyStrums(game:PlayState):Void
 {
  if (!active || !CodenameData.nativeChart(chart)) return;
  CodenameRuntime.applyStrums(game);
 }

 public static function followCamera(game:PlayState):Void
 {
  if (!active || game.camFollow == null || game.isCameraOnForcedPos || cameraTarget < 0 || cameraTweens.exists('position')) return;
  var native=CodenameRuntime.getLine(cameraTarget);
  if(native!=null)
  {
   var x:Float=0,y:Float=0,count=0;
   for(actor in native.characters) if(actor.visible)
   {
    var point=actor.getCameraPosition();x+=point.x;y+=point.y;count++;point.put();
   }
   if(count>0) game.camFollow.setPosition(x/count+cameraOffset.x,y/count+cameraOffset.y);
   return;
  }
  var role = cameraTarget;
  if (CodenameData.nativeChart(chart))
  {
   var lines = CodenameData.list(chart.strumLines);
   if (cameraTarget >= lines.length) return;
   role = Std.int(CodenameData.number(lines[cameraTarget].type));
  }
  var actor = role == 1 ? game.boyfriend : role == 0 ? game.dad : game.gf;
  if (actor == null) return;
  var point = actor.getCameraPosition();
  game.camFollow.setPosition(point.x + cameraOffset.x, point.y + cameraOffset.y);
  point.put();
 }

 public static function handleEvent(game:PlayState, payload:String):Void
 {
  var raw:Dynamic;
  try raw = Json.parse(payload) catch(e:Dynamic) { game.addTextToDebug('[Codename] Invalid event: ' + Std.string(e), FlxColor.RED); return; }
  executeEvent(game,raw);
 }

 static var eventDepth:Int = 0;
 public static function executeEvent(game:PlayState,raw:Dynamic):Void
 {
  if(!active || game==null || raw==null || !Std.isOfType(raw.name,String) || StringTools.trim(raw.name)=='') return;
  if(eventDepth>=32) {
   game.addTextToDebug('[Codename] Recursive event limit reached',FlxColor.RED);
   return;
  }
  eventDepth++;
  try dispatchEvent(game,raw) catch(error:Dynamic) {
   eventDepth--;
   throw error;
  }
  eventDepth--;
 }

 static function cancelMovement():Void {
  var tween=cameraTweens.get('position');
  if(tween!=null) {
   cameraTweens.remove('position');
   tween.cancel();
  }
 }

 // Camera Movement uses indices 1..4 and Camera Position uses 2..5.
 // CLASSIC leaves the normal camera interpolation in control.
 static function moveTo(game:PlayState,startX:Float,startY:Float,p:Array<Dynamic>,base:Int):Void {
  if(p[base]==false) { game.camGame.snapToTarget(); return; }
  var curve=p[base+2];
  if(curve==null || Std.string(curve).toUpperCase()=='CLASSIC') return;
  var seconds=CodenameData.number(p[base+1],4)*Conductor.stepCrochet/1000/Math.max(0.01,game.playbackRate);
  if(!Math.isFinite(seconds) || seconds<=0) { game.camGame.snapToTarget(); return; }
  var x=game.camFollow.x, y=game.camFollow.y;
  game.camFollow.setPosition(startX,startY);
  cameraTweens.set('position',FlxTween.tween(game.camFollow,{x:x,y:y},seconds,{
   ease:CodenameUtil.flxeaseFromString(Std.string(curve),p[base+3]),
   onUpdate:function(t) { if(cameraTweens.get('position')==t) game.camGame.snapToTarget(); },
   onComplete:function(t) {
    if(cameraTweens.get('position')!=t) return;
    cameraTweens.remove('position');
    game.camGame.snapToTarget();
   }
  }));
 }

 static function dispatchEvent(game:PlayState,raw:Dynamic):Void
 {
  #if HSCRIPT_ALLOWED
  var event = new CodenameEvent(); event.event = raw; event.name = raw.name; event.params = CodenameData.list(raw.params);
  CodenameScripting.event('onEvent',event);
  if (event.cancelled) return;
  raw = event.event;
  if(raw==null || !Std.isOfType(raw.name,String)) return;
  #end
  var p = CodenameData.list(raw.params);
  function n(i:Int, fallback:Float=0):Float return CodenameData.number(p[i],fallback);
  function actorsFor(i:Int):Array<objects.Character>
  {
   var native=CodenameRuntime.getLine(i); if(native!=null) return native.characters;
   var role = i;
   if (CodenameData.nativeChart(chart))
   {
    var all=CodenameData.list(chart.strumLines); if(i<0 || i>=all.length) return [];
    role=Std.int(CodenameData.number(all[i].type));
   }
   var actor=role==1 ? game.boyfriend : role==0 ? game.dad : game.gf;
   return actor==null ? [] : [actor];
  }
  switch(Std.string(raw.name))
  {
   case 'Camera Movement':
    cancelMovement();
    if(game.camFollow==null) return;
    var startX=game.camFollow.x, startY=game.camFollow.y;
    cameraTarget = Std.int(n(0)); cameraOffset.set(n(5),n(6)); game.isCameraOnForcedPos=false; followCamera(game);
    #if HSCRIPT_ALLOWED
    var moved=new CodenameEvent();moved.strumLine=scriptLines==null || cameraTarget<0 || cameraTarget>=scriptLines.length ? null : scriptLines.members[cameraTarget];
    CodenameScripting.event('onCameraMove',moved);
    #end
    moveTo(game,startX,startY,p,1);
   case 'Camera Position':
    cancelMovement();
    if(game.camFollow==null) return;
    var startX=game.camFollow.x, startY=game.camFollow.y;
    cameraTarget=-1; game.isCameraOnForcedPos=true;
    game.camFollow.setPosition(n(0)+(p[6]==true ? game.camFollow.x : 0),n(1)+(p[6]==true ? game.camFollow.y : 0));
    moveTo(game,startX,startY,p,2);
   case 'Add Camera Zoom':
    var camera=p[1]=='camHUD' ? game.camHUD : game.camGame; if (ClientPrefs.data.camZooms) camera.zoom += n(0);
   case 'Camera Zoom':
    var camera=p[2]=='camHUD' ? game.camHUD : game.camGame;
    var zoom=n(1,1)*(p[6]=='direct' || camera==game.camHUD ? 1 : stageZoom);
    if (p[7]==true) zoom *= camera.zoom;
    if(!Math.isFinite(zoom) || zoom<=0) return;
    var seconds=p[0]==true ? n(3,4)*Conductor.stepCrochet/1000/Math.max(0.01,game.playbackRate) : 0;
    var key=camera==game.camGame ? 'game' : 'hud';
    if(cameraTweens.exists(key)) { cameraTweens.get(key).cancel();cameraTweens.remove(key); }
    if(seconds>0) cameraTweens.set(key,FlxTween.tween(camera,{zoom:zoom},seconds,{
     ease:CodenameUtil.flxeaseFromString(Std.string(p[4]),p[5]),
     onUpdate: function(_) { if(camera==game.camGame) game.defaultCamZoom=camera.zoom; },
     onComplete: function(_) { if(camera==game.camGame) game.defaultCamZoom=zoom;cameraTweens.remove(key); }
    }));
    else { camera.zoom=zoom;if(camera==game.camGame) game.defaultCamZoom=zoom; }
   case 'Camera Bop':
    game.addCameraPulse(n(0,0.015),n(0,0.015),true);
   case 'Camera Flash':
    if(ClientPrefs.data.flashing)
    {
     var camera=p[3]=='camHUD' ? game.camHUD : game.camGame;
     if(p[0]==true) camera.fade(CodenameUtil.getColorFromDynamic(p[1]),n(2,4)*Conductor.stepCrochet/1000,false);
     else camera.flash(CodenameUtil.getColorFromDynamic(p[1]),n(2,4)*Conductor.stepCrochet/1000);
    }
   case 'Scroll Speed Change':
    var speed=n(1,1)*(p[5]==true ? game.songSpeed : 1);
    var seconds=p[0]==true ? n(2,4)*Conductor.stepCrochet/1000/Math.max(0.01,game.playbackRate) : 0;
    if(!Math.isFinite(speed) || speed<=0) return;
    var previous=cameraTweens.get('scrollSpeed');
    if(previous!=null) {previous.cancel();cameraTweens.remove('scrollSpeed');}
    if(seconds>0) cameraTweens.set('scrollSpeed',FlxTween.tween(game,{songSpeed:speed},seconds,{
     ease:CodenameUtil.flxeaseFromString(Std.string(p[3]),p[4]),
     onComplete:function(t) { if(cameraTweens.get('scrollSpeed')==t) cameraTweens.remove('scrollSpeed'); }
    }));
    else game.songSpeed=speed;
   case 'Play Animation':
    for(actor in actorsFor(Std.int(n(0)))) if(actor!=null && actor.hasAnimation(Std.string(p[1]))) {
     actor.playAnim(Std.string(p[1]),p[2]!=false);
     actor.specialAnim=true;
    }
   case 'Alt Animation Toggle':
    for(actor in actorsFor(Std.int(n(2)))) if(actor!=null) {
     actor.idleSuffix=p[1]==true && p[0]!=null ? Std.string(p[0]) : '';
     actor.recalculateDanceIdle();
    }
   case 'HScript Call':
    #if HSCRIPT_ALLOWED
    CodenameScripting.invoke(Std.string(p[0]),p[1]==null || Std.string(p[1])=='' ? [] : Std.string(p[1]).split(',').map(v->v.trim()));
    #end
   case 'BPM Change': // Already represented in the exact section timeline.
   default:
    if(!warnings.exists(Std.string(raw.name)))
    {
     warnings.set(Std.string(raw.name),true);
     if(CodenameModAssets.script('data/events/' + Std.string(raw.name)) == null)
      game.addTextToDebug('[Codename] Event needs a script or port: ' + Std.string(raw.name), FlxColor.YELLOW);
    }
  }
  #if HSCRIPT_ALLOWED
  CodenameScripting.event('onPostEvent',event);
  #end
 }
}
