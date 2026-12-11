package backend.codename;

import flixel.FlxState;

/** Apply native redirects before a built-in state can create/deactivate a mod.
 * Flixel 5.6 stores a NextState factory rather than Codename's _requestedState. */
@:access(flixel.FlxGame)
class CodenameStateRouting
{
 static var initialized=false;
 public static function init():Void {
  if(initialized) return;initialized=true;
  FlxG.signals.preStateSwitch.add(function() {
   if(!CodenameCompat.active || FlxG.game==null || FlxG.game._nextState==null) return;
   var next=FlxG.game._nextState;
   FlxG.game._nextState=()->redirect(next.createInstance());
  });
 }
 public static function startup():FlxState {
  if(!CodenameModConfig.current.redirects.exists('TitleState')) return null;
  return resolve('TitleState');
 }
 public static function redirect(state:FlxState):FlxState {
  if(state==null || !CodenameCompat.active || Std.isOfType(state,CodenameModState)) return state;
  var name=Type.getClassName(Type.getClass(state)).split('.').pop();
  return CodenameModConfig.current.redirects.exists(name) ? resolve(name) : state;
 }
 static function resolve(name:String):FlxState {
  var seen:Map<String,Bool>=[];
  while(CodenameModConfig.current.redirects.exists(name)) {
   if(seen.exists(name)) throw 'Circular Codename state redirect: '+name;
   seen.set(name,true);
   var target=CodenameModConfig.current.redirects.get(name);
   // Native mods usually name data/states scripts, including nested folders.
   var script=CodenameModAssets.script('data/states/'+CodenameData.safePath(target));
   if(script!=null) return new CodenameModState(target);
   var short=target.split('.').pop();
   if(short!=name && CodenameModConfig.current.redirects.exists(short)) {name=short;continue;}
   throw 'Missing Codename state script: data/states/'+target;
  }
  throw 'Missing Codename state redirect: '+name;
 }
}
