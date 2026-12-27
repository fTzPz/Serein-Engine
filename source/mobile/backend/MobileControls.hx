package mobile.backend;

import flixel.input.touch.FlxTouch;
import mobile.objects.Hitbox;
import mobile.objects.TouchButton;
import mobile.input.MobileInputManager;
import mobile.input.MobileInputManager.ButtonsStates;
import mobile.input.MobileInputID;

/** Updates P-Slice controls once per frame, before gameplay polls the lane inputs. */
class MobileControls
{
 public static var manager:MobileInputManager;
 public static var gameplay(default,null):Bool=false;
 static var camera:FlxCamera;
 static var frame:Int=-1;
 static var screen:flixel.FlxState;
 static var leaf:flixel.FlxState;
 static var suspended:Array<{control:flixel.FlxBasic,active:Bool,visible:Bool}> = [];
 static var menuPad:Dynamic;
 static var perf:FlxText;
 static var elapsedTotal:Float=0;
 static var elapsedFrames:Int=0;
 static var keyboard:VirtualKeyboard=new VirtualKeyboard();
 static var stats:debug.PerformanceStats=new debug.PerformanceStats();
 static var lastFrameTime:Float=0;
 static var menuVisibility=new MenuControlVisibility();
 static var mapping:Map<String,MobileInputID>=[
  'ui_left'=>LEFT,'ui_down'=>DOWN,'ui_up'=>UP,'ui_right'=>RIGHT,
  'note_left'=>NOTE_LEFT,'note_down'=>NOTE_DOWN,'note_up'=>NOTE_UP,'note_right'=>NOTE_RIGHT,
  'accept'=>A,'back'=>B,'pause'=>P,'character_select'=>C,'import_mod'=>I,'refresh_mods'=>R,'codename_settings'=>S
 ];
 public static function install():Void
 {
  FlxG.signals.postStateSwitch.add(function() {releaseKeys();screen=null;leaf=null;menuPad=null;manager=null;camera=null;perf=null;suspended=[];frame=-1;lastFrameTime=0;});
  FlxG.inputs.add(new MobileFrameInput());
  FlxG.signals.postUpdate.add(refresh);
 }
 static var sampling = false;
 public static function advance():Void {
  frame=-1;
  sampling=true;
  refresh();
  sampling=false;
 }
 public static function releaseKeys():Void
 {
  if (PlayState.instance != null) PlayState.instance.extraInput.clear();
  keyboard.releaseAll(sendKey);
 }
 static function sendKey(key:Int,down:Bool):Void
 {
  FlxG.stage.dispatchEvent(new openfl.events.KeyboardEvent(down ? openfl.events.KeyboardEvent.KEY_DOWN : openfl.events.KeyboardEvent.KEY_UP,true,false,0,key,0,false,false,key==16 || FlxG.keys.pressed.SHIFT));
 }
 static function extraKey(id:MobileInputID,name:String,desired:Map<Int,Bool>):Void
 {
  var key:Int=flixel.input.keyboard.FlxKey.fromString(name);
  var down=manager.checkStatus(id,PRESSED);
  VirtualKeyboard.combine(desired,key,down);
 }
 public static function ownsMenuTouch(touch:FlxTouch):Bool
 {
  refresh();
  if(gameplay) return false;
  var nativePad:mobile.objects.TouchPad=Reflect.field(leaf,'touchPad');
  if(nativePad!=null) {
   var point=touch.getScreenPosition(nativePad.camera,FlxPoint.weak());
   if(backend.ui.MenuTouchStyle.ownsPoint(nativePad,point.x,point.y)) return true;
  }
  if(manager==null) return false;
  var p=touch.getScreenPosition(camera,FlxPoint.weak());
  for(b in manager.members) if(b!=null && b.exists && b.visible && p.x>=b.x && p.x<b.x+b.width && p.y>=b.y && p.y<b.y+b.height) return true;
  return false;
 }
 public static function ownsGameplayPoint(x:Float,y:Float):Bool
 {
  if(PlayState.instance != null && backend.ui.MenuTouchStyle.ownsPoint(PlayState.instance.touchPad,x,y)) return true;
  if(manager != null) for(button in manager.members)
   if(button != null && button.exists && button.visible && x>=button.x && x<button.x+button.width && y>=button.y && y<button.y+button.height) return true;
  return false;
 }
 static function syncNativeVisibility(play:Bool):Void
 {
  var current=currentLeaf();
  var wanted:Array<MobileInputManager>=[];
  var node=FlxG.state;
  while(node!=null) {
   if(node!=current) {
    var pad:mobile.objects.TouchPad=Reflect.field(node,'touchPad');
    if(pad!=null && wanted.indexOf(pad)<0) wanted.push(pad);
   }
   if(node!=current || (Std.isOfType(node,PlayState) && !play)) {
    var controls:mobile.objects.IMobileControls=Reflect.field(node,'mobileControls');
    if(controls!=null && controls.instance!=null && wanted.indexOf(controls.instance)<0) wanted.push(controls.instance);
   }
   node=node.subState;
  }
  for(entry in suspended.copy()) if(wanted.indexOf(cast entry.control)<0 || !entry.control.exists) {
   if(entry.control.exists) {entry.control.active=entry.active;entry.control.visible=entry.visible;}
   suspended.remove(entry);
  }
  for(control in wanted) {
   var known=false;
   for(entry in suspended) if(entry.control==control) {known=true;break;}
   if(!known) {
    suspended.push({control:control,active:control.active,visible:control.visible});
    for(button in control.members) if(button!=null) button.cancelPress();
   }
   control.active=false;control.visible=false;
  }
 }
 public static function ownsUITouch(touch:FlxTouch):Bool
 {
  if(!gameplay) return false;
  var p=touch.getScreenPosition(camera,FlxPoint.weak());
  return ownsGameplayPoint(p.x,p.y);
 }
 public static function check(key:String,state:ButtonsStates):Bool
 {
  refresh();
  if (gameplay && PlayState.instance != null) {
   var bit = switch(key) {case 'space', 'dodge': 1; case 'attack': 2; default: 0;};
   if (bit != 0) {
    var extra = PlayState.instance.extraInput;
    return switch(state) {
     case JUST_PRESSED: (extra.pressed & bit) != 0;
     case JUST_RELEASED: (extra.released & bit) != 0;
     case PRESSED: (extra.down & bit) != 0;
     case RELEASED: (extra.down & bit) == 0;
     default: false;
    }
   }
  }
  return manager!=null && mapping.exists(key) && manager.checkStatus(mapping.get(key),state);
 }
 static function currentLeaf():flixel.FlxState
 {
  var s=FlxG.state;
  while(s!=null && s.subState!=null) s=s.subState;
  return s;
 }
 public static function refresh():Void
 {
  if(FlxG.state==null) return;
  var current=currentLeaf();
  var play=Std.isOfType(FlxG.state,PlayState) && current==FlxG.state && PlayState.instance != null && !PlayState.instance.inCutscene && !PlayState.instance.paused;
  syncNativeVisibility(play);
  if(screen!=FlxG.state || leaf!=current || gameplay!=play || menuPad!=Reflect.field(current,'touchPad')) rebuild(current,play);
  if(frame==FlxG.game.ticks) return;
  frame=FlxG.game.ticks;
  if(manager!=null)
  {
   manager.updateInput(FlxG.elapsed);
   if(!gameplay && manager.members.length>0) {
    var engaged=FlxG.mouse.pressed || FlxG.keys.anyPressed([UP,DOWN,LEFT,RIGHT,W,A,S,D,ENTER,SPACE,BACKSPACE,ESCAPE]) || FlxG.gamepads.anyPressed(flixel.input.gamepad.FlxGamepadInputID.ANY);
    for(touch in FlxG.touches.list) if(touch.pressed || touch.justPressed) engaged=true;
    for(button in manager.members) if(button!=null && button.pressed) engaged=true;
    var opacity=menuVisibility.update(FlxG.elapsed,engaged);
    for(button in manager.members) if(button!=null) {
     var base=Math.max(0,Math.min(1,ClientPrefs.data.controlsAlpha))*0.45*opacity;
     button.statusAlphas=[base,base,Math.min(1,base+0.18)];
     button.alpha=button.pressed ? Math.min(1,base+0.18) : base;
    }
   }
   var desired:Map<Int,Bool>=[];
   extraKey(X,ClientPrefs.data.mobileXKey,desired);extraKey(Y,ClientPrefs.data.mobileYKey,desired);
   if(gameplay) {
    var playState = PlayState.instance;
    var nc = playState.mobileControls;
    var input = playState.extraInput;
    if (nc != null && nc.instance != null && nc.instance.visible && nc.instance.active) {
     if (sampling) {
      var mask = Std.isOfType(nc,Hitbox) ? (cast nc:Hitbox).heldExtras()
       : ((nc.instance.buttonPressed(EXTRA_1) ? 1 : 0) | (nc.instance.buttonPressed(EXTRA_2) ? 2 : 0));
      input.sample(mask,haxe.Timer.stamp());
     }
     VirtualKeyboard.combine(desired,flixel.input.keyboard.FlxKey.fromString(ClientPrefs.data.mobileExtra1Key),(input.down & 1) != 0);
     VirtualKeyboard.combine(desired,flixel.input.keyboard.FlxKey.fromString(ClientPrefs.data.mobileExtra2Key),(input.down & 2) != 0);
    } else input.clear();
   }
   keyboard.sync(desired,sendKey);
  }
  if(perf!=null)
  {
   perf.visible=ClientPrefs.data.showFPS && !backend.codename.CodenameCompat.active;
   var now=haxe.Timer.stamp()*1000;
   if(lastFrameTime>0) stats.recordFrame(now-lastFrameTime);lastFrameTime=now;
   stats.recordMemory(cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE));
   elapsedTotal+=FlxG.elapsed;elapsedFrames++;
   if(elapsedTotal>=0.5)
   {
    perf.text=Math.round(elapsedFrames/elapsedTotal)+' FPS'
     +'\nFrame avg / max: '+debug.PerformanceStats.rounded(stats.averageMs())+' / '+debug.PerformanceStats.rounded(stats.maxMs())+' ms'
     +'\nGC: '+flixel.util.FlxStringUtil.formatBytes(stats.memory)+' / peak '+flixel.util.FlxStringUtil.formatBytes(stats.memoryPeak);
    elapsedTotal=0;elapsedFrames=0;
   }
  }
 }
 static function rebuild(current:flixel.FlxState,play:Bool):Void
 {
  releaseKeys();
  if(manager!=null && screen==FlxG.state) {screen.remove(manager,true);manager.destroy();}
  if(perf!=null && screen==FlxG.state) {screen.remove(perf,true);perf.destroy();}
  if(camera==null) {camera=new FlxCamera();camera.bgColor=0;FlxG.cameras.add(camera,false);}
  screen=FlxG.state;leaf=current;menuPad=Reflect.field(current,'touchPad');gameplay=play;frame=-1;menuVisibility=new MenuControlVisibility();
  manager=new MobileInputManager();
  manager.cameras=[camera];manager.manualInputUpdate=true;
  if(!play && Reflect.field(current,'touchPad')==null && Reflect.field(current,'directMenuTouch')!=true)
  {
   button(20,FlxG.height-118,'LEFT',LEFT);
   button(118,FlxG.height-118,'DOWN',DOWN);
   button(118,FlxG.height-216,'UP',UP);
   button(216,FlxG.height-118,'RIGHT',RIGHT);
   // Leave the native bottom-right Editors button directly tappable.
   var mainMenu=Std.isOfType(current,states.MainMenuState);
   button(FlxG.width-(mainMenu ? 326 : 112),FlxG.height-118,'A',A);
   button(FlxG.width-(mainMenu ? 228 : 214),FlxG.height-118,'B',B);
   if(Std.isOfType(screen,states.ModsMenuState) || Std.isOfType(screen,states.CodenameModsState))
   {button(FlxG.width-112,24,'I',I);button(FlxG.width-214,24,'R',R);}

  }
  manager.updateTrackedButtons();screen.add(manager);

 }
 static function button(x:Float,y:Float,graphic:String,id:MobileInputID):Void
 {
  var b=new TouchButton(x,y,[id]);
  b.loadGraphic(Paths.image('touchpad/bg','shared/mobile'));
  if(graphic=='SET') {
   var text=new FlxText(0,0,b.frameWidth,'SET',Std.int(b.frameWidth*0.22));text.alignment=CENTER;b.label=text;
  } else b.label=new FlxSprite().loadGraphic(Paths.image('touchpad/'+graphic,'shared/mobile'));
  b.scale.set(88/b.frameWidth,88/b.frameHeight);b.updateHitbox();
  b.color=MobileButtonPalette.color(graphic);
  b.antialiasing=ClientPrefs.data.antialiasing;
  b.scrollFactor.set();b.alpha=ClientPrefs.data.controlsAlpha;
  b.statusAlphas=[b.alpha,Math.min(1,b.alpha+0.1),1];b.allowSwiping=false;b.multiTouch=true;
  b.cameras=[camera];manager.add(b);
 }
}
