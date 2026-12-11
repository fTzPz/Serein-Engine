package mobile.backend;

class MobileHaptics
{
 #if android
 static var pulse:Void->Void;
 #end

 public static function vibrate(delay:Float,duration:Float,intensity:Float,sharpness:Float):Void
 {
  #if android
  if(ClientPrefs.data.mobileHaptics)
  {
   try {
    if (pulse == null) pulse = lime.system.JNI.createStaticMethod('org/serein/engine/MobileBridge', 'haptic', '()V');
    pulse();
   }
   catch(error:Dynamic) {}
  }
  #end
 }
}
