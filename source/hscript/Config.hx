package hscript;

/** Host-specific macro configuration; vendored interpreter sources stay unchanged. */
class Config
{
 public static final ALLOWED_CUSTOM_CLASSES=[
  'flixel.FlxBasic','flixel.FlxSprite','flixel.FlxObject','flixel.text.FlxText',
  'backend.codename.CodenamePaths','objects.Character'
 ];
 public static final ALLOWED_ABSTRACT_AND_ENUM=['flixel.math.FlxPoint','flixel.util.FlxAxes','openfl.display.BlendMode'];
 public static final DISALLOW_CUSTOM_CLASSES:Array<String>=[];
 public static final DISALLOW_ABSTRACT_AND_ENUM:Array<String>=[];
 @:unreflective public static final IMPORT_BLACKLIST:Array<String>=[];
}
