#!/usr/bin/env python3
"""Run production menu layout, fade timing, hit ownership and shortcut routing."""
from pathlib import Path
import shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
FILES={
'import.hx':'import flixel.FlxG;',
'flixel/FlxG.hx':'package flixel;class FlxG {public static var width=1280;public static var height=720;}',
'mobile/objects/TouchButton.hx':'''package mobile.objects;
class Point {public var x=1.0;public var y=1.0;public function new(){}public function set(x:Float,y:Float){this.x=x;this.y=y;}}
class TouchButton {public var justPressed=false;public var visible=true;public var exists=true;public var frameWidth=100;public var frameHeight=100;public var width=100.0;public var height=100.0;public var x=0.0;public var y=0.0;public var scale=new Point();public function new(){}public function updateHitbox(){width=frameWidth*scale.x;height=frameHeight*scale.y;}public function setPosition(x:Float,y:Float){this.x=x;this.y=y;}}''',
'mobile/objects/TouchPad.hx':'''package mobile.objects;
class TouchPad {public var visible=true;public var members:Array<TouchButton>=[];public var buttonUp=new TouchButton();public var buttonDown=new TouchButton();public var buttonX=new TouchButton();public var buttonY=new TouchButton();public var buttonZ=new TouchButton();public var buttonC=new TouchButton();public var buttonB=new TouchButton();public var buttonA=new TouchButton();public function new(){members=[buttonUp,buttonDown,buttonZ,buttonC,buttonB,buttonA];}}''',
'backend/MusicBeatState.hx':'''package backend;class MusicBeatState {public var touchPad:mobile.objects.TouchPad;public var dpad:String;public var actions:String;public var cameraAttached=false;public function new(){}public function addTouchPad(d:String,a:String){dpad=d;actions=a;touchPad=new mobile.objects.TouchPad();}public function addTouchPadCamera(){cameraAttached=true;}}''',
'Test.hx':'''import mobile.backend.MenuControlVisibility as F;import mobile.backend.MenuControlLayout as L;import mobile.backend.MobileButtonPalette as P;import backend.ui.MenuTouchStyle as S;
class Test {static var count=0;static function ok(v:Bool,m:String){count++;if(!v)throw m;}static function close(a:Float,b:Float):Bool return Math.abs(a-b)<0.00001;
static function main(){
 var f=new F();ok(f.update(0,false)==1,'menu starts with visible controls');
 ok(f.update(4.25,false)>0 && f.update(0,false)<1,'idle smoothly fades');
 ok(f.update(0.75,false)==0,'controls disappear after idle');
 ok(f.update(0.01,true)==1 && f.idle==0,'interaction restores opacity immediately');
 f.update(Math.NaN,false);f.update(-1,false);ok(f.idle==0,'invalid frame deltas do not corrupt state');
 for(time in [0.0,2.0,4.0,4.25,5.0,12.0,12.25,13.0,14.0,22.25]) {
  var slow=new F();var fast=new F();
  for(i in 0...60)slow.update(time/60,false);
  for(i in 0...144)fast.update(time/144,false);
  ok(close(F.opacity(slow.idle),F.opacity(fast.idle)),'60 and 144 Hz have matching fades');
  ok(F.opacity(time)>=0 && F.opacity(time)<=1,'opacity stays bounded');
 }
 ok(F.opacity(6)==0 && F.opacity(13)==1 && F.opacity(16)==0 && F.opacity(23)==1,'periodic idle reminders reappear and disappear');
 for(freeplay in [false,true]) for(size in [{w:1280.0,h:720.0},{w:960.0,h:540.0}]) {
  var buttons=L.buttons(size.w,size.h,freeplay);ok(buttons.length==(freeplay ? 6 : 0),'Freeplay gets two arrows and four actions; main menu has no overlay');
  for(b in buttons)ok(b.name!='X' && b.name!='Y','removed X/Y have no hit regions');
  for(b in buttons)ok(b.x>=0 && b.y>=0 && b.x+b.size<=size.w && b.y+b.size<=size.h,'every button stays within the viewport');
  for(a in 0...buttons.length) for(b in a+1...buttons.length) {
   var x=buttons[a],y=buttons[b];ok(x.x+x.size<=y.x || y.x+y.size<=x.x || x.y+x.size<=y.y || y.y+y.size<=x.y,'button hit regions do not overlap');
  }
 }
 var state=new backend.MusicBeatState();S.addFreeplay(state);ok(state.cameraAttached,'Freeplay uses its own camera');
 ok(state.dpad=='UP_DOWN' && state.actions=='A_B_C_Z','Freeplay requests no X/Y buttons');
 var pad=state.touchPad;ok(pad.buttonA.width==124 && pad.buttonA.y+pad.buttonA.height==720,'Freeplay actions use screenshot positions');
 ok(!S.ownsPoint(pad,500,300),'background remains directly tappable');
 ok(S.ownsPoint(pad,pad.buttonA.x+10,pad.buttonA.y+10),'virtual action owns only its own hit area');
 ok(!pad.members.contains(pad.buttonX) && !pad.members.contains(pad.buttonY),'removed buttons are not input owners');
 ok(P.color('C')==0xFF44FF00 && P.color('A')==0xFFF9393F && P.color('BACK')==0xFFFFAC49,'colored menu actions');
 Sys.println('PASS: '+count+' production menu control, fade, layout, hit and routing checks');
}}
'''}
with tempfile.TemporaryDirectory(prefix='jslice-menu-controls-') as temp:
 d=Path(temp)
 for name,code in FILES.items():p=d/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(code)
 for name in ['mobile/backend/MenuControlVisibility.hx','mobile/backend/MenuControlLayout.hx','mobile/backend/MobileButtonPalette.hx','backend/ui/MenuTouchStyle.hx','backend/ui/MainMenuModel.hx']:
  p=d/name;p.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/'source'/name,p)
 subprocess.run(['haxe','-cp',str(d),'-D','mobile','-D','android','--run','Test'],check=True)
