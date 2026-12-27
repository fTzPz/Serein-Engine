package backend.codename;

import flixel.input.keyboard.FlxKey;
import flixel.FlxG;
import backend.ClientPrefs;
import backend.Controls;
#if mobile
import mobile.input.MobileInputManager.ButtonsStates;
#end

/** Live script controls: P1 includes touch/gamepad; P2 has separate saved keyboard binds. */
@:keep class CodenameControls
{
 public static var definitions:Array<Dynamic>=[];
 public var player:Int;
 public function new(player:Int=1) this.player=player;
 public static function mount():Void
 {
  definitions=[];
  var file=CodenameModAssets.find('data/config/controls.xml');
  if(file==null) return;
  definitions=CodenameControlData.read(sys.io.File.getContent(file));
  for(def in definitions) for(p in [1,2]) {
   var key='codename_p'+p+'_'+def.saveName;
   if(ClientPrefs.keyBinds.exists(key)) continue;
   var values:Array<String>=p==1 ? def.p1 : def.p2;
   var keys:Array<FlxKey>=[];
   for(value in values) {
    var code=FlxKey.fromString(value);
    if(code==FlxKey.NONE && value!='NONE') throw 'controls.xml: unknown key '+value;
    keys.push(code);
   }
   ClientPrefs.keyBinds.set(key,keys);
  }
 }
 public static function keyName(name:String,player:Int):String
 {
  for(def in definitions) if(def.name.toLowerCase()==name.toLowerCase()) return 'codename_p'+player+'_'+def.saveName;
  var key=CodenameControlData.action(name);
  return player==2 ? 'p2_'+key : key;
 }
 public function getPressed(name:String):Bool return check(name,0);
 public function getJustPressed(name:String):Bool return check(name,1);
 public function getJustReleased(name:String):Bool return check(name,2);
 public function pressed(name:String):Bool return getPressed(name);
 public function justPressed(name:String):Bool return getJustPressed(name);
 public function justReleased(name:String):Bool return getJustReleased(name);
 function check(name:String,state:Int):Bool
 {
  var key=keyName(name,player),keys=ClientPrefs.keyBinds.get(key);
  if(keys==null) keys=[];
  var result=state==1 ? FlxG.keys.anyJustPressed(keys) : state==2 ? FlxG.keys.anyJustReleased(keys) : FlxG.keys.anyPressed(keys);
  if(result || player==2 || Controls.instance==null) return result;
  var alias = name.toLowerCase();
  if (alias == 'space' || alias == 'dodge' || alias == 'attack') {
   // Respect explicit controls.xml bindings, including separate P2 keys.
   if (key.indexOf('codename_p1_') == 0) {
    #if mobile
    return mobile.backend.MobileControls.check(alias,state == 1 ? JUST_PRESSED : state == 2 ? JUST_RELEASED : PRESSED);
    #else
    return false;
    #end
   }
   return state == 1 ? Controls.instance.justPressed(alias) : state == 2 ? Controls.instance.justReleased(alias) : Controls.instance.pressed(alias);
  }
  var ordinary=CodenameControlData.action(name);
  if(!ClientPrefs.mobileBinds.exists(ordinary) || !ClientPrefs.gamepadBinds.exists(ordinary)) return result;
  return state==1 ? Controls.instance.justPressed(ordinary) : state==2 ? Controls.instance.justReleased(ordinary) : Controls.instance.pressed(ordinary);
 }
}
