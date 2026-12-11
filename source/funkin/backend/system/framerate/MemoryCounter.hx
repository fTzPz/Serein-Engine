package funkin.backend.system.framerate;

import openfl.display.Sprite;
import openfl.events.Event;
import openfl.text.TextField;

/** The original Codename fields with OpenFL's portable memory measurement. */
class MemoryCounter extends Sprite {
 public var memoryText:TextField;
 public var memoryPeakText:TextField;
 public var memory:Float=0;
 public var memoryPeak:Float=0;
 public function new() {
  super();
  memoryText=new TextField();memoryPeakText=new TextField();
  for(label in [memoryText,memoryPeakText]) {
   label.autoSize=LEFT;label.defaultTextFormat=Framerate.textFormat;
   label.selectable=false;addChild(label);
  }
  memoryPeakText.alpha=0.5;
  addEventListener(Event.ENTER_FRAME,frame);
 }
 public function reload():Void for(label in [memoryText,memoryPeakText]) label.defaultTextFormat=Framerate.textFormat;
 function frame(event:Event):Void {
  #if cpp
  memory=cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE);
  #else
  memory=openfl.system.System.totalMemory;
  #end
  memoryPeak=Math.max(memoryPeak,memory);
  memoryText.text="GC: "+Std.string(Math.round(memory/1048576))+" MB";
  memoryPeakText.text=" / peak "+Math.round(memoryPeak/1048576)+" MB";
  memoryPeakText.x=memoryText.width;
 }
}
