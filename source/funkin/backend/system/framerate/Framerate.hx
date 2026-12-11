package funkin.backend.system.framerate;

import backend.ClientPrefs;
import flixel.FlxG;
import flixel.math.FlxPoint;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFormat;

/** Codename's script-facing counter, hosted above the Psych game display. */
@:keep
class Framerate extends Sprite {
 public static var instance:Framerate;
 public static var isLoaded:Bool=false;
 public static var defaultFontName(default,never):String="_typewriter";
 public static var fontName:String=defaultFontName;
 public static var textFormat:TextFormat;
 public static var fpsCounter:FramerateCounter;
 public static var memoryCounter:MemoryCounter;
 public static var codenameBuildField:TextField;
 public static var debugMode:Int=1;
 public static var offset:FlxPoint=new FlxPoint();
 public static var enabled:Bool=false;
 public var bgSprite:Bitmap;
 public var categories:Array<Dynamic>=[];

 public static function ensure():Void {
  if(instance!=null) return;
  instance=new Framerate();
  openfl.Lib.current.addChild(instance);
 }
 public function new() {
  super();
  textFormat=new TextFormat(fontName,12,-1);
  bgSprite=new Bitmap(new BitmapData(1,1,0xFF000000));
  bgSprite.alpha=0.5;addChild(bgSprite);
  fpsCounter=new FramerateCounter();addChild(fpsCounter);
  memoryCounter=new MemoryCounter();addChild(memoryCounter);
  codenameBuildField=new TextField();
  codenameBuildField.autoSize=LEFT;codenameBuildField.defaultTextFormat=textFormat;
  codenameBuildField.selectable=false;codenameBuildField.text="Serein Engine " + backend.EngineInfo.DISPLAY_VERSION;
  addChild(codenameBuildField);
  debugMode=ClientPrefs.data.showFPS ? 1 : 0;
  isLoaded=true;visible=false;
  addEventListener(Event.ENTER_FRAME,frame);
 }
 function frame(event:Event):Void {
  visible=enabled && debugMode>0;
  if(!visible) return;
  x=10+offset.x;y=2+offset.y;
  fpsCounter.y=4;memoryCounter.y=fpsCounter.height+4;
  codenameBuildField.y=memoryCounter.y+memoryCounter.height;
  codenameBuildField.visible=debugMode>1;
  bgSprite.visible=debugMode>1;
  bgSprite.x=-x;bgSprite.y=-y;
  bgSprite.width=Math.max(fpsCounter.width,memoryCounter.width)+x*2;
  bgSprite.height=codenameBuildField.y+codenameBuildField.height+4;
 }
 public function reload():Void {
  textFormat=new TextFormat(fontName,12,-1);
  fpsCounter.reload();memoryCounter.reload();
  codenameBuildField.defaultTextFormat=textFormat;
 }
}
