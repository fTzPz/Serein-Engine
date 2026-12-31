package backend.codename;

#if HSCRIPT_ALLOWED
import hscript.Expr;
import hscript.Tools;
import hscript.Parser;
import hscript.Interp;
import hscript.Property;
import psychlua.LuaUtils;
import objects.Character;
import objects.Note;
using StringTools;

typedef CodenameCall = { var funName:String; var signature:Dynamic; var returnValue:Dynamic; }

/** Independent hscript-improved instance, configured before executing any mod code. */
@:access(hscript.Interp)
@:access(states.PlayState)
class CodenameScript
{
 public var filePath:String;
 public var fileName(default,null):String;
 public var extension(default,null):String;
 public var path(get,never):String;
 inline function get_path():String return filePath;
 public var origin(get,never):String;
 inline function get_origin():String return sourceOrigin;
 var sourceOrigin:String;
 public var nativeOwner:Dynamic;
 public var gameState:PlayState;
 public var lines:CodenameLines;
 public var interp:CodenameInterp;
 public var parser:Parser;
 public var active:Bool=true;
 public var loaded(default,null):Bool=false;
 var failed:Map<String,Bool>=[];
 var imported:Map<String,Bool>=[];
 var expression:Expr;

 public function new(file:String,?parent:Dynamic,?publicMap:Map<String,Dynamic>,?defaults:Map<String,Dynamic>,manualRun:Bool=false,?sourceCode:String)
 {
  filePath=file;
  nativeOwner=parent==null && publicMap==null ? CodenameBindings.currentState() : parent;
  gameState=CodenameBindings.currentGame();
  interp=new CodenameInterp();interp.gameState=gameState;interp.scriptObject=nativeOwner;
  interp.staticVariables=CodenameScripting.staticVariables;
  if(publicMap!=null) interp.publicVariables=publicMap;
  interp.allowStaticVariables=interp.allowPublicVariables=true;
  parser=createParser();
  CodenameBindings.prepare(this);
  set('__script__',this);
  if(Std.isOfType(nativeOwner,Character)) {
   set('playAnim',CodenameInterp.characterAnimation(nativeOwner));
   set('isAnimFinished',function() return Reflect.callMethod(nativeOwner,Reflect.field(nativeOwner,'isAnimationFinished'),[]));
  }
  set('disableScript',function() {active=false;});
  set('release',#if debug false #else true #end);
  set('debug',#if debug true #else false #end);
  set('this',nativeOwner);
  set('controls',new CodenameControls(1));
  set('controlsP1',new CodenameControls(1));set('controlsP2',new CodenameControls(2));
  property('state',function() return CodenameBindings.currentState());
  property('game',function() return CodenameBindings.currentGame());
  property('curCameraTarget',function() return CodenameCompat.cameraTarget,function(v) {
   CodenameCompat.cameraTarget=Std.int(v);
   var game=CodenameBindings.currentGame();if(game!=null) game.isCameraOnForcedPos=false;return v;
  });
  for(name=>field in ['scrollSpeed'=>'songSpeed','misses'=>'songMisses','accuracy'=>'ratingPercent','camZoomingStrength'=>'camZoomingMult',
   'curBeatFloat'=>'curDecBeat','curStepFloat'=>'curDecStep','camZoomingInterval'=>'camZoomingInterval'])
   property(name,function() { var game=CodenameBindings.currentGame();return game==null ? null : Reflect.getProperty(game,field); },
    function(v) {var game=CodenameBindings.currentGame();if(game!=null) Reflect.setProperty(game,field,v);return v;});
  setGameplay(gameState);
  for(name=>field in ['gameOverSong'=>'loopSoundName','lossSFX'=>'deathSoundName','retrySFX'=>'endSoundName'])
   property(name,function() return Reflect.getProperty(Type.resolveClass('substates.GameOverSubstate'),field),
    function(value) {Reflect.setProperty(Type.resolveClass('substates.GameOverSubstate'),field,value);return value;});
  interp.importFailedCallback=function(parts:Array<String>,?alias:String):Bool {
   var key=parts.join('/');
   for(prefix in ['source/',''])
   {
    var path=CodenameModAssets.script(prefix+key);
    if(path==null) continue;
    if(imported.exists(path)) return true;
    imported.set(path,true);
    try {
     var parser=createParser();
     var source=CodenameScriptSource.read(path);
     // The upstream preprocessor needs a line ending after a final #end.
     var ast=parser.parseString(source.code+'\n',source.origin);
     interp.expr(ast);
    } catch(error:Dynamic) {
     imported.remove(path);
     throw error;
    }
    if(alias!=null && interp.customClasses.exists(parts[parts.length-1]))
     interp.customClasses.set(alias,interp.customClasses.get(parts[parts.length-1]));
    return true;
   }
   return false;
  };
  if(defaults!=null) for(name=>value in defaults) set(name,value);
  var source=sourceCode==null ? CodenameScriptSource.read(file) : CodenameScriptSource.decode(sourceCode,file);
  sourceOrigin=source.origin;fileName=source.name;extension=haxe.io.Path.extension(source.name).toLowerCase();
  expression=parser.parseString(source.code+'\n',source.origin);
  imported.set(file,true);
  if(!manualRun) load();
 }

 static function createParser():Parser
 {
  var parser=new Parser();parser.allowTypes=parser.allowMetadata=parser.allowJSON=parser.allowRegex=true;
  parser.preprocessorValues=[
   'windows'=>#if windows true #else false #end,'linux'=>#if linux true #else false #end,
   'mac'=>#if mac true #else false #end,'macos'=>#if mac true #else false #end,
   'android'=>#if android true #else false #end,'ios'=>#if ios true #else false #end,
   'html5'=>#if html5 true #else false #end,'mobile'=>#if mobile true #else false #end,
   'desktop'=>#if (windows || linux || mac || eval || neko) true #else false #end,
   'sys'=>#if sys true #else false #end,'cpp'=>#if cpp true #else false #end,'neko'=>#if neko true #else false #end,
   'HSCRIPT_ALLOWED'=>true,'CODENAME_ENGINE'=>true,'CODENAME_ADAPTER'=>true,'PSYCH_ENGINE'=>true,
   'MOD_SUPPORT'=>true,'MODS_ALLOWED'=>true,'VIDEOS_ALLOWED'=>#if VIDEOS_ALLOWED true #else false #end
  ];
  return parser;
 }

 public function setGameplay(game:PlayState):Void
 {
  gameState=game;interp.gameState=game;
  if(game==null || CodenameCompat.chart==null) {lines=null;for(name in ['SONG','strumLines','cpuStrums','playerStrums','player','opponent','stage']) set(name,null);return;}
  if(CodenameCompat.scriptLines==null) CodenameCompat.scriptLines=new CodenameLines(game);
  lines=CodenameCompat.scriptLines;
  set('SONG',CodenameCompat.chart);set('strumLines',lines);
  set('accFormat',null);
  property('updateIconPositions',function() return Reflect.getProperty(gameState,'updateIconsPosition'),
   function(value) {Reflect.setProperty(gameState,'updateIconsPosition',value);return value;});
  property('events',function() return CodenameCompat.chart==null ? [] : CodenameCompat.chart.events);
  property('downscroll',function() return Reflect.field(ClientPrefs.data,'downScroll')==true,
   function(value) {Reflect.setField(ClientPrefs.data,'downScroll',value==true);return value;});
  property('botplay',function() return Reflect.getProperty(gameState,'cpuControlled'),
   function(value) {Reflect.setProperty(gameState,'cpuControlled',value);return value;});
  property('inst',function() return Reflect.getProperty(Type.resolveClass('flixel.FlxG'),'sound')==null ? null : Reflect.getProperty(Reflect.getProperty(Type.resolveClass('flixel.FlxG'),'sound'),'music'));
  property('maxHealth',function() {var bar:Dynamic=Reflect.getProperty(gameState,'healthBar');return bar==null ? 2.0 : Reflect.getProperty(bar,'bounds').max;});
  set('cpuStrums',lines.byRole(0));set('playerStrums',lines.byRole(1));set('player',lines.byRole(1));set('opponent',lines.byRole(0));
  // Stage and character scripts keep their native owner while seeing live gameplay fields.
  if(nativeOwner!=game) for(field in Type.getInstanceFields(Type.getClass(game)))
   if(!interp.variables.exists(field) && (nativeOwner==null || !Reflect.hasField(nativeOwner,field)))
    property(field,function() return gameState==null ? null : Reflect.getProperty(gameState,field),
     function(value) {if(gameState!=null) Reflect.setProperty(gameState,field,value);return value;});
  set('curStage',Reflect.field(PlayState,'curStage'));
  set('difficulty',CodenameCompat.difficulty);set('curDifficulty',PlayState.storyDifficulty);
  set('stage',CodenameScripting.stage==null ? new CodenameStage(game) : CodenameScripting.stage);
 }

 public function property(name:String,getter:Void->Dynamic,?setter:Dynamic->Dynamic):Void {
  set('get_'+name,getter);
  set('set_'+name,setter==null ? function(value:Dynamic):Dynamic {throw 'Read-only Codename property: '+name;} : setter);
  set(name,new Property(name,null,AGet,ASet,true,false,interp));
 }

 public function load():Void
 {
  if(loaded || interp==null) return;
  interp.execute(expression);loaded=true;
  callNative('new');
  if(failed.exists('new')) throw 'Codename constructor failed: '+filePath;
 }
 public function setPublicMap(values:Map<String,Dynamic>):Void {
  if(interp==null || values==null) return;
  interp.publicVariables=values;
  interp.invalidateCache();
 }

 public function setParent(parent:Dynamic):CodenameScript {
  nativeOwner=parent;
  if(interp==null) return this;
  interp.scriptObject=parent;set('this',parent);interp.invalidateCache();
  return this;
 }
 public function set(name:String,value:Dynamic):Void { if(interp!=null) { interp.variables.set(name,value);interp.invalidateCache(); } }
 public function get(name:String):Dynamic return interp==null ? null : interp.resolve(name,false);
 public function exists(name:String):Bool return interp!=null && interp.variables.exists(name);
 public function hasCallback(name:String):Bool return exists(callback(name)) || ((name=='goodNoteHitPre' || name=='opponentNoteHitPre') && exists('onNoteHit'));

 public static function callback(name:String):String return switch(name)
 {
  case 'onCreate':'create';case 'onCreatePost':'postCreate';case 'onUpdate':'update';case 'onUpdatePost':'postUpdate';
  case 'onBeatHit':'beatHit';case 'onStepHit':'stepHit';case 'onDestroy':'destroy';case 'onEndSong':'onSongEnd';
  case 'onPause':'onGamePause';case 'onResume':'onGameResume';case 'onCountdownStarted':'onPostStartCountdown';case 'onCountdownTick':'onCountdown';
  case 'goodNoteHitPre':'onPlayerHit';case 'opponentNoteHitPre':'onDadHit';case 'goodNoteHit','opponentNoteHit':'onPostNoteHit';
  case 'noteMiss','noteMissPress':'onPlayerMiss';case 'onSpawnNote':'onNoteCreation';default:name;
 };

 public static final diagnostics = serein.scripting.ScriptDiagnostics.session;

 public function callOne(name:String,arg:Dynamic):Dynamic {
  var result=callNative(name,[arg]);
  return result==null ? null : result.returnValue;
 }

 public function callNative(name:String,?args:Array<Dynamic>):CodenameCall
 {
  if(!active || interp==null || !exists(name) || failed.exists(name)) return null;
  var fn=interp.variables.get(name);
  if(!Reflect.isFunction(fn)) return null;
  // A failed callback must not leave the interpreter inside its local scope.
  var locals=interp.locals, depth=interp.depth, declared=interp.declared.copy(), inTry=interp.inTry;
  var start=diagnostics.begin();
  try {
   var result:CodenameCall={funName:name,signature:fn,returnValue:Reflect.callMethod(null,fn,args==null ? [] : args)};
   diagnostics.finish('codename',filePath,name,start);
   return result;
  }
  catch(error:Dynamic)
  {
   diagnostics.report('codename',filePath,name,error);
   diagnostics.finish('codename',filePath,name,start);
   if(interp==null) return null;
   interp.locals=locals;interp.depth=depth;interp.declared=declared;interp.inTry=inTry;
   interp.returnValue=null;interp.invalidateCache();failed.set(name,true);
   CodenameBindings.report(filePath,name,error);return null;
  }
 }

 /** Standalone bridge retained for scripts loaded explicitly through the Psych API. */
 public function call(name:String,?args:Array<Dynamic>):CodenameCall
 {
  var prepared=CodenameScripting.prepare(name,args,gameState);
  var result=callNative(callback(name),prepared.args);
  if((name=='goodNoteHitPre' || name=='opponentNoteHitPre') && (prepared.event==null || !prepared.event.cancelled || prepared.event.continueCalls)) {
   var both=callNative('onNoteHit',prepared.args);if(both!=null) result=both;
  }
  CodenameScripting.applyEvent(prepared.event);
  if(prepared.event!=null && prepared.event.cancelled) return {funName:name,signature:null,returnValue:LuaUtils.Function_Stop};
  return result;
 }

 public function destroy():Void
 {
  active=false;loaded=false;
  if(interp!=null) {interp.variables.clear();interp.scriptObject=null;interp.gameState=null;}
  interp=null;parser=null;expression=null;nativeOwner=null;gameState=null;lines=null;
  failed.clear();imported.clear();
 }
}

class CodenameEvent
{
 public var cancelled:Bool=false;
 public var continueCalls:Bool=true;
 public var data:Dynamic={};
 public var animCancelled:Bool=false;
 public var animSuffix:String='';
 public var note:Note;
 public var event:Dynamic;
 var eventName:String;
 var eventParams:Array<Dynamic>;
 public var name(get,set):String;
 function get_name():String return event==null ? eventName : event.name;
 function set_name(value:String):String {if(event!=null) event.name=value;return eventName=value;}
 public var params(get,set):Array<Dynamic>;
 function get_params():Array<Dynamic> return event==null ? eventParams : event.params;
 function set_params(value:Array<Dynamic>):Array<Dynamic> {if(event!=null) event.params=value;return eventParams=value;}
 public var direction:Int=0;
 public var strumID:Int=0;
 public var strumLine:CodenameLine;
 public var noteType:String='';
 public var noteSprite:String;
 public var characters:Array<Character>=[];
 public var player:Dynamic=false;
 public var strum:objects.StrumNote;
 public var enableCamZooming:Bool=true;
 public var ratingPrefix:String;
 public var ratingScale:Null<Float>;
 public var ratingAntialiasing:Null<Bool>;
 public var numScale:Null<Float>;
 public var numAntialiasing:Null<Bool>;
 public var soundPath:String;
 public var spritePath:String;
 public var sprite:Dynamic;
 public var sound:Dynamic;
 public var scale:Float=1;
 public var volume:Float=0.6;
 public var antialiasing:Bool=true;
 public var ghostMiss:Bool=false;
 public var healthGain:Float=0.023;
 public var ratingSuffix:String='';
 public var swagCounter:Int=0;
 public var counter:Int=0;
 public var state:Dynamic;
 public var substate:Dynamic;
 public function new() {}
 public function cancel(continueCalls:Bool=true):Void preventDefault(continueCalls);
 public function preventDefault(continueCalls:Bool=false):Void {cancelled=true;this.continueCalls=continueCalls;}
 public function cancelAnim():Void {animCancelled=true;if(note!=null) note.noAnimation=true;}
}

class CodenameInterp extends Interp
{
 public var gameState:PlayState;
 public static function characterAnimation(actor:Dynamic):Dynamic return Reflect.makeVarArgs(function(args:Array<Dynamic>) {
  var context=args.length>2 ? args[2] : null;
  var reverse=Std.isOfType(context,Bool) ? context==true : args.length>3 && args[3]==true;
  var frame=Std.isOfType(context,Bool) ? (args.length>3 ? args[3] : 0) : (args.length>4 ? args[4] : 0);
  Reflect.callMethod(actor,Reflect.field(actor,'playAnim'),[args[0],args.length>1 && args[1]==true,reverse,frame]);
  return null;
 });
 override function get(object:Dynamic,field:String):Dynamic {
  if(Std.isOfType(object,CodenameScript) && field=='call') return function(name:String,?args:Array<Dynamic>):Dynamic {
   var result=(cast object:CodenameScript).callNative(name,args);
   return result==null ? null : result.returnValue;
  };
  if(field=='play' && object!=null && Type.getClassName(Type.getClass(object))=='flixel.system.frontEnds.SoundFrontEnd')
   return Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic {
    if(args.length==0) throw 'Sound.play requires an asset';
    var sixth=args.length>5 ? args[5] : null;
    var pitch=Std.isOfType(sixth,Float) ? (cast sixth:Float) : 1.0;
    var callback=Reflect.isFunction(sixth) ? sixth : args.length>6 ? args[6] : null;
    if(callback!=null && !Reflect.isFunction(callback)) throw 'Invalid Sound.play completion callback';
    if(!Math.isFinite(pitch) || pitch<=0) throw 'Invalid Sound.play pitch: '+pitch;
    var sound=Reflect.callMethod(object,Reflect.field(object,'play'),[args[0],
     args.length>1 ? args[1] : 1.0,args.length>2 ? args[2] : false,
     args.length>3 ? args[3] : null,args.length>4 ? args[4] : true,callback]);
    if(sound!=null && Std.isOfType(sixth,Float)) Reflect.setProperty(sound,'pitch',pitch);
    return sound;
   });
  if(field=='insert' && object!=null && Type.getClassName(Type.getClass(object))=='flixel.system.frontEnds.CameraFrontEnd')
   return function(camera:Dynamic,index:Int,defaultDrawTarget:Bool=true):Dynamic {
    Reflect.callMethod(object,Reflect.field(object,'add'),[camera,defaultDrawTarget]);
    var list:Array<Dynamic>=Reflect.getProperty(object,'list');list.remove(camera);
    index=Std.int(Math.max(0,Math.min(index,list.length)));list.insert(index,camera);
    for(i in 0...list.length) Reflect.setProperty(list[i],'ID',i);
    var sprite:Dynamic=Reflect.getProperty(camera,'flashSprite'),parent:Dynamic=Reflect.getProperty(sprite,'parent');
    if(parent!=null && index+1<list.length) {
     var next:Dynamic=Reflect.getProperty(list[index+1],'flashSprite');
     var childIndex=Reflect.callMethod(parent,Reflect.field(parent,'getChildIndex'),[next]);
     Reflect.callMethod(parent,Reflect.field(parent,'setChildIndex'),[sprite,childIndex]);
    }
    return camera;
   };
  if(field=='tween' || field=='resolveGroup') {
   var name:String=null;try name=Type.getClassName(cast object) catch(error:Dynamic) {}
   if(field=='resolveGroup' && name=='flixel.group.FlxTypedGroup')
    return function(item:Dynamic):Dynamic return CodenameSpriteTools.owner(item,CodenameBindings.currentState());
   if(field=='tween' && name=='flixel.tweens.FlxTween') return function(target:Dynamic,fields:Dynamic,duration:Float=1,?options:Dynamic):Dynamic {
    var shader=Type.resolveClass('backend.codename.CodenameShader');
    if(shader!=null && Std.isOfType(target,shader))
     return Reflect.callMethod(shader,Reflect.field(shader,'tweenUniforms'),[target,fields,duration,options]);
    return Reflect.callMethod(object,Reflect.field(object,'tween'),[target,fields,duration,options]);
   };
  }
  if(Std.isOfType(object,CodenameControls)) {
   var input:CodenameControls=cast object;
   if(field==field.toUpperCase()) {
    if(['ACCEPT','BACK','PAUSE','RESET','SWITCHMOD','CHANGE_MODE'].contains(field)) return input.getJustPressed(field);
    if(field.endsWith('_P')) return input.getJustPressed(field.substr(0,field.length-2));
    if(field.endsWith('_R')) return input.getJustReleased(field.substr(0,field.length-2));
    return input.getPressed(field);
   }
  }
  if(object==PlayState) switch(field) {
   case 'SONG': if(CodenameCompat.chart!=null) return CodenameCompat.chart;
   case 'difficulty': return CodenameCompat.difficulty;
   case 'variation': return null;
   default:
  }
  var objectClass=object==null ? null : Type.getClass(object);
  var shaderTarget=false;
  if(field=='addShader' || field=='removeShader') while(objectClass!=null) {
   var name=Type.getClassName(objectClass);
   if(name=='flixel.FlxGame' || name=='flixel.FlxCamera') {shaderTarget=true;break;}
   objectClass=Type.getSuperClass(objectClass);
  }
  if(shaderTarget) {
   return function(shader:Dynamic):Void {
    var filters:Array<Dynamic>=Reflect.getProperty(object,'filters');
    if(filters==null) filters=[];
    if(field=='addShader') {
     if(Std.isOfType(object,flixel.FlxCamera)) filters.push(new backend.RuntimeShaderFilter(cast shader,cast object));
     else {
      var filterClass=Type.resolveClass('openfl.filters.ShaderFilter');
      filters.push(Type.createInstance(filterClass,[shader]));
     }
    } else filters=filters.filter(filter->Reflect.getProperty(filter,'shader')!=shader);
    if(Reflect.isFunction(Reflect.field(object,'setFilters')))
     Reflect.callMethod(object,Reflect.field(object,'setFilters'),[filters]);
    else Reflect.setProperty(object,'filters',filters);
   };
  }
  if(Std.isOfType(object,Character)) {
   if(field=='playAnim') return characterAnimation(object);
   if(field=='isAnimFinished') field='isAnimationFinished';
  }
  if(Std.isOfType(object,PlayState) && field=='remove') return function(item:Dynamic,splice:Bool=false):Dynamic {
   var state:PlayState=cast object;
   var bar:Dynamic=Reflect.getProperty(state,'healthBar');
   if(bar!=null && item==Reflect.getProperty(bar,'bg')) Reflect.setProperty(item,'visible',false);
   return Reflect.callMethod(state,Reflect.field(state,'remove'),[item,splice]);
  };
  if(Std.isOfType(object,psychlua.ModchartSprite) && field=='playAnim') return characterAnimation(object);
  if(Std.isOfType(object,flixel.FlxSprite) && Reflect.field(object,field)==null) {
   var method=CodenameSpriteTools.method(cast object,field);
   if(method!=null) return method;
  }
  return super.get(object,field);
 }
 override public function resolve(id:String,doException:Bool=true,allowProperty:Bool=true):Dynamic
 {
  if(!varExists(id) && (locals.get(id)==null) && gameState!=null && gameState.variables.exists(id))
   return gameState.variables.get(id);
  return super.resolve(id,doException,allowProperty);
 }
 override public function expr(e:Expr):Dynamic
 {
  switch(Tools.expr(e))
  {
   case EImport(path,alias,false):
    var value=CodenameBindings.importAlias(path);
    if(value!=null) {variables.set(alias==null ? path.split('.').pop() : alias,value);invalidateCache();return null;}
   default:
  }
  return super.expr(e);
 }
}

class CodenameLines
{
 public var members:Array<CodenameLine> = [];
 public var length(get,never):Int;
 function get_length():Int return members.length;
 public function iterator():Iterator<CodenameLine> return members.iterator();
 public function new(game:PlayState)
 {
  var chart = CodenameCompat.chart;
  if (CodenameData.nativeChart(chart))
   for (i in 0...CodenameData.list(chart.strumLines).length) members.push(new CodenameLine(game, i, Std.int(CodenameData.number(chart.strumLines[i].type))));
  else { members.push(new CodenameLine(game,0,0)); members.push(new CodenameLine(game,1,1)); members.push(new CodenameLine(game,2,2)); }
 }
 public function byRole(role:Int):CodenameLine { for (line in members) if (line.role == role) return line; return null; }
}

class CodenameLine
{
 public var camera(get,set):Dynamic;
 var lineCamera:Dynamic;
 function get_camera():Dynamic return lineCamera==null ? Reflect.getProperty(game,'camNotes') : lineCamera;
 function set_camera(value:Dynamic):Dynamic {
  lineCamera=value;
  for(arrow in members) Reflect.setProperty(arrow,'cameras',[value]);
  var noteGroup:Dynamic=Reflect.getProperty(game,'notes');
  if(noteGroup!=null) for(note in (cast Reflect.getProperty(noteGroup,'members'):Array<Dynamic>))
   if(note!=null && Reflect.getProperty(note,'codenameLine')==ID) Reflect.setProperty(note,'cameras',[value]);
  return value;
 }
 public var ID:Int;
 public var role:Int;
 public var cpu(get,set):Bool;
 public var opponentSide(get,never):Bool;
 function get_opponentSide():Bool return role==0;
 function get_cpu():Bool return CodenameRuntime.inputPlayer(ID)==0;
 function set_cpu(value:Bool):Bool {var line=CodenameRuntime.getLine(ID);if(line!=null) line.data.inputPlayer=value ? 0 : 1;return value;}
 public var controls(get,never):CodenameControls;
 function get_controls():CodenameControls return new CodenameControls(CodenameRuntime.inputPlayer(ID)==2 ? 2 : 1);
 public var characters:Array<Character>;
 public var data:Dynamic;
 public var strumScale(get,set):Float;
 function get_strumScale():Float return CodenameData.number(data.strumScale,1);
 function set_strumScale(value:Float):Float {data.strumScale=value;return value;}
 public var notes(get,never):CodenameLineNotes;
 function get_notes():CodenameLineNotes return new CodenameLineNotes(game,ID);
 public var visible(get,set):Bool;
 function get_visible():Bool { var line=CodenameCompat.lineInfo(ID); return line==null ? true : line.visible; }
 function set_visible(value:Bool):Bool
 {
  var line=CodenameCompat.lineInfo(ID);
  if(line!=null) line.visible=value;
  else for(arrow in members) if(arrow!=null) arrow.visible=value;
  return value;
 }
 public var scrollSpeed(get,set):Float;
 function get_scrollSpeed():Float { var line=CodenameCompat.lineInfo(ID);return line==null || line.scrollSpeed<=0 ? game.songSpeed : line.scrollSpeed; }
 function set_scrollSpeed(value:Float):Float { var line=CodenameCompat.lineInfo(ID);if(line!=null) line.scrollSpeed=value;return value; }
 var game:PlayState;
 public var members(get,never):Array<objects.StrumNote>;
 function get_members():Array<objects.StrumNote> return CodenameCompat.lineStrums(game,ID,role);
 public var length(get,never):Int;
 function get_length():Int return members.length;
 public function new(game:PlayState,id:Int,role:Int)
 {
  this.game=game; ID=id; this.role=role;
  data=CodenameData.nativeChart(CodenameCompat.chart) ? CodenameCompat.chart.strumLines[id] : {};
  characters=CodenameCompat.lineCharacters(game,id,role);
  if(CodenameData.nativeChart(CodenameCompat.chart) && CodenameData.list(CodenameCompat.chart.strumLines[id].characters).length==0) characters=[];
 }
 public function forEach(fn:objects.StrumNote->Void, ?recurse:Bool = false):Void for (spr in members) if (spr!=null) fn(spr);
 public function addHealth(amount:Float):Void game.health+=amount;
 public function forEachAlive(fn:objects.StrumNote->Void, ?recurse:Bool = false):Void for (spr in members) if (spr!=null && spr.alive) fn(spr);
}

class CodenameLineNotes
{
 var game:PlayState;
 var id:Int;
 public var members(get,never):Array<Note>;
 function get_members():Array<Note>
 {
  var group:Dynamic=Reflect.getProperty(game,'notes');
  var all:Array<Note>=group==null ? [] : group.members;
  return all.filter(note->note!=null && note.codenameLine==id);
 }
 public function new(game:PlayState,id:Int) {this.game=game;this.id=id;}
 public function forEach(fn:Note->Void,?recurse:Bool=false):Void for(note in members) fn(note);
 public function iterator():Iterator<Note> return members.iterator();
}
#end
