package options;

import backend.PSliceSettings;

/** P-Slice preferences that have a desktop effect; all fields share normal Psych menus. */
class PSliceSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'P-Slice Settings';
		rpcTitle = title;
		var option = new Option('Performance Profile',
			'Battery: 60 FPS and fewer details. Balanced: fewer stage details. Quality: full details.\nBalanced and Quality use the monitor refresh rate. Shaders keep your chosen setting.',
			'mobilePerformance', STRING, ['Custom', 'Battery', 'Balanced', 'Quality']);
		option.onChange = function() { PSliceSettings.profile(); refreshValues(); };
		addOption(option);

		option = new Option('Use Display Refresh Rate',
			'Match the current monitor mode, including 144 or 165 Hz.\nSet the monitor refresh rate in Windows first. Manual FPS is available below.', 'desktopAutoFPS', BOOL);
		option.onChange = function() { PSliceSettings.applyFramerate(); refreshValues(); };
		addOption(option);
		option = new Option('Framerate', 'Rendering limit from 30 to 500 FPS. Actual FPS depends on your PC and the mod.', 'framerate', INT);
		option.minValue = 30; option.maxValue = 500; option.changeValue = 1; option.scrollSpeed = 60;
		option.displayFormat = '%v FPS'; option.onChange = function() { PSliceSettings.manualFramerate(); reloadCheckboxes(); };
		addOption(option);
		option = new Option('VSync', 'Synchronize drawing with the monitor. This can limit measured FPS to the monitor refresh rate.', 'vsync', BOOL);
		option.onChange = function() { backend.Native.setVSync(ClientPrefs.data.vsync); }; addOption(option);
		option = new Option('Wide Screen Mode', 'Stretch the game to fill the window, as in P-Slice.\nDisable to preserve the original image proportions.', 'wideScreen', BOOL);
		option.onChange = PSliceSettings.applyScale; addOption(option);
		addOption(new Option('Low Quality', 'Disable optional stage details and reduce loading work.', 'lowQuality', BOOL));
		addOption(new Option('Anti-Aliasing', 'Smooth sprite edges.', 'antialiasing', BOOL));
		addOption(new Option('Shaders', 'Enable custom Psych and Codename shader effects.', 'shaders', BOOL));
		#if !lime_bgfx
		addOption(new Option('GPU Caching', 'Cache textures on the GPU to reduce RAM usage. Needs enough graphics memory.', 'cacheOnGPU', BOOL));
		#end
		option = new Option('Note Splash Opacity', 'Opacity of hit effects. Set to 0 to disable note splashes.', 'splashAlpha', PERCENT);
		option.minValue = 0; option.maxValue = 1; option.changeValue = 0.05; option.decimals = 2; addOption(option);
		addOption(new Option('Downscroll', 'Notes travel towards the bottom of the screen.', 'downScroll', BOOL));
		addOption(new Option('Middlescroll', 'Center the player lanes.', 'middleScroll', BOOL));
		addOption(new Option('Opponent Notes', 'Show the opponent note lanes.', 'opponentStrums', BOOL));
		addOption(new Option('Flashing Lights', 'Allow flashing effects.', 'flashing', BOOL));
		addOption(new Option('Camera Zooms', 'Enable beat camera zooms.', 'camZooms', BOOL));
		option = new Option('Show FPS', 'Show the measured FPS and the performance display.', 'showFPS', BOOL);
		option.onChange = PSliceSettings.showFPS; addOption(option);
		super();
	}

	function refreshValues():Void
	{
		for(option in optionsArray) updateTextFrom(option);
		reloadCheckboxes();
	}
}
