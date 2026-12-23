package backend;

/** Frame-rate independent beat pulse. The current stage zoom remains the baseline.
 * Inspired by bunny skr's supplied Beat zoom.lua; no timer globals are required. */
class BeatZoom
{
 public static function finite(value:Dynamic,fallback:Float):Float
 {
  var n=Std.parseFloat(Std.string(value));return Math.isFinite(n) ? n : fallback;
 }
 public static function config(prefs:Dynamic,?song:Dynamic):Dynamic
 {
  var raw:Dynamic=song==null ? null : Reflect.field(song,'jsliceBeatZoom');
  function get(key:String,fallback:Dynamic):Dynamic {
   var v=raw==null ? null : Reflect.field(raw,key);return v==null ? fallback : v;
  }
  return {enabled:get('enabled',prefs.beatZoom==true)==true,
   game:Math.max(0,Math.min(1,finite(get('game',prefs.beatZoomGame),0.15))),
   hud:Math.max(0,Math.min(1,finite(get('hud',prefs.beatZoomHUD),0.015))),
   interval:Std.int(Math.max(1,Math.min(64,finite(get('interval',prefs.beatZoomInterval),4)))),
   decay:Math.max(0.1,Math.min(30,finite(get('decay',prefs.beatZoomDecay),12))),
   base:Math.max(0,Math.min(4,finite(get('base',prefs.cameraBaseZoom),0)))};
 }
 public static function due(beat:Int,interval:Int):Bool return beat>=0 && beat%Std.int(Math.max(1,interval))==0;
 public static function relax(value:Float,base:Float,elapsed:Float,decay:Float):Float
  {
  base=finite(base,1); value=finite(value,base);
  return base+(value-base)*Math.exp(-Math.max(0,finite(elapsed,0))*Math.max(0.1,finite(decay,12)));
  }
 public static function pulse(value:Float,base:Float,strength:Float):Float
  {
  base=Math.max(0.05,finite(base,1));
  strength=Math.max(0,finite(strength,0));
  // Refresh the native pulse without accumulating zoom on consecutive beats.
  return Math.max(finite(value,base),base+strength);
  }
}
