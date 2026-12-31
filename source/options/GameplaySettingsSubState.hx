package options;

class GameplaySettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('gameplay_menu', 'Gameplay Settings');
		rpcTitle = 'Gameplay Settings Menu'; //for Discord Rich Presence

		//I'd suggest using "Downscroll" as an example for making your own option since it is the simplest here
		var option:Option = new Option('Downscroll', //Name
			'If checked, notes go Down instead of Up, simple enough.', //Description
			'downScroll', //Save data variable name
			BOOL); //Variable type
		addOption(option);

		addOption(new Option('Auto Song Preview',
			'Preview the highlighted instrumental in the new Freeplay menu. Manual playback stays available.',
			'autoFreeplayPreview', BOOL));

		#if lime_miniaudio
		addOption(new Option('Stream Song Audio',
			'Read loose song files during playback to reduce memory use. Turn off if storage is slow. Applies to the next song.',
			'streamSongAudio', BOOL));
		#end

		var option:Option = new Option('Middlescroll',
			'If checked, your notes get centered.',
			'middleScroll',
			BOOL);
		addOption(option);

		var option:Option = new Option('Opponent Notes',
			'If unchecked, opponent notes get hidden.',
			'opponentStrums',
			BOOL);
		addOption(option);

		var option:Option = new Option('Ghost Tapping',
			"If checked, you won't get misses from pressing keys\nwhile there are no notes able to be hit.",
			'ghostTapping',
			BOOL);
		addOption(option);
		
		var option:Option = new Option('Bad and Shit Break Combo',
			"If checked, hitting Bad or Shit notes will break your combo\nand count as Combo Breaks instead of just Misses.",
			'badShitBreakCombo',
			BOOL);
		addOption(option);
		
		var option:Option = new Option('Auto Pause',
			"If checked, the game automatically pauses if the screen isn't on focus.",
			'autoPause',
			BOOL);
		addOption(option);
		option.onChange = onChangeAutoPause;

		#if windows
		var option:Option = new Option('Windows GDI Effects',
			'Allows Windows desktop GDI effects. Keep disabled unless you explicitly want mods to use them.',
			'windowsGDIEffects',
			BOOL);
		addOption(option);
		option.onChange = onChangeWindowsGDIEffects;
		#end

		var option:Option = new Option('Pop Up Score',
			"If unchecked, hitting notes won't make \"sick\", \"good\".. and combo popups\n(Useful for low end " + Main.platform + ").",
			'popUpRating',
			BOOL);
		addOption(option);

		var option:Option = new Option('Disable Reset Button',
			"If checked, pressing Reset won't do anything.",
			'noReset',
			BOOL);
		addOption(option);

		#if mobile
		var option:Option = new Option('Game Over Vibration',
			"If checked, your device will vibrate at game over.",
			'gameOverVibration',
			BOOL);
		addOption(option);
		option.onChange = onChangeVibration;
		addOption(new Option('Stage Vibration','Allow short vibration cues from native stages.','stageVibration',BOOL));
		#end
		
		var option:Option = new Option('Sustains as One Note',
			"If checked, Hold Notes can't be pressed if you miss,\nand count as a single Hit/Miss.\nUncheck this if you prefer the old Input System.",
			'guitarHeroSustains',
			BOOL);
		addOption(option);

		var option:Option = new Option('Hitsound in what way',
			'If checked, note and keys do a hitsound when pressed!, else just when notes are hit!',
			'hitsoundType',
			STRING,
			['None', 'Keys', 'Notes']);
		addOption(option);
		
		var option:Option = new Option('Hitsound Volume',
			'Funny notes does \"Tick!\" when you hit them.',
			'hitsoundVolume',
			PERCENT);
		addOption(option);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		option.onChange = onChangeHitsoundVolume;

		var option:Option = new Option('Hitsound',
			'Funny notes does \"Any Sound\" when you hit them.',
			'hitSounds',
			STRING,
			['None', 'quaver', 'osu', 'clap', 'camellia', 'stepmania', '21st century humor', 'vine boom', 'sexus']);
		addOption(option);
		option.onChange = onChangeHitsound;

		var option:Option = new Option('Rating Offset',
			'Changes how late/early you have to hit for a "flawless!!"\nHigher values mean you have to hit later.',
			'ratingOffset',
			INT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 20;
		option.minValue = -30;
		option.maxValue = 30;
		addOption(option);

		var option:Option = new Option('Flawless!! Hit Window',
			'Changes the amount of time you have\nfor hitting a "Flawless!!" in milliseconds.',
			'flawlessWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 5;
		option.minValue = 15.0;
		option.maxValue = 25.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Sick! Hit Window',
			'Changes the amount of time you have\nfor hitting a "Sick!" in milliseconds.',
			'sickWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 15;
		option.minValue = 15.0;
		option.maxValue = 45.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Good Hit Window',
			'Changes the amount of time you have\nfor hitting a "Good" in milliseconds.',
			'goodWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 30;
		option.minValue = 15.0;
		option.maxValue = 90.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Bad Hit Window',
			'Changes the amount of time you have\nfor hitting a "Bad" in milliseconds.',
			'badWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 60;
		option.minValue = 15.0;
		option.maxValue = 135.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Safe Frames',
			'Changes how many frames you have for\nhitting a note earlier or late.',
			'safeFrames',
			FLOAT);
		option.scrollSpeed = 5;
		option.minValue = 2;
		option.maxValue = 10;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Accuracy System',
			"Choose the accuracy calculation system:\nWife3 - StepMania precision timing\nPsych - Rating mod based\nSimple - Basic hits/total\nosu!mania - Weighted judgement system\nDJMAX - Combo bonus system\nITG - Dance Points system\n\n",
			'accuracySystem',
			STRING,
			['Wife3', 'Psych', 'Simple', 'osu!mania', 'DJMAX', 'ITG']);
		addOption(option);

		var option:Option = new Option('System Score Multiplier',
			"Choose the scoring system for note hits",
			'systemScoreMultiplier',
			STRING,
			['Psych', 'Codename']);
		addOption(option);

		addOption(new Option('Restart Style', 'V-Slice skips restart transitions; Psych uses the classic state restart. Both reset gameplay safely.', 'restartStyle', STRING, ['V-Slice', 'Psych']));
		var pulse = new Option('Beat Zoom', 'Configurable beat pulses when the chart has no authored bopping. Camera Zooms must also be enabled.', 'beatZoom', BOOL);
		addOption(pulse);
		for(spec in [
		 {name:'Beat Zoom: Game',key:'beatZoomGame',max:1.0,step:0.01,desc:'Game camera pulse amount before global camera strength scaling.'},
		 {name:'Beat Zoom: HUD',key:'beatZoomHUD',max:1.0,step:0.005,desc:'HUD pulse amount before global HUD strength scaling.'},
		 {name:'Beat Zoom: Decay',key:'beatZoomDecay',max:30.0,step:0.5,desc:'Return speed in inverse seconds. Higher is faster.'},
		 {name:'Camera Base Zoom',key:'cameraBaseZoom',max:4.0,step:0.05,desc:'0 uses the stage zoom. Try 0.5 for a wider camera.'}
		]) {
		 var zoom = new Option(spec.name,spec.desc,spec.key,FLOAT);
		 zoom.minValue = spec.key == 'beatZoomDecay' ? 0.1 : 0;
		 zoom.maxValue = spec.max;
		 zoom.changeValue = spec.step;
		 zoom.decimals = 3;
		 zoom.scrollSpeed = 1;
		 addOption(zoom);
		}
		var interval = new Option('Beat Zoom: Every N Beats','Number of beats between automatic pulses (1–64). Chart-authored bopping takes priority.','beatZoomInterval',INT);
		interval.minValue=1;interval.maxValue=64;interval.changeValue=1;addOption(interval);

		super();
	}

	var daHitSound:FlxSound = new FlxSound();

	function onChangeHitsound()
	{
		if (ClientPrefs.data.hitSounds != "None" && ClientPrefs.data.hitsoundVolume != 0)
		{
			daHitSound.loadEmbedded(Paths.sound('hitsounds/${ClientPrefs.data.hitSounds}'));
			daHitSound.volume = ClientPrefs.data.hitsoundVolume;
			daHitSound.play();
		}
	}

	function onChangeHitsoundVolume()
	{
		if (ClientPrefs.data.hitSounds != "None")
		{
			daHitSound.loadEmbedded(Paths.sound('hitsounds/${ClientPrefs.data.hitSounds}'));
			daHitSound.volume = ClientPrefs.data.hitsoundVolume;
			daHitSound.play();
		}
		else
			FlxG.sound.play(Paths.sound('hitsound'), ClientPrefs.data.hitsoundVolume);
	}

	function onChangeAutoPause()
		FlxG.autoPause = ClientPrefs.data.autoPause;

	#if windows
	function onChangeWindowsGDIEffects()
	{
		if (!ClientPrefs.data.windowsGDIEffects)
			slushithings.windows.WindowsAPI.stopGDIThread();
	}
	#end

	function onChangeVibration()
	{
		if(ClientPrefs.data.gameOverVibration)
			lime.ui.Haptic.vibrate(0, 500);
	}
}
