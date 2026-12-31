package backend;

/**
 * Beat pulse math. Camera framing and the temporary pulse are separate values.
 * All decay is measured in song seconds, not frames.
 */
class BeatZoom
{
 public static function finite(value:Dynamic, fallback:Float):Float
 {
  if(value == null || (!Std.isOfType(value, Float) && !Std.isOfType(value, Int) && !Std.isOfType(value, String))) return fallback;
  var text = StringTools.trim(Std.string(value));
  if(!~/^[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$/.match(text)) return fallback;
  var n=Std.parseFloat(text);
  return Math.isFinite(n) ? n : fallback;
 }
 public static function config(prefs:Dynamic, ?song:Dynamic):Dynamic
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
 // Return the most recent pulse boundary in (previous, current], including
 // fractional chart rates and offsets. Missed beats never stack after a hitch.
 public static function latestBoundary(previous:Float,current:Float,period:Float,offset:Float=0):Null<Float>
 {
  if(!Math.isFinite(previous) || !Math.isFinite(current) || !Math.isFinite(period) ||
   !Math.isFinite(offset) || current<0 || current<previous || period<0.001) return null;
  var boundary=Math.floor((current+offset)/period+0.0000001)*period-offset;
  return boundary>=-0.0000001 && boundary>previous+0.0000001 && boundary<=current+0.0000001
   ? Math.max(0,boundary) : null;
 }
 public static function eventEnabled(text:String,fallback:Bool):Bool
 {
  return switch(text==null ? '' : StringTools.trim(text).toLowerCase()) {
   case 'true','1','on','enable','enabled': true;
   case 'false','0','off','disable','disabled': false;
   default: fallback;
  }
 }
 // Retain the legacy helper for scripts using the original API.
 public static function pulse(value:Float,base:Float,strength:Float):Float
 {
  base=Math.max(0.05,finite(base,1)); strength=Math.max(0,finite(strength,0));
  return Math.max(finite(value,base),base+strength);
 }
}

/** Own only the zoom contribution that this engine added. If a stage, script or
 * tween writes a different camera zoom directly, that write takes ownership;
 * do not pull it toward an obsolete stage default. */
class BeatZoomChannel
{
 public var offset(default,null):Float=0;
 var rendered:Null<Float>=null;
 public function new() {}
 function reconcile(value:Float):Float
 {
  value=BeatZoom.finite(value,rendered==null ? 1 : rendered);
  if(rendered==null || Math.abs(value-rendered)>0.000001) offset=0;
  rendered=value;
  return value;
 }
 function output(base:Float,next:Float):Float
 {
  // Limit transient movement rather than imposing a fixed ceiling on authored zoom.
  next=Math.max(-1,Math.min(1,next));
  var result=Math.max(0.05,base+next);
  offset=result-base;
  rendered=result;
  return result;
 }
 public function apply(value:Float,strength:Float,additive:Bool=false):Float
 {
  value=reconcile(value);
  strength=BeatZoom.finite(strength,0);
  if(strength==0) return value;
  var base=value-offset;
  var next=additive ? offset+strength : Math.max(offset,strength);
  return output(base,next);
 }
 public function advance(value:Float,seconds:Float,decay:Float):Float
 {
  value=reconcile(value);
  if(offset==0) return value;
  var next=BeatZoom.relax(offset,0,seconds,decay);
  if(Math.abs(next)<0.00001) next=0;
  return output(value-offset,next);
 }
 public function clear(value:Float):Float
 {
  value=reconcile(value);
  if(offset==0) return value;
  return output(value-offset,0);
 }
 // Legacy scripts can change defaultCamZoom while a pulse is still visible.
 public function followBase(value:Float,target:Float,seconds:Float,decay:Float):Float
 {
  value=reconcile(value);
  return output(Math.max(0.05,BeatZoom.relax(value-offset,target,seconds,decay)),offset);
 }
 // If a script sets both defaultCamZoom and actual zoom, don't shift twice.
 public function shiftIfUnchanged(value:Float,delta:Float):Float
 {
  if(rendered!=null && Math.abs(value-rendered)>0.000001) return reconcile(value);
  return shift(value,delta);
 }
 // An authored base change must carry the current pulse with it, not reset it.
 public function shift(value:Float,delta:Float):Float
 {
  value=reconcile(value);
  return output(Math.max(0.05,value-offset+BeatZoom.finite(delta,0)),offset);
 }
}
