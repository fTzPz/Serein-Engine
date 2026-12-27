"""Exercise production modal suspension and UI ownership with recording controls."""
from pathlib import Path
import subprocess
import tempfile
from audit_serein_content import block_after

ROOT = Path(__file__).resolve().parents[1]
source = (ROOT/'source/mobile/backend/MobileControls.hx').read_text()
ownership = block_after(source, r'function\s+ownsGameplayPoint\s*\(')
suspension = block_after(source, r'function\s+syncNativeVisibility\s*\(')
leaf = block_after(source, r'function\s+currentLeaf\s*\(')
menu = block_after((ROOT/'source/backend/ui/MenuTouchStyle.hx').read_text(), r'function\s+ownsPoint\s*\(')
button = (ROOT/'source/mobile/objects/TouchButton.hx').read_text()
pointer = block_after(button, r'function\s+acceptsPointer\s*\(')
lane_at = block_after((ROOT/'source/mobile/objects/Hitbox.hx').read_text(), r'function\s+laneAt\s*\(')
hold = block_after(button, r'function\s+updateTouchHold\s*\(')
cancel = block_after(button, r'function\s+cancelPress\s*\(')
files = {
 'import.hx': 'import OwnershipTests.PlayState;import OwnershipTests.FlxG;import mobile.input.MobileInputManager;',
 'flixel/FlxBasic.hx': 'package flixel;class FlxBasic {public var active=true;public var visible=true;public var exists=true;public function new(){}}',
 'flixel/FlxState.hx': 'package flixel;class FlxState extends FlxBasic {public var subState:FlxState=null;}',
 'mobile/input/MobileInputManager.hx': '''package mobile.input;
class MobileInputManager extends flixel.FlxBasic {public var members:Array<mobile.objects.TouchButton>=[];public function new(){super();}}''',
 'mobile/objects/IMobileControls.hx': 'package mobile.objects;typedef IMobileControls={var instance:mobile.input.MobileInputManager;};',
 'mobile/objects/TouchPad.hx': 'package mobile.objects;class TouchPad extends mobile.input.MobileInputManager {}',
 'mobile/objects/TouchButton.hx': '''package mobile.objects;
class TouchButton extends flixel.FlxBasic {
 public var x:Float;public var y:Float;public var width:Float;public var height:Float;
 public var pressed=true;public var cancelled=0;
 public function new(x:Float,y:Float,w:Float,h:Float){super();this.x=x;this.y=y;width=w;height=h;}
 public function cancelPress():Void {pressed=false;cancelled++;}
}''',
 'backend/ui/MenuTouchStyle.hx': 'package backend.ui;import mobile.objects.TouchPad;class MenuTouchStyle {public static function ownsPoint(pad:TouchPad,x:Float,y:Float):Bool {'+menu+'}}',
 'OwnershipTests.hx': '''import mobile.input.MobileInputManager;
import mobile.objects.TouchButton;import mobile.objects.TouchPad;
class FlxG {public static var state:flixel.FlxState;}
class PlayState extends flixel.FlxState {
 public static var instance:PlayState;
 public var touchPad=new TouchPad();public var mobileControls:{instance:MobileInputManager};
 public function new(){super();instance=this;mobileControls={instance:new MobileInputManager()};}
}
class Panel extends flixel.FlxState {public var touchPad=new TouchPad();}
class Production {
 public static var manager:MobileInputManager;
 static var suspended:Array<{control:flixel.FlxBasic,active:Bool,visible:Bool}>=[];
 static function currentLeaf():flixel.FlxState {'''+leaf+'''}
 public static function ownsGameplayPoint(x:Float,y:Float):Bool {'''+ownership+'''}
 public static function syncNativeVisibility(play:Bool):Void {'''+suspension+'''}
}
class OwnershipTests {
 static var count=0;
 static function check(ok:Bool,label:String):Void {if(!ok)throw label;count++;}
 static function main():Void {
  for(initialVisibility in [false,true]) {
   var game=new PlayState();FlxG.state=game;
   var pause=new TouchButton(1120,10,100,100);game.touchPad.members.push(pause);
   var lane=new TouchButton(0,0,1280,720);game.mobileControls.instance.members.push(lane);
   game.touchPad.visible=initialVisibility;
   game.subState=new flixel.FlxState();
   Production.syncNativeVisibility(false);
   check(!game.touchPad.visible && !game.touchPad.active,"modal hides and suspends native pause pad");
   check(!game.mobileControls.instance.visible && !game.mobileControls.instance.active,"modal hides and suspends gameplay hitboxes");
   check(!pause.pressed && !lane.pressed,"modal releases held gestures");
   Production.syncNativeVisibility(false);
   check(pause.cancelled==1 && lane.cancelled==1,"nested modal updates do not recapture suspended state");
   game.subState=null;
   Production.syncNativeVisibility(true);
   check(game.touchPad.visible==initialVisibility && game.touchPad.active,"restore exact previous visibility and activity");
   check(game.mobileControls.instance.visible && game.mobileControls.instance.active,"resume one gameplay control group");
   check(!lane.pressed,"resume never invents a held note");
   game.touchPad.visible=true;
   check(Production.ownsGameplayPoint(1130,20),"pause is UI-owned and cannot also hit a note");
   check(!Production.ownsGameplayPoint(400,400),"unobstructed lane remains available");
   check(!Production.ownsGameplayPoint(1220,20),"right edge is exclusive");
   Production.manager=new MobileInputManager();var extra=new TouchButton(500,0,100,100);Production.manager.members.push(extra);
   check(Production.ownsGameplayPoint(550,50),"custom action owns its UI region");extra.visible=false;
   check(!Production.ownsGameplayPoint(550,50),"hidden action does not block a lane");
   Production.manager=null;
  }
  var game=new PlayState();FlxG.state=game;var panel=new Panel();
  game.subState=panel;Production.syncNativeVisibility(false);
  check(!game.touchPad.visible && panel.touchPad.visible,"only the modal navigation panel is visible");
  panel.subState=new flixel.FlxState();Production.syncNativeVisibility(false);
  check(!panel.touchPad.visible && !panel.touchPad.active,"nested prompt suspends its parent's navigation");
  panel.subState=null;Production.syncNativeVisibility(false);
  check(panel.touchPad.visible && !game.touchPad.visible,"closing a nested prompt restores only its direct owner");
  game.subState=null;Production.syncNativeVisibility(true);
  check(game.touchPad.visible && game.mobileControls.instance.visible,"closing pause restores gameplay controls");
  Production.syncNativeVisibility(false);
  check(game.touchPad.visible && !game.mobileControls.instance.visible,"cutscene keeps its own dialog buttons while hiding note lanes");
  Production.syncNativeVisibility(true);
  Sys.println("PASS: "+count+" production mobile ownership and modal lifecycle checks; recording controls, no phone test");
 }
}'''
}
files['holds/HoldTests.hx'] = '''
import serein.ui.MobileLayout;
typedef Point = {x:Float, y:Float};
class Touch {
 public var touchPointID:Int;
 public var x:Float;
 public var pressed=true;
 public var justPressed=true;
 public var justReleased=false;
 public function new(id:Int,x:Float) {touchPointID=id;this.x=x;}
 public var y:Float=50;
 public function getScreenPosition(camera:Int,point:Float):Point return {x:x,y:y};
 public function getWorldPosition(camera:Int,point:Float):Float return x;
 public function lift():Void {pressed=false;justPressed=false;justReleased=true;}
}
class FlxG {public static var touches={list:new Array<Touch>()};}
class TouchButton {public static inline var NORMAL=0;}
class Input {
 public var pressed=false;
 public function new() {}
 public function reset():Void pressed=false;
}
class HitboxButton {
 var input=new Input();
 var currentInput:Dynamic;
 var status=0;
 var holdWhileTouched=true;
 var cancelledTouchIds:Array<Int>=[];
 var repeatTouchPresses=false;
 var laneTouches=new mobile.input.LaneTouchTracker();
 public var exists=true;public var active=true;public var visible=true;
 final currentTouches:Array<Int>=[];
 final freshTouches:Array<Int>=[];
 var onDown={fire:function() {}};
 public var cameras=[0];
 var _point=0.;
 var start:Float;
 public var inputAllowed:Point->Bool;
 public var touchRegion:serein.ui.MobileLayout.TouchRect;
 public function acceptsPointer(pointer:Touch,camera:Int):Bool {'''+pointer+'''}
 public var events:Array<String>=[];
 public function new(start:Float) {this.start=start;}
 function overlapsPoint(point:Float,screen:Bool,camera:Int):Bool return point>=start && point<start+100;
 function onDownHandler():Void {input.pressed=true;events.push('down');}
 function onUpHandler():Void {input.pressed=false;events.push('up');}
 function onOutHandler():Void {input.pressed=false;events.push('out');}
 public function updateTouchHold():Void {'''+hold+'''}
 public function cancelPress():Void {'''+cancel+'''}
}
class HoldTests {
 static var lanes:Array<HitboxButton>=[];
 static function laneAt(pointer:Touch):Int {'''+lane_at+'''}
 static var count=0;
 static function check(button:HitboxButton,events:String):Void {
  button.updateTouchHold();
  if(button.events.join(',')!=events) throw 'Expected '+events+', got '+button.events;
  count++;
 }
 static function main():Void {
  for(liftFirst in [false,true]) {
   var lane=new HitboxButton(0);
   var first=new Touch(4,50), second=new Touch(12,60);
   FlxG.touches.list=[first];check(lane,'down');first.justPressed=false;
   FlxG.touches.list.push(second);check(lane,'down');second.justPressed=false;
   (liftFirst ? first : second).lift();check(lane,'down');
   (liftFirst ? second : first).lift();check(lane,'down,up');
   check(lane,'down,up');
  }
  var left=new HitboxButton(0), right=new HitboxButton(100);
  right.inputAllowed=p -> p.x<180;
  var finger=new Touch(4,99), chord=new Touch(12,150);
  FlxG.touches.list=[finger,chord];check(left,'down');check(right,'down');
  finger.justPressed=chord.justPressed=false;
  finger.x=100;chord.lift();check(left,'down,out');check(right,'down');
  FlxG.touches.list=[finger];
  finger.x=180;check(right,'down,out');
  finger.x=165;check(right,'down,out,down');
  right.cancelPress();check(right,'down,out,down');
  finger.lift();check(right,'down,out,down');
  FlxG.touches.list=[new Touch(4,165)];check(right,'down,out,down,down');
  for(bottom in [false,true]) {
   lanes=[];
   for(rect in MobileLayout.lanes(1601,720,2,bottom)) {
    var button=new HitboxButton(rect.x+150);
    button.touchRegion=rect;
    button.inputAllowed=p -> p.x>=20;
    lanes.push(button);
   }
   var tap=new Touch(1,21);
   tap.y=360;
   if(laneAt(tap)!=0) throw 'lost tap outside the arrow art';
   FlxG.touches.list=[tap];check(lanes[0],'down');
   tap.x=19;
   if(laneAt(tap)!=-1) throw 'UI tap leaked';
   check(lanes[0],'down,out');
   tap.x=400;
   if(laneAt(tap)!=1) throw 'lane boundary';
   tap.x=1600;
   if(laneAt(tap)!=3) throw 'odd width last pixel';
   lanes[3].active=false;
   if(laneAt(tap)!=-1) throw 'inactive lane';
   tap.x=155;
   tap.y=bottom ? 719 : 0;
   if(laneAt(tap)!=-1) throw 'extra action hit a note';
  }
  Sys.println('PASS: '+count+' Android hitbox hold, swipe and pause checks plus tap geometry');
 }
}
'''
with tempfile.TemporaryDirectory(prefix='serein-mobile-owner-') as temporary:
    root = Path(temporary)
    for name, text in files.items():
        path = root/name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
    subprocess.run(['haxe','-cp',str(root),'--run','OwnershipTests'],check=True)
    tracker=root/'holds/mobile/input/LaneTouchTracker.hx'
    tracker.parent.mkdir(parents=True,exist_ok=True)
    tracker.write_text((ROOT/'source/mobile/input/LaneTouchTracker.hx').read_text())
    subprocess.run(['haxe','-cp',str(ROOT/'shared'),'-cp',str(root/'holds'),'--run','HoldTests'],check=True)
