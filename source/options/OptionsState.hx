package options;

import states.MainMenuState;
import backend.StageData;

class OptionsState extends MusicBeatState
{
	public static inline var SUBSTATE_TITLE_X:Float = 75;
	public static inline var SUBSTATE_TITLE_Y:Float = 45;

	var options:Array<String> = [
		'Note Colors',
		'Controls',
		'Adjust Delay and Combo',
		'Graphics',
		'Visuals',
		'Gameplay',
		'Scripts',
		'Legacy',
		#if MODCHARTS_NOTITG_ALLOWED 'Modchart' #end
		#if TRANSLATIONS_ALLOWED , 'Language' #end,
		#if mobile 'Mobile' #end
	];
	private var grpOptions:FlxTypedGroup<Alphabet>;
	private static var curSelected:Int = 0;
	var lerpSelected:Float = 0;
	public static var menuBG:FlxSprite;
	public static var onPlayState:Bool = false;
	public static var returnToDashboard:Bool = false;
	var initialOption:String;
	var initialVariable:String;
	var directSection:Bool = false;
	public static var substateVisualActive:Bool = false;
	public static var substateReturning:Bool = false;
	public static var substateAnchorX:Float = 0;
	public static var substateAnchorY:Float = 0;
	public static var substateAnchorLabel:String = null;
	public static inline var SUBSTATE_TITLE_SCALE:Float = 0.6;
	public static inline var SUBSTATE_TITLE_ALPHA:Float = 0.4;
	public static inline var SUBSTATE_TITLE_SPAWN_OFFSET:Float = 120;
	public static inline var OPTION_BASE_Y:Float = 274;
	public static inline var OPTION_SPACING_Y:Float = 90;
	public static inline var OPTION_INTRO_SPAWN_X:Float = -420;
	public static inline var OPTION_INTRO_DURATION:Float = 0.46;
	var optionsIntroActive:Bool = true;
	var substateInputBlocked:Bool = false;

	public function new(?initialOption:String, ?dashboard:Null<Bool>, ?initialVariable:String)
	{
		super();
		if (dashboard != null) returnToDashboard = dashboard;
		// Gameplay-origin sections also return to the Serein dashboard.
		this.initialOption = initialOption;
		this.initialVariable = initialVariable;
		directSection = initialOption != null && returnToDashboard;
	}

	public static function clearSubstateTransition():Void
	{
		substateVisualActive = false;
		substateReturning = false;
		substateAnchorX = 0;
		substateAnchorY = 0;
		substateAnchorLabel = null;
	}

	function getDisplayLabel(label:String):String
	{
		return switch (label)
		{
			case 'Note Colors': Language.getPhrase('notes', 'Note Colors');
			case 'Controls': Language.getPhrase('controls', 'Controls');
			case 'Graphics': Language.getPhrase('graphics_menu', 'Graphics Settings');
			case 'Visuals': Language.getPhrase('visuals_menu', 'Visual Settings');
			case 'Gameplay': Language.getPhrase('gameplay_menu', 'Gameplay Settings');
			case 'Scripts': 'Script Compatibility';
			case 'Legacy': Language.getPhrase('legacy_menu', 'Legacy Settings');
			case 'Modchart': Language.getPhrase('modchart_menu', 'Modchart Settings');
			case 'Language': Language.getPhrase('language_menu', 'Language');
			case 'Mobile': Language.getPhrase('mobile_settings', 'Mobile Settings');
			default: Language.getPhrase('options_$label', label);
		}
	}

	function restoreOptionTexts():Void
	{
		if (grpOptions == null || options == null) return;
		for (i in 0...grpOptions.members.length)
		{
			var item = grpOptions.members[i];
			if (item != null && i < options.length)
			{
				item.text = getDisplayLabel(options[i]);
				item.setScale(1);
			}
		}
	}

	function beginSubstateTransition(label:String):Void
	{
		var item:Alphabet = (grpOptions != null && curSelected >= 0 && curSelected < grpOptions.members.length) ? grpOptions.members[curSelected] : null;
		substateVisualActive = true;
		substateReturning = false;
		substateAnchorLabel = label;
		substateAnchorX = item != null ? item.x : SUBSTATE_TITLE_X;
		substateAnchorY = item != null ? item.y : SUBSTATE_TITLE_Y;
		substateInputBlocked = true;
		if (item != null)
		{
			item.text = getDisplayLabel(label);
			item.setScale(SUBSTATE_TITLE_SCALE);
			item.x = SUBSTATE_TITLE_X - SUBSTATE_TITLE_SPAWN_OFFSET;
			item.y = SUBSTATE_TITLE_Y;
			item.alpha = 0;
		}
	}

	function openSelectedSubstate(label:String) {
		var stop = callOnCompanionScript('onOptionsMenuAccept', [label, curSelected]);
		if (stop == Function_Stop)
			return;

		if (label != "Adjust Delay and Combo"){
			removeTouchPad();
			persistentUpdate = true;
			beginSubstateTransition(label);
		}
		switch(label)
		{
			case 'Note Colors':
				if(ClientPrefs.data.noteRGB) openSubState(ScriptableSubstate.tryCreate('NotesColorSubState', new options.NotesColorSubState()));
				else openSubState(ScriptableSubstate.tryCreate('NotesColorLegacySubState', new options.NotesColorLegacySubState()));
			case 'Controls':
				openSubState(ScriptableSubstate.tryCreate('ControlsSubState', new options.ControlsSubState()));
			case 'Graphics':
				openSubState(ScriptableSubstate.tryCreate('GraphicsSettingsSubState', new options.GraphicsSettingsSubState()));
			case 'Visuals':
				openSubState(ScriptableSubstate.tryCreate('VisualsSettingsSubState', new options.VisualsSettingsSubState()));
			case 'Gameplay':
				openSubState(ScriptableSubstate.tryCreate('GameplaySettingsSubState', new options.GameplaySettingsSubState()));
			case 'Scripts':
				openSubState(ScriptableSubstate.tryCreate('ScriptCompatibilitySubState', new options.ScriptCompatibilitySubState()));
			case 'Legacy':
				openSubState(ScriptableSubstate.tryCreate('LegacySettingsSubState', new options.LegacySettingsSubState()));
			case 'Modchart':
				openSubState(ScriptableSubstate.tryCreate('ModchartSettingsSubState', new options.ModchartSettingsSubState()));
			case 'Adjust Delay and Combo':
				clearSubstateTransition();
				MusicBeatState.switchState(ScriptableState.tryCreate('NoteOffsetState', new options.NoteOffsetState()));
			#if mobile
			case 'Mobile':
				openSubState(ScriptableSubstate.tryCreate('MobileSettingsSubState', new mobile.options.MobileSettingsSubState()));
			#end
			case 'Language':
				openSubState(ScriptableSubstate.tryCreate('LanguageSubState', new options.LanguageSubState()));
			default:
				clearSubstateTransition();
				substateInputBlocked = false;
				#if mobile addTouchPad('UP_DOWN', 'A_B_C'); #end
		}
		if (initialVariable != null && Std.isOfType(subState, BaseOptionsMenu))
		{
			var menu:BaseOptionsMenu = cast subState;
			var rows = menu.getOptionsCopy();
			for (i in 0...rows.length)
				if (rows[i] != null && rows[i].variable == initialVariable) { menu.selectOption(i); break; }
			initialVariable = null;
		}
	}

	var selectorLeft:Alphabet;
	var selectorRight:Alphabet;

	override function create()
	{
		// Compatibility entry points must not construct the old Psych options list.
		if (initialOption == null || options.indexOf(initialOption) < 0)
		{
			MusicBeatState.switchState(new states.SereinOptionsState(onPlayState));
			return;
		}
		clearSubstateTransition();
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF10192C);
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.color = 0xFFFFFFFF;
		bg.updateHitbox();

		bg.screenCenter();
		add(bg);

		#if mobile
		if (controls.mobileC)
		{
			var tipText:FlxText = new FlxText(150, FlxG.height - 24, 0, Language.getPhrase('mobile_controls_tip', 'Press {1} to Go Mobile Controls Menu', [(FlxG.onMobile ? 'C' : 'CTRL or C')]), 16);
			tipText.setFormat("VCR OSD Mono", 17, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			tipText.borderSize = 1.25;
			tipText.scrollFactor.set();
			tipText.antialiasing = ClientPrefs.data.antialiasing;
			add(tipText);
		}
		#end

		grpOptions = new FlxTypedGroup<Alphabet>();
		add(grpOptions);

		for (num => option in options)
		{
			var optionText:Alphabet = new Alphabet(0, 0, Language.getPhrase('options_$option', option), true);
			optionText.targetY = num;
			optionText.isMenuItem = false;
			optionText.changeX = false;
			optionText.changeY = false;
			grpOptions.add(optionText);
		}

		selectorLeft = new Alphabet(0, 0, '>', true);
		add(selectorLeft);
		selectorRight = new Alphabet(0, 0, '<', true);
		add(selectorRight);

		if (initialOption != null && options.indexOf(initialOption) >= 0)
			curSelected = options.indexOf(initialOption);
		lerpSelected = curSelected;
		changeSelection();
		ClientPrefs.saveSettings();

		// Posicionar elementos sin animación inicial
		for (num => item in grpOptions.members)
		{
			var targetY:Float = item.targetY - lerpSelected;
			var centeredX:Float = (FlxG.width - item.width) * 0.5;
			item.x = optionsIntroActive ? Math.min(OPTION_INTRO_SPAWN_X, -item.width - 140) : centeredX;
			item.y = OPTION_BASE_Y + (targetY * OPTION_SPACING_Y);
			item.alpha = 0;
			if (item.targetY == curSelected)
			{
				selectorLeft.x = item.x - 63;
				selectorLeft.y = item.y;
				selectorRight.x = item.x + item.width + 15;
				selectorRight.y = item.y;
			}
		}

		#if mobile addTouchPad('UP_DOWN', 'A_B_C'); #end

		super.create();
		callOnCompanionScript('onOptionsMenuCreatePost', [getOptionsCopy()]);
		if (directSection)
		{
			optionsIntroActive = false;
			grpOptions.visible = false;
			selectorLeft.visible = selectorRight.visible = false;
		}
		else new FlxTimer().start(OPTION_INTRO_DURATION + 0.06, function(_) optionsIntroActive = false);
	}

	override function closeSubState()
	{
		super.closeSubState();
		ClientPrefs.saveSettings();
		backend.SettingsRuntime.apply();
		if (directSection)
		{
			controls.isInSubstate = false;
			exiting = true;
			clearSubstateTransition();
			MusicBeatState.switchState(new states.SereinOptionsState(onPlayState));
			return;
		}
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end
		controls.isInSubstate = false;
		substateInputBlocked = false;
		substateVisualActive = false;
		substateReturning = true;
		restoreOptionTexts();
		for (item in grpOptions.members)
		{
			if (item == null) continue;
			item.x -= 180;
			item.alpha = 0;
		}
		#if mobile
		removeTouchPad();
		addTouchPad('UP_DOWN', 'A_B_C');
		#end
		persistentUpdate = true;
	}

	var exiting = false;
	override function update(elapsed:Float) {
		super.update(elapsed);

		lerpSelected = FlxMath.lerp(curSelected, lerpSelected, Math.exp(-elapsed * 9.6));

		for (num => item in grpOptions.members)
		{
			var targetY:Float = item.targetY - lerpSelected;
			var targetX:Float = (FlxG.width - item.width) * 0.5;
			var desiredY:Float = OPTION_BASE_Y + (targetY * OPTION_SPACING_Y);
			var targetScale:Float = 1;
			var targetAlpha:Float = 0.6;

			if (substateVisualActive)
			{
				if (item.targetY == curSelected)
				{
					targetX = SUBSTATE_TITLE_X;
					desiredY = SUBSTATE_TITLE_Y;
					targetScale = SUBSTATE_TITLE_SCALE;
					targetAlpha = SUBSTATE_TITLE_ALPHA;
				}
				else
				{
					targetX = -item.width - 80;
					desiredY -= 70;
					targetAlpha = 0;
				}
			}
			else if (substateReturning)
			{
				targetX = (FlxG.width - item.width) * 0.5;
			}
			else if (optionsIntroActive)
			{
				targetX = (FlxG.width - item.width) * 0.5;
			}
			if (item.targetY == curSelected && !substateVisualActive)
				targetAlpha = 1;

			var moveLerp:Float = Math.exp(-elapsed * (optionsIntroActive ? 7.2 : 10.2));
			item.x = FlxMath.lerp(targetX, item.x, moveLerp);
			item.y = FlxMath.lerp(desiredY, item.y, moveLerp);
			item.setScale(FlxMath.lerp(targetScale, item.scale.x, Math.exp(-elapsed * 10.2)));
			item.alpha = FlxMath.lerp(targetAlpha, item.alpha, moveLerp);
			if (item.targetY == curSelected && !substateVisualActive)
			{
				selectorLeft.x = item.x - 63;
				selectorLeft.y = item.y;
				selectorRight.x = item.x + item.width + 15;
				selectorRight.y = item.y;
			}
		}

		selectorLeft.alpha = substateVisualActive ? 0 : 1;
		selectorRight.alpha = substateVisualActive ? 0 : 1;
		if (substateReturning && curSelected < grpOptions.members.length && grpOptions.members[curSelected] != null
			&& Math.abs(grpOptions.members[curSelected].x - ((FlxG.width - grpOptions.members[curSelected].width) * 0.5)) < 4)
			substateReturning = false;

		if (!exiting && initialOption != null && !optionsIntroActive && subState == null)
		{
			var requested = initialOption;
			initialOption = null;
			if (selectOptionByLabel(requested)) openSelectedSubstate(requested);
			return;
		}
		if(!exiting && !substateInputBlocked && subState == null) {
			if (controls.UI_UP_P)
				changeSelection(-1);
			if (controls.UI_DOWN_P)
				changeSelection(1);

			#if mobile
			if (controls.mobileC && ((touchPad != null && touchPad.buttonC.justPressed) || FlxG.keys.justPressed.CONTROL))
			{
				persistentUpdate = false;
				openSubState(ScriptableSubstate.tryCreate('MobileControlSelectSubState', new mobile.substates.MobileControlSelectSubState()));
				return;
			}
			#end

			if (controls.BACK)
			{
				var stop = callOnCompanionScript('onOptionsMenuBack', [curSelected, getSelectedOptionLabel()]);
				if (stop == Function_Stop)
					return;
				exiting = true;
				ClientPrefs.saveSettings();
				backend.SettingsRuntime.apply();
				FlxG.sound.play(Paths.sound('cancelMenu'));
				if(onPlayState)
				{
					clearSubstateTransition();
					StageData.loadDirectory(PlayState.SONG);
					LoadingState.loadAndSwitchState(new PlayState());
					if (FlxG.sound.music != null) FlxG.sound.music.volume = 0;
				}
				else
				{
					clearSubstateTransition();
					MusicBeatState.switchState(returnToDashboard ? new states.SereinOptionsState(onPlayState) : new MainMenuState());
				}
			}
			else if (controls.ACCEPT && options != null && options.length > 0) openSelectedSubstate(options[curSelected]);
		}
	}

	function changeSelection(change:Int = 0)
	{
		if (options == null || options.length == 0)
			return;

		curSelected = FlxMath.wrap(curSelected + change, 0, options.length - 1);

		for (num => item in grpOptions.members)
		{
			item.targetY = num;
		}

		callOnCompanionScript('onOptionsMenuSelectionChange', [curSelected, getSelectedOptionLabel()]);
		if(change != 0) FlxG.sound.play(Paths.sound('scrollMenu'));
	}

	public function getOptionsCopy():Array<String>
		return options != null ? options.copy() : [];

	public function getSelectedOptionIndex():Int
		return curSelected;

	public function getSelectedOptionLabel():String
		return (options != null && curSelected >= 0 && curSelected < options.length) ? options[curSelected] : null;

	public function getOptionAt(index:Int):String
		return (options != null && index >= 0 && index < options.length) ? options[index] : null;

	public function selectOption(index:Int):Void
	{
		if (options == null || options.length < 1) return;
		curSelected = FlxMath.wrap(index, 0, options.length - 1);
		lerpSelected = curSelected;
		changeSelection(0);
	}

	public function selectOptionByLabel(label:String):Bool
	{
		if (options == null || label == null) return false;
		var index = options.indexOf(label);
		if (index < 0) return false;
		selectOption(index);
		return true;
	}

	public function setOptionsList(newOptions:Array<String>):Void
	{
		options = (newOptions != null) ? newOptions.copy() : [];
		if (curSelected >= options.length)
			curSelected = Std.int(Math.max(0, options.length - 1));
		rebuildOptionsVisuals();
	}

	public function addOption(label:String):Void
	{
		if (label == null) return;
		if (options == null) options = [];
		options.push(label);
		rebuildOptionsVisuals();
	}

	public function removeOption(label:String):Bool
	{
		if (options == null || label == null) return false;
		var index = options.indexOf(label);
		if (index < 0) return false;
		options.splice(index, 1);
		if (curSelected >= options.length)
			curSelected = Std.int(Math.max(0, options.length - 1));
		rebuildOptionsVisuals();
		return true;
	}

	public function openCurrentOption():Void
	{
		var label = getSelectedOptionLabel();
		if (label != null)
			openSelectedSubstate(label);
	}

	public function rebuildOptionsVisuals():Void
	{
		if (grpOptions == null) return;

		for (i in 0...grpOptions.members.length)
		{
			var item = grpOptions.members[0];
			item.kill();
			grpOptions.remove(item, true);
			item.destroy();
		}

		if (options == null)
			options = [];

		for (num => option in options)
		{
			var optionText:Alphabet = new Alphabet(0, 0, Language.getPhrase('options_$option', option), true);
			optionText.targetY = num;
			optionText.isMenuItem = false;
			optionText.changeX = false;
			optionText.changeY = false;
			grpOptions.add(optionText);
		}

		if (options.length > 0)
		{
			curSelected = Std.int(FlxMath.bound(curSelected, 0, options.length - 1));
			lerpSelected = curSelected;
			changeSelection(0);
		}
		else
		{
			curSelected = 0;
			lerpSelected = 0;
		}

		callOnCompanionScript('onOptionsMenuRebuild', [getOptionsCopy()]);
	}

	override function destroy()
	{
		// Reloading the save here discarded edits when a script changed state directly.
		ClientPrefs.saveSettings();
		super.destroy();
	}
}
