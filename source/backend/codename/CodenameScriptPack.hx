package backend.codename;

#if HSCRIPT_ALLOWED
import backend.codename.CodenameScript.CodenameEvent;
using StringTools;

/** A script scope. Public variables belong to this pack; static variables belong to the mod. */
class CodenameScriptPack
{
 public var name:String;
 public var parent:Dynamic;
 public var scripts:Array<CodenameScript>=[];
 public var publicVariables:Map<String,Dynamic>=[];
 public var additionalDefaultVariables:Map<String,Dynamic>=[];
 public var errors:Array<String>=[];
 public var created(default,null):Bool=false;
 public var postCreated(default,null):Bool=false;
 var disposed:Bool=false;
 var disposing:Bool=false;

 public function new(name:String="ScriptPack",?parent:Dynamic)
 {
  this.name=name;this.parent=parent;
  additionalDefaultVariables.set('importScript',importScript);
  additionalDefaultVariables.set('scripts',this);
 }

 public function contains(path:String):Bool return getByPath(path)!=null;
 public function getByPath(path:String):CodenameScript {
  for(script in scripts) if(script.filePath==path) return script;
  return null;
 }
 public function getByName(name:String):CodenameScript {
  for(script in scripts) if(script.fileName==name || haxe.io.Path.withoutDirectory(script.filePath)==name) return script;
  return null;
 }

 // Script.create/fromString returns a parsed script. Attaching it to a pack
 // must not run user code until the caller explicitly requests load().
 public function add(script:CodenameScript):Void insert(scripts.length,script);

 public function insert(pos:Int,script:CodenameScript):Void {
  if(disposed || disposing || script==null || script.interp==null || scripts.contains(script)) return;
  if(parent!=null) script.setParent(parent);
  script.setPublicMap(publicVariables);
  for(name=>value in additionalDefaultVariables) script.set(name,value);
  scripts.insert(pos,script);
 }

 public function remove(script:CodenameScript):Void {
  if(!disposed && !disposing) scripts.remove(script);
 }

 public function load():Void {
  if(disposed || disposing) return;
  for(script in scripts.copy()) {
   if(disposed || disposing) break;
   if(!scripts.contains(script) || script.loaded) continue;
   try script.load() catch(error:Dynamic) {
    scripts.remove(script);
    errors.push(script.filePath+': '+Std.string(error));
    CodenameBindings.report(script.filePath,'load',error);
    script.destroy();
   }
  }
 }

 public function loadFile(path:String):CodenameScript
 {
  if(disposed || disposing || path==null) return null;
  var previous=getByPath(path);if(previous!=null) return previous;
  var script:CodenameScript=null;
  try
  {
   script=new CodenameScript(path,parent,publicVariables,additionalDefaultVariables,true);
   scripts.push(script);
   CodenameScripting.notifyScript('onScriptCreated',script);
   if(disposed || disposing || !scripts.contains(script)) return null;
   script.load();
   if(disposed || disposing || !scripts.contains(script)) return null;
   CodenameScripting.notifyScript('onScriptSetup',script);
   if(disposed || disposing || !scripts.contains(script)) return null;
   if(created) script.callNative('create');
   if(disposed || disposing || !scripts.contains(script)) return null;
   if(postCreated) script.callNative('postCreate');
   return disposed || disposing || !scripts.contains(script) ? null : script;
  }
  catch(error:Dynamic)
  {
   if(script!=null && scripts.remove(script)) script.destroy();
   var message=path+': '+Std.string(error);errors.push(message);
   CodenameBindings.report(path,'load',error);return null;
  }
 }

 public function importScript(path:String):CodenameScript
 {
  var file=CodenameModAssets.script(path);
  if(file==null) throw 'Script not found: '+path;
  var script=loadFile(file);
  if(script==null) throw 'Script failed to load: '+path;
  return script;
 }

 public function create():Void {if(disposed || created) return;created=true;call('create');}
 public function postCreate():Void {if(disposed || postCreated) return;postCreated=true;call('postCreate');}

 public function callOne(name:String,arg:Dynamic):Dynamic return call(name,[arg]);

 public function call(name:String,?args:Array<Dynamic>,?exclusions:Array<String>):Dynamic
 {
  if(disposed) return null;
  var result:Dynamic=null;
  for(script in scripts.copy()) if(!disposed && scripts.contains(script) && script.active && (exclusions==null || !exclusions.contains(script.filePath)))
  {
   var value=script.callNative(name,args);
   if(value!=null && value.returnValue!=null) result=value.returnValue;
  }
  return result;
 }

 public function event(name:String,event:CodenameEvent,?exclusions:Array<String>):CodenameEvent
 {
  if(disposed || event==null) return event;
  for(script in scripts.copy())
  {
   if(disposed) break;
   if(!scripts.contains(script) || !script.active || (exclusions!=null && exclusions.contains(script.filePath))) continue;
   script.callNative(name,[event]);
   if(event.cancelled && !event.continueCalls) break;
  }
  return event;
 }

 public function get(name:String):Dynamic
 {
  if(publicVariables.exists(name)) return publicVariables.get(name);
  for(script in scripts) {var value=script.get(name);if(value!=null) return value;}
  return null;
 }
 public function set(name:String,value:Dynamic):Void for(script in scripts) script.set(name,value);
 public function setParent(parent:Dynamic):Void {
  this.parent=parent;
  for(script in scripts) if(script.interp!=null) script.setParent(parent);
 }
 public function refreshGameplay(game:PlayState):Void for(script in scripts) script.setGameplay(game);
 public function destroy():Void
 {
  if(disposed || disposing) return;
  disposing=true;
  call('destroy');disposed=true;
  for(script in scripts) script.destroy();
  scripts=[];publicVariables.clear();additionalDefaultVariables.clear();parent=null;
 }
}
#end
