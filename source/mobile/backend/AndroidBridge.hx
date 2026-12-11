package mobile.backend;

#if android
import lime.system.JNI;
#end

class AndroidBridge
{
 #if android
 static var prepareJNI:Dynamic;
 static var maxRateJNI:Dynamic;
 static var rateJNI:Dynamic;
 static var importJNI:Dynamic;
 static var storageJNI:Dynamic;
 static var selectStorageJNI:Dynamic;
 static function bind():Void
 {
  if(prepareJNI!=null) return;
  var bridge = 'org/serein/engine/MobileBridge';
  prepareJNI = JNI.createStaticMethod(bridge, 'prepareStorage', '()Ljava/lang/String;');
  maxRateJNI = JNI.createStaticMethod(bridge, 'getMaximumRefreshRate', '()F');
  rateJNI = JNI.createStaticMethod(bridge, 'setTargetFrameRate', '(F)V');
  importJNI = JNI.createStaticMethod(bridge, 'importMod', '(Z)V');
  storageJNI = JNI.createStaticMethod(bridge, 'getStorageType', '()Ljava/lang/String;');
  selectStorageJNI = JNI.createStaticMethod(bridge, 'setStorageType', '(Ljava/lang/String;)Ljava/lang/String;');
 }
 #end
 public static function storageType():String {
  #if android
  bind();return storageJNI();
  #else
  return 'INTERNAL';
  #end
 }
 public static function selectStorage(type:String):String {
  #if android
  bind();return selectStorageJNI(type);
  #else
  return 'INTERNAL';
  #end
 }
 public static function modDirectory(codename:Bool=false):String {
  return haxe.io.Path.normalize(haxe.io.Path.join([Sys.getCwd(),'mods']));
 }
 public static function prepareStorage():Void
 {
  #if android
  bind();
  var path:String=prepareJNI();
  if(path==null || path.length==0) throw 'Android storage could not be initialized';
  Sys.setCwd(path);
  #end
 }
 public static function maximumRefreshRate():Int
 {
  #if android
  try {bind();return Std.int(Math.max(30,Math.min(165,Math.round(maxRateJNI()))));}
  catch(error:Dynamic) {backend.Startup.mark('Refresh-rate query failed: '+Std.string(error));return 60;}
  #else
  return 165;
  #end
 }
 public static function setFrameRate(rate:Int):Void
 {
  #if android
  try {bind();rateJNI(rate);} catch(error:Dynamic) backend.Startup.mark('Refresh-rate request failed: '+Std.string(error));
  #end
 }
 public static function importMod(codename:Bool):Void
 {
  #if android
  try {bind();importJNI(codename);} catch(error:Dynamic) backend.Startup.mark('Mod picker failed: '+Std.string(error));
  #end
 }
}
