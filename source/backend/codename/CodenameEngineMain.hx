package backend.codename;

import flixel.FlxG;
import flixel.system.scaleModes.BaseScaleMode;

/** Main's engine-facing fields refer to the live Psych game and scale mode. */
@:keep
class CodenameEngineMain
{
 public static var scaleMode:BaseScaleMode;
 public static var game(get,never):flixel.FlxGame;
 public static var framerateSprite(get,never):Dynamic;
 public static function capture():Void scaleMode=FlxG.scaleMode;
 static function get_game():flixel.FlxGame return FlxG.game;
 static function get_framerateSprite():Dynamic return funkin.backend.system.framerate.Framerate.instance;
}
