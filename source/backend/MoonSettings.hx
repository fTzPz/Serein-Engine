package backend;

import flixel.FlxG;
import openfl.Lib;

class MoonSettings
{
	public static function apply():Void
	{
		var data = ClientPrefs.data;
		#if mobile
		mobile.backend.MobileRuntime.apply();
		#else
		PSliceSettings.applyFramerate();
		PSliceSettings.applyScale();
		#end
		FlxG.autoPause = data.autoPause;
		if(Main.fpsVar != null)
		{
			Main.fpsVar.visible = data.showFPS && data.debugDisplay != 'Off';
			Main.fpsVar.applyPrefs();
		}
		#if desktop
		Lib.application.window.fullscreen = data.autoFullscreen;
		Reflect.setProperty(Lib.application.window,'vsync',data.vsync);
		#end
	}
}
