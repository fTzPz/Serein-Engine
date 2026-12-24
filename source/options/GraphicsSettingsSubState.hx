package options;

import objects.Character;

#if SEREIN_3D
import backend.serein3d.SceneModelCatalog;
import states.editors.Scene3DPreviewState;
#end

class GraphicsSettingsSubState extends BaseOptionsMenu
{
	var antialiasingOption:Int;
	var boyfriend:Character = null;
	#if SEREIN_3D
	var scene3dModelOption:Option;
	var scene3dModelDescription:String;
	var opening3DPreview:Bool = false;
	#end
	#if windows
	var initialFullscreenMode:String = null;
	#end
	public function new()
	{
		title = Language.getPhrase('graphics_menu', 'Graphics Settings');
		rpcTitle = 'Graphics Settings Menu'; //for Discord Rich Presence
		#if windows
		initialFullscreenMode = ClientPrefs.data.fullscreenMode;
		#end

		boyfriend = new Character(840, 170, 'bf', true);
		boyfriend.setGraphicSize(Std.int(boyfriend.width * 0.75));
		boyfriend.updateHitbox();
		boyfriend.dance();
		boyfriend.animation.finishCallback = function (name:String) boyfriend.dance();
		boyfriend.visible = false;

		//I'd suggest using "Low Quality" as an example for making your own option since it is the simplest here
		var option:Option = new Option('Low Quality', //Name
			'If checked, disables some background details,\ndecreases loading times and improves performance.', //Description
			'lowQuality', //Save data variable name
			BOOL); //Variable type
		addOption(option);

		var option:Option = new Option('Anti-Aliasing',
			'If unchecked, disables anti-aliasing, increases performance\nat the cost of sharper visuals.',
			'antialiasing',
			BOOL);
		option.onChange = onChangeAntiAliasing; //Changing onChange is only needed if you want to make a special interaction after it changes the value
		addOption(option);
		antialiasingOption = optionsArray.length-1;

		var option:Option = new Option('Shaders', //Name
			"If unchecked, disables shaders.\nIt's used for some visual effects, and also CPU intensive for weaker " + Main.platform + ".", //Description
			'shaders',
			BOOL);
		addOption(option);

		#if SEREIN_3D
		var option:Option = new Option('3D Rendering',
			'Enable 3D scenes and models in supported songs.\nApplies when opening or restarting a scene/song.',
			'scene3dEnabled',
			BOOL);
		option.onChange = ClientPrefs.saveSettings;
		addOption(option);

		ClientPrefs.data.scene3dModel = SceneModelCatalog.normalizeSelection(ClientPrefs.data.scene3dModel);
		var modelChoices = SceneModelCatalog.choices();
		// A valid saved path can be outside the catalog's bounded directory scan.
		if (ClientPrefs.data.scene3dModel != '' && modelChoices.indexOf(ClientPrefs.data.scene3dModel) < 0)
			modelChoices.push(ClientPrefs.data.scene3dModel);
		scene3dModelOption = new Option('3D Model',
			'For selectable scenes. Reopen/restart scene/song to apply.\nLEFT/RIGHT: choose    ACCEPT / A: preview',
			'scene3dModel',
			STRING,
			modelChoices);
		scene3dModelDescription = scene3dModelOption.description;
		scene3dModelOption.onChange = ClientPrefs.saveSettings;
		addOption(scene3dModelOption);
		#end

		var option:Option = new Option('Color Accessibility',
		    "Select several options according to your color blindness disorder.",
			'colorblindMode',
			STRING,
			['None', 'Protanopia', 'Protanomaly', 'Deuteranopia', 'Deuteranomaly', 'Tritanopia', 'Tritanomaly', 'Achromatopsia', 'Achromatomaly']);
		option.onChange = () -> {
			ClientPrefs.saveSettings();
			shaders.ColorblindFilter.UpdateColors();
		};
		addOption(option);

		var option:Option = new Option('GPU Caching', //Name
			"If checked, allows the GPU to be used for caching textures, decreasing RAM usage.\nDon't turn this on if you have a shitty Graphics Card.", //Description
			'cacheOnGPU',
			BOOL);
		addOption(option);

		var option:Option = new Option('FPS Counter Mode',
			'Choose how much performance info is shown in the top-left overlay.',
			'fpsCounterMode',
			STRING,
			['Hidden', 'Visible No Background', 'Visible with Background', 'Basic Debug', 'Extended Debug']);
		option.onChange = onChangeFPSCounterMode;
		addOption(option);

		#if native
		var option:Option = new Option('VSync',
			'If checked, enables VSync, fixing screen tearing at the cost of capping FPS to the monitor refresh rate.\nRestart the game to fully apply it.',
			'vsync',
			BOOL);
		option.onChange = onChangeVSync;
		addOption(option);
		#end

		#if !html5 //Apparently other framerates isn't correctly supported on Browser? Probably it has some V-Sync shit enabled by default, idk
		var option:Option = new Option('Framerate Mode',
			'Choose how the engine handles update/draw timing.\nBase matches Psych Engine, Fixed is lighter, Interpolated is smoother.\nRestart the game to apply changes.',
			'framerateMode',
			STRING,
			ClientPrefs.FRAMERATE_MODES);
		addOption(option);

		var option:Option = new Option('Framerate',
			"Pretty self explanatory, isn't it?\nRestart the game to apply changes.",
			'framerate',
			INT);
		addOption(option);

		final refreshRate:Int = FlxG.stage.application.window.displayMode.refreshRate;
		option.minValue = #if mobile 30 #else 60 #end;
		option.maxValue = 240;
		option.defaultValue = Std.int(FlxMath.bound(refreshRate, option.minValue, option.maxValue));
		option.displayFormat = '%v FPS';
		#end

		#if windows
		var option:Option = new Option('Fullscreen Mode',
			'Borderless is capped to 1080p for better shader performance. Borderless Fix uses native monitor resolution.',
			'fullscreenMode',
			STRING,
			['Borderless', 'Borderless Fix', 'Exclusive']);
		addOption(option);
		#end

		super();
		insert(1, boyfriend);
	}

	#if SEREIN_3D
	override function updateTextFrom(option:Option)
	{
		if (option.variable == 'scene3dModel')
		{
			// Only the displayed text is shortened; the saved asset path stays intact.
			var path = Std.string(option.getValue());
			if (option.child != null) option.child.setScale(1);
			option.text = compactModelText(SceneModelCatalog.label(path), 24);
			if (option.child != null)
			{
				var valueText:objects.AttachedText = cast option.child;
				var rowText:Alphabet = cast valueText.sprTracker;
				var availableWidth = Math.max(160, FlxG.width - rowText.startPosition.x - valueText.offsetX - 50);
				if (valueText.width > availableWidth) valueText.setScale(availableWidth / valueText.width);
			}
			option.description = scene3dModelDescription + (path != '' ? '\nFile: ' + compactModelText(path, 52) : '');
			if (getCurrentOption() == option && descText != null)
			{
				descText.text = option.description;
				descText.screenCenter(Y);
				descText.y += 270;
				descBox.setPosition(descText.x - 10, descText.y - 10);
				descBox.setGraphicSize(Std.int(descText.width + 20), Std.int(descText.height + 25));
				descBox.updateHitbox();
			}
			return;
		}
		super.updateTextFrom(option);
	}

	static function compactModelText(value:String, limit:Int):String
	{
		if (value.length <= limit) return value;
		var prefixLength = Std.int((limit - 3) / 2);
		return value.substr(0, prefixLength) + '...' + value.substr(value.length - (limit - prefixLength - 3));
	}

	override function update(elapsed:Float)
	{
		if (opening3DPreview) return;
		var inputReady = nextAccept <= 0 && !playingIntroTransition && !closingTransition && !bindingKey;
		super.update(elapsed);
		if (inputReady && !closingTransition && !controls.BACK && controls.ACCEPT
			&& getCurrentOption() == scene3dModelOption)
		{
			if (callOnCompanionScript('onOptionAccept', [getCurrentOption(), getCurrentOptionIndex()]) == Function_Stop)
				return;
			opening3DPreview = true;
			ClientPrefs.saveSettings();
			FlxG.sound.play(Paths.sound('confirmMenu'));
			controls.isInSubstate = false;
			// Replacing the open substate with a fade would trigger the dashboard return route.
			FlxTransitionableState.skipNextTransIn = true;
			MusicBeatState.switchState(new Scene3DPreviewState(true, OptionsState.returnToDashboard));
		}
	}
	#end

	function onChangeAntiAliasing()
	{
		for (sprite in members)
		{
			var sprite:FlxSprite = cast sprite;
			if(sprite != null && (sprite is FlxSprite) && !(sprite is FlxText)) {
				sprite.antialiasing = ClientPrefs.data.antialiasing;
			}
		}
	}

	#if native
	function onChangeVSync()
	{
		lime.app.Application.current.window.vsync = ClientPrefs.data.vsync;
		ClientPrefs.applyFramePacing();
	}
	#end

	function onChangeFPSCounterMode()
	{
		ClientPrefs.normalizeFPSCounterPrefs();
		if (Main.fpsVar != null)
			Main.fpsVar.applyPrefs();
	}

	override function changeSelection(change:Int = 0)
	{
		super.changeSelection(change);
		boyfriend.visible = (antialiasingOption == curSelected);
	}

	override function destroy()
	{
		#if windows
		if (initialFullscreenMode != ClientPrefs.data.fullscreenMode && backend.WindowMode.isFullscreen())
			backend.WindowMode.reapplyFullscreenPreference();
		#end
		super.destroy();
	}
}
