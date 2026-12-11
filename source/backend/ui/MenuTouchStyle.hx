package backend.ui;

import mobile.objects.TouchPad;
import mobile.backend.MenuControlLayout;

/** Screenshot-style navigation belongs to Freeplay; the main menu uses direct taps. */
class MenuTouchStyle
{
 public static function addFreeplay(state:backend.MusicBeatState):Void
 {
  #if mobile
  state.addTouchPad('UP_DOWN','A_B_C_Z');
  state.addTouchPadCamera();
  for(item in MenuControlLayout.buttons(FlxG.width,FlxG.height)) {
   var button:mobile.objects.TouchButton=Reflect.field(state.touchPad,item.field);
   button.scale.set(item.size/button.frameWidth,item.size/button.frameHeight);
   button.updateHitbox();button.setPosition(item.x,item.y);
  }
  #end
 }
 public static function ownsPoint(pad:TouchPad,x:Float,y:Float):Bool
 {
  if(pad==null || !pad.visible) return false;
  for(button in pad.members) if(button!=null && button.exists && button.visible && x>=button.x && x<button.x+button.width && y>=button.y && y<button.y+button.height) return true;
  return false;
 }
}
