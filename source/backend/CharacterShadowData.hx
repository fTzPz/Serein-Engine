package backend;

typedef CharacterShadowSettings = {
 var enabled:Bool;
 var flipX:Bool;
 var flipY:Bool;
 var offset:Array<Float>;
 var scale:Array<Float>;
 var skew:Array<Float>;
}

/** Optional character JSON fields; old characters keep their original rendering. */
class CharacterShadowData
{
 public static inline var ALPHA:Float = 0.35;

 public static function defaults():CharacterShadowSettings
 {
  return {enabled:false, flipX:true, flipY:true, offset:[5,240], scale:[1,0.4], skew:[50,0]};
 }

 public static function read(json:Dynamic):CharacterShadowSettings
 {
  var settings = defaults();
  if (json == null) return settings;
  settings.enabled = json.shadow == true;
  if (json.shadow_flip_x != null) settings.flipX = json.shadow_flip_x == true;
  if (json.shadow_flip_y != null) settings.flipY = json.shadow_flip_y == true;
  settings.offset = pair(json.shadow_offset, settings.offset, -9000, 9000);
  settings.scale = pair(json.shadow_scale, settings.scale, 0, 10);
  // tan(90 degrees) is singular, so the editor and file loader use the same range.
  settings.skew = pair(json.shadow_skew, settings.skew, -89, 89);
  return settings;
 }

 static function pair(value:Dynamic, fallback:Array<Float>, min:Float, max:Float):Array<Float>
 {
  var source:Array<Dynamic> = Std.isOfType(value, Array) ? cast value : [];
  return [for (i in 0...2) {
   var number = i < source.length ? Std.parseFloat(Std.string(source[i])) : fallback[i];
   if (!Math.isFinite(number)) number = fallback[i];
   Math.max(min, Math.min(max, number));
  }];
 }

 public static function write(json:Dynamic, settings:CharacterShadowSettings):Void
 {
  json.shadow = settings.enabled;
  json.shadow_flip_x = settings.flipX;
  json.shadow_flip_y = settings.flipY;
  json.shadow_offset = settings.offset.copy();
  json.shadow_scale = settings.scale.copy();
  json.shadow_skew = settings.skew.copy();
 }
}
