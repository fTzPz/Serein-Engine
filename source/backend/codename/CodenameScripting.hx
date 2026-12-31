package backend.codename;

#if HSCRIPT_ALLOWED
import backend.codename.CodenameScript.CodenameEvent;
import psychlua.LuaUtils;
import flixel.FlxState;
import flixel.FlxSubState;
import haxe.ds.ObjectMap;
using StringTools;

typedef CodenamePreparedCall={var args:Array<Dynamic>;var event:CodenameEvent;}

/** Mod lifetime, script scopes and the bridge to Psych's gameplay notifications. */
@:access(backend.MusicBeatState)
@:access(backend.MusicBeatSubstate)
class CodenameScripting
{
 public static var staticVariables:Map<String,Dynamic>=[];
 public static var scriptExtensions(get,never):Array<String>;
 static function get_scriptExtensions():Array<String> return CodenameModAssets.extensions.copy();
 public static function create(path:String):CodenameScript {
  var file=CodenameModAssets.owns(path) && FileSystem.exists(path) ? path : CodenameModAssets.script(path);
  if(file==null) throw 'Script not found: '+path;
  return new CodenameScript(file,null,null,null,true);
 }
 public static function fromString(code:String,path:String):CodenameScript
  return new CodenameScript(path,null,null,null,true,code);
 public static var globals(default,null):CodenameScriptPack;
 public static var gameplay(default,null):CodenameScriptPack;
 public static var stageScripts(default,null):CodenameScriptPack;
 public static var stage(default,null):CodenameStage;
 public static var characterPacks(default,null):Array<CodenameScriptPack>=[];
 static var statePacks:ObjectMap<FlxState,CodenameScriptPack>=new ObjectMap();
 static var initialized:Bool=false;
 static var mounted:String;

 public static function init():Void
 {
  if(initialized) return;initialized=true;
  FlxG.signals.preStateCreate.add(function(state:FlxState) {
   if(!CodenameCompat.active) return;
   if(globals!=null) globals.call('preStateCreate',[state]);
   bindState(state);
  });
  FlxG.signals.postStateSwitch.add(function() {
   var pack=statePacks.get(FlxG.state);if(pack!=null) pack.postCreate();
   if(globals!=null) globals.call('postStateSwitch');
  });
  FlxG.signals.preStateSwitch.add(function() {if(globals!=null) globals.call('preStateSwitch');});
  FlxG.signals.preUpdate.add(function() {
   if(globals!=null) {globals.call('preUpdate',[FlxG.elapsed]);globals.call('update',[FlxG.elapsed]);}
   updateStates(FlxG.state,'update',FlxG.elapsed);
  });
  FlxG.signals.postUpdate.add(function() {
   updateStates(FlxG.state,'postUpdate',FlxG.elapsed);
   if(globals!=null) globals.call('postUpdate',[FlxG.elapsed]);
  });
  FlxG.signals.focusGained.add(function() focusChanged(true));
  FlxG.signals.focusLost.add(function() focusChanged(false));
  FlxG.signals.gameResized.add(function(w:Int,h:Int) {if(globals!=null) globals.call('gameResized',[w,h]);});
  FlxG.signals.preDraw.add(function() {if(globals!=null) globals.call('preDraw');});
  FlxG.signals.postDraw.add(function() {if(globals!=null) globals.call('postDraw');});
 }

 public static function mount(root:String):Void
 {
  init();
  if(mounted==root) return;
  unmount();mounted=root;
  CodenameEngineMain.capture();
  funkin.backend.utils.WindowUtils.init();
  funkin.backend.system.framerate.Framerate.enabled=true;
  globals=new CodenameScriptPack('GlobalScript');
  var single=CodenameModAssets.script('data/global');if(single!=null) globals.loadFile(single);
  for(path in CodenameModAssets.scripts('data/globals',true)) globals.loadFile(path);
  for(path in CodenameModAssets.scripts('data/global',true)) globals.loadFile(path);
  // Older mods use global.hx. Per-library LIB scripts augment rather than shadow.
  for(library in CodenameModAssets.roots)
  {
   for(name in CodenameModLayout.libraryNames(library)) for(ext in CodenameModAssets.extensions)
   {
    var path=CodenameModAssets.script('data/global/LIB_'+name+'.'+ext,[library]);
    if(path!=null) {globals.loadFile(path);break;}
   }
  }
 }

 public static function unmount():Void
 {
  endGameplay();
  for(state=>pack in statePacks) pack.destroy();statePacks=new ObjectMap();
  if(globals!=null) globals.destroy();globals=null;
  staticVariables.clear();mounted=null;
  funkin.backend.utils.WindowUtils.reset();
  funkin.backend.system.framerate.Framerate.enabled=false;
 }

 static function focusChanged(gained:Bool):Void {
  if(globals!=null) globals.call(gained ? 'focusGained' : 'focusLost');
  if(!CodenameCompat.active) return;
  var name=gained ? 'onFocus' : 'onFocusLost';
  var state:FlxState=FlxG.state;
  if(gameplay!=null && gameplay.parent==state) dispatch(name,[]);
  while(state!=null) {
   var pack=statePacks.get(state);
   if(pack!=null) pack.call(name,[]);
   state=state.subState;
  }
 }

 public static function allowSubstate(game:PlayState,sub:FlxSubState,opening:Bool):Bool {
  if(gameplay==null || gameplay.parent!=game) return true;
  var data=new CodenameEvent();
  data.state=sub;
  data.substate=sub;
  return !event(opening ? 'onSubstateOpen' : 'onSubstateClose',data).cancelled;
 }

 public static function notifyScript(name:String,script:CodenameScript):Void
 {
  if(globals!=null) globals.call(name,[script,'hscript']);
 }

 public static function stateName(state:FlxState):String
 {
  if(Std.isOfType(state,CodenameModState)) return (cast state:CodenameModState).scriptName;
  if(Std.isOfType(state,CodenameModState.CodenameModSubState)) return (cast state:CodenameModState.CodenameModSubState).scriptName;
  return Type.getClassName(Type.getClass(state)).split('.').pop();
 }

 public static function bindState(state:FlxState):CodenameScriptPack
 {
  if(!CodenameCompat.active || state==null) return null;
  var previous=statePacks.get(state);if(previous!=null) return previous;
  var name=stateName(state), pack=new CodenameScriptPack('State:'+name,state);
  statePacks.set(state,pack);
  // Native Codename spelling is PauseSubState / GameOverSubstate.
  var path=CodenameModAssets.script('data/states/'+name);
  if(path!=null) pack.loadFile(path);
  for(file in CodenameModAssets.scripts('data/states/'+name)) pack.loadFile(file);
  state.subStateOpened.add(function(sub:FlxSubState) {
   var subPack=bindState(sub);if(subPack!=null) subPack.postCreate();
   var event=new CodenameEvent();event.state=state;event.substate=sub;
   pack.event('onPostOpenSubState',event);
  });
  state.subStateClosed.add(function(sub:FlxSubState) {
   var event=new CodenameEvent();event.state=state;event.substate=sub;
   pack.event('onPostCloseSubState',event);
  });
  pack.create();return pack;
 }

 public static function stateEvent(state:FlxState,name:String,event:CodenameEvent):CodenameEvent
 {
  var pack=statePacks.get(state);if(pack!=null) pack.event(name,event);
  return event;
 }

 public static function destroyState(state:FlxState):Void
 {
  var pack=statePacks.get(state);if(pack!=null) {pack.destroy();statePacks.remove(state);}
 }

 static function updateStates(state:FlxState,name:String,elapsed:Float):Void
 {
  if(state==null) return;
  if(state.subState==null || state.persistentUpdate)
  {
   var pack=statePacks.get(state);if(pack!=null) pack.call(name,[elapsed]);
  }
  if(state.subState!=null) updateStates(state.subState,name,elapsed);
 }

 public static function beginGameplay(game:PlayState):Void
 {
  endGameplay();gameplay=new CodenameScriptPack('PlayState',game);
  bindState(game);
  if(globals!=null) globals.refreshGameplay(game);
  var state=statePacks.get(game);if(state!=null) state.refreshGameplay(game);
  for(folder in ['songs/'+CodenameCompat.songFolder+'/scripts',
   'songs/'+CodenameCompat.songFolder+'/scripts/'+CodenameCompat.difficulty,'data/charts','songs'])
   for(path in CodenameModAssets.scripts(folder)) gameplay.loadFile(path);
  stage=new CodenameStage(game);
  stageScripts=new CodenameScriptPack('Stage:'+PlayState.curStage,stage);
  stageScripts.publicVariables=gameplay.publicVariables;
  gameplay.set('stage',stage);
  if(globals!=null) globals.set('stage',stage);
  var xml=CodenameModAssets.find('data/stages/'+PlayState.curStage+'.xml');
  var extensions:Array<Dynamic>=xml==null ? [] : CodenameData.stage(File.getContent(xml),CodenameCompat.chart).codenameExtensions;
  var shortLived:Array<CodenameScript>=[];
  function loadExtensions(before:Bool):Void for(info in extensions)
   if(info.loadBefore==before && ((info.filters & (Reflect.getProperty(ClientPrefs.data,'lowQuality')==true ? 1 : 2))!=0))
   {
    var path=CodenameModAssets.script(info.path);
    if(path==null) {CodenameBindings.report(info.path,'extension','Script not found');continue;}
    var script=gameplay.loadFile(path);
    if(script!=null) {script.set('scriptInfo',info);if(info.shortLived) shortLived.push(script);}
   }
  loadExtensions(true);
  var stageFile=CodenameModAssets.script('data/stages/'+PlayState.curStage);
  if(stageFile!=null) stageScripts.loadFile(stageFile);
  stageScripts.set('stage',stage);
  stageScripts.create();
  loadExtensions(false);
  for(script in shortLived) {script.callNative('create');script.callNative('destroy');gameplay.scripts.remove(script);script.destroy();}
  for(type in CodenameData.list(CodenameCompat.chart.noteTypes)) {
   var path=CodenameModAssets.script('data/notes/'+CodenameData.safePath(Std.string(type)));if(path!=null) gameplay.loadFile(path);
  }
  for(event in CodenameData.list(CodenameCompat.chart.events)) {
   var path=CodenameModAssets.script('data/events/'+CodenameData.safePath(Std.string(event.name)));if(path!=null) gameplay.loadFile(path);
  }
  for(actor in CodenameCompat.allCharacters(game)) if(actor!=null)
  {
   var pack=new CodenameScriptPack('Character:'+actor.curCharacter,actor);
   characterPacks.push(pack);
   var path=CodenameModAssets.script('data/characters/'+actor.curCharacter);if(path!=null) pack.loadFile(path);
   pack.create();
  }
  gameplay.create();
 }

 public static function endGameplay():Void
 {
  if(gameplay!=null) gameplay.destroy();gameplay=null;
  if(stageScripts!=null) stageScripts.destroy();stageScripts=null;stage=null;
  for(pack in characterPacks) pack.destroy();characterPacks=[];
  if(globals!=null) globals.refreshGameplay(null);
 }

 public static function importGameplay(path:String):Void
 {
  if(gameplay==null) throw 'Codename gameplay scripts are not initialized';
  gameplay.loadFile(path);
 }

 public static function prepare(name:String,?args:Array<Dynamic>,?game:PlayState):CodenamePreparedCall
 {
  var params:Array<Dynamic>=args==null ? [] : args.copy();
  var event:CodenameEvent=null;
  switch(name)
  {
   case 'onBeatHit': params=[game==null ? 0 : game.curBeat];
   case 'onStepHit': params=[game==null ? 0 : game.curStep];
   case 'onStartCountdown','onPause','onGameOver','onEndSong': event=new CodenameEvent();params=[event];
   case 'onCountdownTick':
    event=new CodenameEvent();event.counter=event.swagCounter=params.length>1 ? params[1] : 0;params=[event];
   case 'goodNoteHitPre','opponentNoteHitPre','goodNoteHit','opponentNoteHit','noteMiss','onSpawnNote':
    event=new CodenameEvent();if(params.length>0) event.note=params[0];
    if(event.note!=null)
    {
     event.direction=event.strumID=event.note.noteData;event.player=event.note.mustPress;
     var lines=CodenameCompat.scriptLines;
     if(lines!=null) event.strumLine=event.note.codenameLine>=0 ? lines.members[event.note.codenameLine] : lines.byRole(event.player ? 1 : 0);
     event.characters=event.strumLine==null ? [] : event.strumLine.characters;
     event.noteType=event.note.noteType;event.healthGain=event.note.hitHealth;
     event.animSuffix=Reflect.getProperty(event.note,'animSuffix');
    }
    params=[event];
   case 'noteMissPress': event=new CodenameEvent();event.direction=params.length>0 ? params[0] : 0;event.ghostMiss=true;params=[event];
   default:
  }
  return {args:params,event:event};
 }

 public static function applyEvent(event:CodenameEvent):Void
 {
  if(event==null || event.note==null) return;
  event.note.hitHealth=event.healthGain;
  if(event.noteSprite!=null) Reflect.setProperty(event.note,'texture',event.noteSprite);
  Reflect.setProperty(event.note,'animSuffix',event.animSuffix);
  Reflect.setProperty(event.note,'codenameEnableCamZooming',event.enableCamZooming);
  if(event.ratingPrefix!=null || event.ratingScale!=null || event.numScale!=null)
   Reflect.setProperty(event.note,'codenameRating',{prefix:event.ratingPrefix,ratingScale:event.ratingScale,ratingAntialiasing:event.ratingAntialiasing,numScale:event.numScale,numAntialiasing:event.numAntialiasing});
  if(event.animCancelled) {event.note.noAnimation=true;Reflect.setProperty(event.note,'noMissAnimation',true);}
 }

 public static function dispatch(name:String,?args:Array<Dynamic>,?exclusions:Array<String>):Dynamic
 {
  if(gameplay==null) return LuaUtils.Function_Continue;
  if(name=='onCreatePost') {gameplay.postCreate();if(stageScripts!=null) stageScripts.postCreate();for(pack in characterPacks) pack.postCreate();return LuaUtils.Function_Continue;}
  if(name=='onDestroy') {endGameplay();return LuaUtils.Function_Continue;}
  var prepared=prepare(name,args,PlayState.instance), native=CodenameScript.callback(name);
  if(name=='onBeatHit' && stage!=null) stage.beatHit(PlayState.instance.curBeat);
  var result:Dynamic=null;
  if(prepared.event!=null)
  {
   gameplay.event(native,prepared.event,exclusions);
   if((name=='goodNoteHitPre' || name=='opponentNoteHitPre') && (!prepared.event.cancelled || prepared.event.continueCalls)) gameplay.event('onNoteHit',prepared.event,exclusions);
   if(!prepared.event.cancelled || prepared.event.continueCalls)
    for(pack in (stageScripts==null ? characterPacks : [stageScripts].concat(characterPacks))) {
     pack.event(native,prepared.event,exclusions);
     if((name=='goodNoteHitPre' || name=='opponentNoteHitPre') && (!prepared.event.cancelled || prepared.event.continueCalls)) pack.event('onNoteHit',prepared.event,exclusions);
     if(prepared.event.cancelled && !prepared.event.continueCalls) break;
    }
   applyEvent(prepared.event);
   if(name=='onSpawnNote') {
    var note:Dynamic=prepared.event.note,animation:Dynamic=Reflect.getProperty(note,'animation');
    if(prepared.event.strumLine!=null) {
     var camera:Dynamic=Reflect.getProperty(prepared.event.strumLine,'camera');
     if(camera!=null) Reflect.setProperty(note,'cameras',[camera]);
    }
    if(animation!=null) {
     var name:String=note.isSustainNote==true ? 'holdend' : 'scroll';
     if(Reflect.callMethod(animation,Reflect.field(animation,'exists'),[name])) Reflect.callMethod(animation,Reflect.field(animation,'play'),[name]);
    }
    event('onPostNoteCreation',prepared.event);
   }
   if(prepared.event.cancelled) result=LuaUtils.Function_Stop;
  }
  else
  {
   result=gameplay.call(native,prepared.args,exclusions);
   if(stageScripts!=null) stageScripts.call(native,prepared.args,exclusions);
   for(pack in characterPacks) pack.call(native,prepared.args,exclusions);
  }
  return result==null ? LuaUtils.Function_Continue : result;
 }

 public static function event(name:String,event:CodenameEvent):CodenameEvent
 {
  var packs:Array<CodenameScriptPack>=[];
  if(gameplay!=null) packs.push(gameplay);
  if(stageScripts!=null) packs.push(stageScripts);
  packs=packs.concat(characterPacks);
  for(pack in packs) {
   if(event.cancelled && !event.continueCalls) break;
   pack.event(name,event);
  }
  return event;
 }

 public static function invoke(name:String,args:Array<Dynamic>):Void
 {
  var packs:Array<CodenameScriptPack>=[];
  if(gameplay!=null) packs.push(gameplay);
  if(stageScripts!=null) packs.push(stageScripts);
  var state=statePacks.get(FlxG.state);if(state!=null) packs.push(state);
  packs=packs.concat(characterPacks);
  for(pack in packs)
  {
   pack.call(name,args);
   var fn=pack.publicVariables.get(name);
   if(Reflect.isFunction(fn)) try Reflect.callMethod(null,fn,args) catch(e:Dynamic) CodenameBindings.report(pack.name,name,e);
  }
  var fn=staticVariables.get(name);
  if(Reflect.isFunction(fn)) try Reflect.callMethod(null,fn,args) catch(e:Dynamic) CodenameBindings.report('static',name,e);
 }

 public static function strumCreated(arrow:objects.StrumNote,line:Int,id:Int):Void {
  var event=new CodenameEvent();event.strum=arrow;event.player=line;event.strumID=id;
  CodenameScripting.event('onStrumCreation',event);
  var animation:Dynamic=Reflect.getProperty(arrow,'animation');
  if(animation!=null) Reflect.callMethod(animation,Reflect.field(animation,'play'),['static']);
  CodenameScripting.event('onPostStrumCreation',event);
 }

 public static function characterEvent(actor:objects.Character,name:String,event:CodenameEvent):CodenameEvent {
  event.characters=[actor];
  for(pack in characterPacks) if(pack.parent==actor) pack.event(name,event);
  return event;
 }

 public static function beat(state:FlxState,beat:Int):Void
 {
  var pack=statePacks.get(state);if(pack!=null) pack.call('beatHit',[beat]);
  if(globals!=null && state==FlxG.state) globals.call('beatHit',[beat]);
 }
 public static function step(state:FlxState,step:Int):Void
 {
  var pack=statePacks.get(state);if(pack!=null) pack.call('stepHit',[step]);
  if(globals!=null && state==FlxG.state) globals.call('stepHit',[step]);
 }
 public static function setGameplay(name:String,value:Dynamic):Void
 {
  if(gameplay!=null) gameplay.set(name,value);
  for(pack in characterPacks) pack.set(name,value);
 }
}

class CodenameGlobalScript
{
 public static var scripts(get,never):CodenameScriptPack;
 static function get_scripts():CodenameScriptPack return CodenameScripting.globals;
 public static function call(name:String,?args:Array<Dynamic>):Dynamic return scripts==null ? null : scripts.call(name,args);
 public static function event(name:String,event:CodenameEvent):CodenameEvent return scripts==null ? event : scripts.event(name,event);
}
#end
