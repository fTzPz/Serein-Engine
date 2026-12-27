package backend;

typedef CharacterShadowSettings = {
 var enabled:Bool;
 var flipX:Bool;
 var flipY:Bool;
 var offset:Array<Float>;
 var scale:Array<Float>;
 var skew:Array<Float>;
 @:optional var reflection:Bool;
 @:optional var opacity:Float;
}

/** Optional character JSON fields; old characters keep their original rendering. */
class CharacterShadowData
{
 public static inline var ALPHA:Float = 0.35;

 public static function defaults():CharacterShadowSettings
 {
  return {enabled:false, flipX:true, flipY:true, offset:[5,240], scale:[1,0.4], skew:[50,0], reflection:false, opacity:ALPHA};
 }

 public static function read(json:Dynamic):CharacterShadowSettings
 {
  var settings = defaults();
  if (json == null) return settings;
  settings.enabled = json.shadow == true;
  settings.reflection = json.shadow_reflection == true;
  settings.opacity = scalar(json.shadow_alpha, ALPHA, 0, 1);
  if (json.shadow_flip_x != null) settings.flipX = json.shadow_flip_x == true;
  if (json.shadow_flip_y != null) settings.flipY = json.shadow_flip_y == true;
  settings.offset = pair(json.shadow_offset, settings.offset, -9000, 9000);
  settings.scale = pair(json.shadow_scale, settings.scale, 0, 10);
  // tan(90 degrees) is singular, so the editor and file loader use the same range.
  settings.skew = pair(json.shadow_skew, settings.skew, -89, 89);
  return settings;
 }

 // Also validate script-driven opacity at draw time; older settings may omit it.
 public static function opacity(settings:CharacterShadowSettings):Float
  return settings == null ? ALPHA : scalar(settings.opacity, ALPHA, 0, 1);

 static function scalar(value:Dynamic, fallback:Float, min:Float, max:Float):Float
 {
  if(value == null) return fallback;
  var n:Float = (Std.isOfType(value, Float) || Std.isOfType(value, Int)) ? cast value : Std.parseFloat(Std.string(value));
  if(!Math.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, n));
 }

 /** Read a single live component without allocating a temporary pair per draw. */
 public static inline function component(values:Array<Float>, axis:Int, fallback:Float, low:Float, high:Float):Float
 {
  return values == null || values.length <= axis ? fallback : scalar(values[axis],fallback,low,high);
 }

 public static function preset(kind:String):CharacterShadowSettings {
  var value = defaults();
  switch (kind) {
   case 'ground':
    value.enabled = true;
    value.flipX = false;
    value.scale = [1,0.22];
    value.skew = [28,0];
    value.opacity = 0.42;
   case 'mirror':
    value.enabled = true;
    value.flipX = false;
    value.reflection = true;
    value.scale = [1,1];
    value.skew = [0,0];
    value.opacity = 0.32;
   case 'off':
   default: throw 'Unknown projection preset';
  }
  return value;
 }

 public static function pair(value:Dynamic, fallback:Array<Float>, min:Float, max:Float):Array<Float>
 {
  var source:Array<Dynamic> = Std.isOfType(value, Array) ? cast value : [];
  return [for (i in 0...2) {
   scalar(i < source.length ? source[i] : null, fallback[i], min, max);
  }];
 }

 public static function write(json:Dynamic, settings:CharacterShadowSettings):Void
 {
  if (json == null) return;
  if (settings == null) settings = defaults();
  json.shadow = settings.enabled;
  json.shadow_reflection = settings.reflection == true;
  json.shadow_alpha = opacity(settings);
  json.shadow_flip_x = settings.flipX;
  json.shadow_flip_y = settings.flipY;
  json.shadow_offset = pair(settings.offset, [5,240], -9000, 9000);
  json.shadow_scale = pair(settings.scale, [1,0.4], 0, 10);
  json.shadow_skew = pair(settings.skew, [50,0], -89, 89);
 }
}
