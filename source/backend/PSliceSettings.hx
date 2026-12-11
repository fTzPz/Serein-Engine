package backend;

import flixel.system.scaleModes.FillScaleMode;
import flixel.system.scaleModes.RatioScaleMode;
import openfl.Lib;

/** Desktop counterparts of the Android P-Slice preferences, using Psych's save. */
class PSliceSettings
{
	public static function displayRefreshRate():Int
	{
		var window = Lib.application == null ? null : Lib.application.window;
		var rate = window == null || window.displayMode == null ? 60 : window.displayMode.refreshRate;
		return rate > 0 ? rate : 60;
	}

	public static function applyFramerate():Void
	{
		var target = ClientPrefs.data.desktopAutoFPS ? displayRefreshRate() : ClientPrefs.data.framerate;
		target = Std.int(FlxMath.bound(target, 30, 500));
		ClientPrefs.data.framerate = target;
		if(target > FlxG.drawFramerate)
		{
			FlxG.updateFramerate = target;
			FlxG.drawFramerate = target;
		}
		else
		{
			FlxG.drawFramerate = target;
			FlxG.updateFramerate = target;
		}
	}

	public static function manualFramerate():Void
	{
		ClientPrefs.data.desktopAutoFPS = false;
		applyFramerate();
	}

	public static function applyScale():Void
	{
		// Fill stretches the image, like P-Slice's Wide Screen option.
		if(ClientPrefs.data.wideScreen)
		{
			if(!(FlxG.scaleMode is FillScaleMode)) FlxG.scaleMode = new FillScaleMode();
		}
		else if(FlxG.scaleMode is FillScaleMode) FlxG.scaleMode = new RatioScaleMode();
	}

	public static function profile():Void
	{
		switch(ClientPrefs.data.mobilePerformance)
		{
			case 'Battery':
				ClientPrefs.data.lowQuality = true;
				ClientPrefs.data.antialiasing = false;
				ClientPrefs.data.splashAlpha = 0;
				ClientPrefs.data.desktopAutoFPS = false;
				ClientPrefs.data.framerate = 60;
			case 'Balanced':
				ClientPrefs.data.lowQuality = true;
				ClientPrefs.data.antialiasing = true;
				ClientPrefs.data.splashAlpha = 0.6;
				ClientPrefs.data.desktopAutoFPS = true;
			case 'Quality':
				ClientPrefs.data.lowQuality = false;
				ClientPrefs.data.antialiasing = true;
				ClientPrefs.data.splashAlpha = 0.6;
				ClientPrefs.data.desktopAutoFPS = true;
			default:
		}
		applyFramerate();
	}

	public static function showFPS():Void
	{
		if(ClientPrefs.data.showFPS && ClientPrefs.data.debugDisplay == 'Off') ClientPrefs.data.debugDisplay = 'Simple';
		if(Main.fpsVar != null)
		{
			Main.fpsVar.visible = ClientPrefs.data.showFPS;
			Main.fpsVar.applyPrefs();
		}
	}
}
