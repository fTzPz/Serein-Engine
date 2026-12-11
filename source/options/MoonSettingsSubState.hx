package options;

import backend.MoonSettings;

/** Moon-style desktop preferences backed by the normal Psych save data. */
class MoonSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Moon Settings';
		rpcTitle = 'Moon Settings';
		addToggle('Downscroll', 'Notes travel down towards the bottom of the screen.', 'downScroll');
		addToggle('Middlescroll', 'Center the player lanes.', 'middleScroll');
		addPercent('Strumline Background', 'Darken the area behind the notes for easier reading.', 'strumlineBackgroundOpacity');
		addToggle('Camera Movement', 'Nudge the camera in the singing direction. Turn off for mods that control their own camera.', 'cameraMovement');
		var amount = new Option('Camera Movement Amount', 'Distance of the directional camera nudge.', 'cameraMovementAmount', INT);
		amount.minValue = 0; amount.maxValue = 80; amount.changeValue = 5; addOption(amount);
		addToggle('Camera Zooms', 'Enable beat camera zooms.', 'camZooms');
		addToggle('Modcharts', 'Load scripts named modchart.lua or modchart.hx. Other song scripts and events still run.', 'modcharts');
		addToggle('Flashing Lights', 'Allow flashing effects.', 'flashing');
		addToggle('Pause on Unfocus', 'Automatically pause when the game loses focus.', 'autoPause');
		addToggle('Launch in Fullscreen', 'Start the game in fullscreen mode.', 'autoFullscreen');
		addToggle('VSync', 'Synchronize drawing with the monitor refresh rate.', 'vsync');
		var fps = new Option('Framerate', 'Maximum framerate, from 30 to 500.', 'framerate', INT);
		fps.minValue = 30; fps.maxValue = 500; fps.changeValue = 5;
		fps.displayFormat = '%v FPS';
		fps.onChange = function() {
			#if mobile
			ClientPrefs.data.mobileAutoFPS = false;
			#else
			ClientPrefs.data.desktopAutoFPS = false;
			#end
			MoonSettings.apply();
		}; addOption(fps);
		addToggle('Boost Framerate', 'Temporarily reduce note splash effects during sustained framerate drops. Your saved graphics preferences stay the same.', 'boostFramerate');
		addOption(new Option('Boost Sensitivity', 'How soon the automatic splash reduction starts.', 'boostSensitivity', STRING, ['Light', 'Normal', 'Aggressive']));
		var debug = new Option('Debug Display', 'Simple: FPS and memory. Advanced: frame times, 1% low and stutters.', 'debugDisplay', STRING, ['Simple', 'Advanced', 'Off']);
		debug.onChange = function() { ClientPrefs.data.showFPS = ClientPrefs.data.debugDisplay != 'Off'; MoonSettings.apply(); };
		addOption(debug);
		addPercent('Debug Display BG', 'Background opacity of the performance display.', 'debugDisplayBGOpacity');
		var offset = new Option('Debug Display Offset', 'Horizontal position of the performance display.', 'debugDisplayOffsetX', INT);
		offset.minValue = 0; offset.maxValue = 600; offset.changeValue = 10; addOption(offset);
		addToggle('Low Quality', 'Disable optional stage details.', 'lowQuality');
		addToggle('Anti-Aliasing', 'Smooth sprite edges.', 'antialiasing');
		addToggle('Shaders', 'Allow custom shader effects.', 'shaders');
		addToggle('Legacy Mod Compatibility', 'Enable old class paths, preference fields, Lua globals and score callbacks for Psych 0.6.3 and 0.7.3 mods.', 'legacyModCompatibility');
		super();
	}

	function addToggle(name:String, description:String, field:String):Void
	{
		var option = new Option(name, description, field, BOOL);
		if(field == 'autoPause' || field == 'autoFullscreen' || field == 'vsync') option.onChange = MoonSettings.apply;
		addOption(option);
	}

	function addPercent(name:String, description:String, field:String):Void
	{
		var option = new Option(name, description, field, PERCENT);
		option.minValue = 0; option.maxValue = 1; option.changeValue = 0.05;
		option.scrollSpeed = 0.5; option.decimals = 2; addOption(option);
	}
}
