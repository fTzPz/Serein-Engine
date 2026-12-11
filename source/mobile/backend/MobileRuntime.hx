package mobile.backend;

class MobileRuntime
{
 public static var displayLimit(default,null):Int=60;
 static var lastRate:Int=-1;
 public static function apply():Void
 {
  displayLimit=AndroidBridge.maximumRefreshRate();
  var target=ClientPrefs.data.mobileAutoFPS ? displayLimit : ClientPrefs.data.framerate;
  target=Std.int(FlxMath.bound(target,30,displayLimit));
  ClientPrefs.data.framerate=target;
  if(target>FlxG.drawFramerate) {FlxG.updateFramerate=target;FlxG.drawFramerate=target;}
  else {FlxG.drawFramerate=target;FlxG.updateFramerate=target;}
  lime.system.System.allowScreenTimeout=ClientPrefs.data.screensaver;
  if(target!=lastRate) {AndroidBridge.setFrameRate(target);lastRate=target;}
 }
 public static function profile():Void
 {
  switch(ClientPrefs.data.mobilePerformance)
  {
   case 'Battery':
    ClientPrefs.data.lowQuality=true;ClientPrefs.data.antialiasing=false;
    ClientPrefs.data.splashAlpha=0;ClientPrefs.data.mobileAutoFPS=false;
    ClientPrefs.data.framerate=60;
   case 'Balanced':
    ClientPrefs.data.lowQuality=true;ClientPrefs.data.antialiasing=true;
    ClientPrefs.data.mobileAutoFPS=true;
   case 'Quality':
    ClientPrefs.data.lowQuality=false;ClientPrefs.data.antialiasing=true;
    ClientPrefs.data.mobileAutoFPS=true;
   default:
  }
  apply();
 }
}
