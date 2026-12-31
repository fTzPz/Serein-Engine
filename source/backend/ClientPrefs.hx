package backend;

import flixel.util.FlxSave;
import flixel.input.keyboard.FlxKey;
import flixel.input.gamepad.FlxGamepadInputID;

import states.TitleState;

// Add a variable here and it will get automatically saved
@:structInit class SaveVariables {
	public var restartStyle:String = 'V-Slice';
	public var autoFreeplayPreview:Bool = true;
	public var freeplayPackVideos:Bool = false;
	public var trustedSongClasses:Bool = false;
	public var strumlineBackgroundOpacity:Float = 0;
	public var cameraMovement:Bool = false;
	public var cameraMovementAmount:Int = 20;
	public var modcharts:Bool = true;
	public var isolateScriptErrors:Bool = false;
	public var scriptRuntime:String = 'Both'; // Both, HX / SScript, Lua, Off
	public var autoFullscreen:Bool = false;
	public var boostFramerate:Bool = false;
	public var boostSensitivity:String = 'Normal';
	public var debugDisplay:String = 'Simple';
	public var debugDisplayBGOpacity:Float = 0.35;
	public var debugDisplayOffsetX:Int = 10;
	public var legacyModCompatibility:Bool = true;
	public var cursing:Bool = true;
	public var violence:Bool = true;
	public var legacyArrowHSV:Array<Array<Int>> = [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]];
	public var loadingScreen:Bool = true;
	// Mobile and Mobile Controls Releated
	public var extraButtons:String = "NONE"; // mobile extra button option
	public var hitboxPos:Bool = true; // hitbox extra button position option
	public var dynamicColors:Bool = true; // yes cause its cool -Karim
	public var controlsAlpha:Float = FlxG.onMobile ? 0.6 : 0;
	public var showTouchPointer:Bool = true; // show touch pointer indicator (like Android dev option)
	public var showMobileDebugButtons:Bool = false; // show the trace button on mobile
	public var screensaver:Bool = false;
	public var infinityDisplay:Bool = false; // Extend viewport vertically for modern screens while keeping game at 16:9
	#if android
	public var androidOptimizationsApplied:Bool = false; // One-time optimization flag
	public var androidOptimizationProfileVersion:Int = 0;
	#end
	public var hitboxType:String = "Gradient"; // Legacy mod API.
	public var hitboxStyle:String = 'Serein Glow';
	public var hitboxColors:String = 'Serein';
	public var hitboxRGB:Array<Int> = [0xFF6CAFFF,0xFF55DDE0,0xFFA7A0FF,0xFFFF9CC8];
	public var hitboxMode:String = 'Four Lanes';
	public var hitboxInvisible:Bool = false;
	public var hitboxImageFit:String = 'Fit';
	public var hitboxImageTint:Bool = false;
	public var serein3DMode:Bool = false; // Allow stage-authored 2.5D floor; Away3D uses scene3dEnabled.
	public var popUpRating:Bool = true;
	public var versionTextOnGameplay:Bool = false;
	public var gameOverVibration:Bool = false;
	public var stageVibration:Bool = false;
	public var fpsRework:Bool = false;
	public var framerateMode:String = 'Psych';
	public var mobileReceptorAlign:Bool = false; // Align receptors with hitbox lanes (mobile only, may break scripts)
	#if windows
	public var fullscreenMode:String = 'Borderless'; // 'Borderless', 'Borderless Fix', 'Exclusive'
	public var windowsGDIEffects:Bool = false; // Requires manual user consent in Gameplay Settings
	#end
	public var accuracySystem:String = 'Psych'; // 'Wife3', 'Psych', 'Simple', 'osu!mania', 'DJMAX', 'ITG'
	public var badShitBreakCombo:Bool = false; // When true, Bad and Shit will break the combo
	public var systemScoreMultiplier:String = 'Psych'; // 'Psych', 'Codename'
	public var downScroll:Bool = false;
	public var middleScroll:Bool = false;
	public var opponentStrums:Bool = true;
	public var showFPS:Bool = true;
	public var vsync:Bool = false;
	public var fpsCounterMode:String = #if mobile 'Visible No Background' #else 'Visible with Background' #end; // FPS counter visibility/detail mode
	public var fpsDebugLevel:Int = #if mobile 1 #else 2 #end; // Legacy FPSCounter debug level (persistent)
	public var showWatermark:Bool = false;
	public var flashing:Bool = true;
	public var autoPause:Bool = true;
	public var lowerVolumeOnFocusLost:Bool = false;
	public var antialiasing:Bool = true;
	#if windows
	public var changeWindowBorderColorWithNoteHit:Bool = false; // Changes window border color on note hit (Windows 11 only)
	#end
	public var noteSkin:String = 'Default';
	public var noteRGB:Bool = true;
	public var splashSkin:String = 'Psych';
	public var splashAlpha:Float = 0.6;
	public var colorQuantization:Bool = false; // StepMania-style color quantization
	public var menuAccentColor:String = 'Red';
	public var menuAccentColorCustom:Int = 0xFFEF3153;
	public var menuDarkTheme:Bool = true;
	public var menuThemeMode:String = 'Dark';
	public var lowQuality:Bool = false;
	public var shaders:Bool = true;
	// Native 3D scenes are separate from the modchart camera projection.
	public var scene3dEnabled:Bool = true;
	public var scene3dModel:String = ''; // Empty keeps each scene's authored model.
	public var colorblindMode:String = 'None';
	public var cacheOnGPU:Bool = #if !switch false #else true #end; // GPU Caching made by Raltyro
	public var framerate:Int = 60;
	public var storageType:String = 'INTERNAL';
	public var musicVolume:Float = 1;
	public var gameplayProfile:String = "Auto";
	public var instrumentalVolume:Float = 1;
	public var playerVoiceVolume:Float = 1;
	public var opponentVoiceVolume:Float = 1;
	public var backingVoiceVolume:Float = 1;
	public var sfxVolume:Float = 1;
	public var codenameColorHealthBar:Bool = true;
	public var codenamePixelPerfect:Bool = true;
	public var streamSongAudio:Bool = true;
	public var codenameStreamedMusic:Bool = false;
	public var codenameStreamedVocals:Bool = false;
	public var codenameQuality:Int = 2;
	public var codenameDevMode:Bool = false;
	public var codenameAllowConfigWarning:Bool = true;
	public var mobileAutoFPS:Bool = true;
	public var mobilePerformance:String = 'Custom';
	public var desktopAutoFPS:Bool = false;
	public var wideScreen:Bool = false;
	public var mobileShaderPrecision:String = 'High';
	public var extraHints:String = 'NONE';
	public var hitbox2:Bool = false;
	public var selectedPlayer:String = 'auto';
	public var mobileHaptics:Bool = false;
	public var mobileXKey:String = 'X';
	public var mobileYKey:String = 'Y';
	public var mobileExtra1Key:String = 'SPACE';
	public var mobileExtra2Key:String = 'SHIFT';
	public var camZooms:Bool = true;
	public var cameraPulseStrength:Float = 1;
	public var hudPulseStrength:Float = 1;
	public var beatZoom:Bool = false;
	public var beatZoomGame:Float = 0.15;
	public var beatZoomHUD:Float = 0.015;
	public var beatZoomInterval:Int = 4;
	public var beatZoomDecay:Float = 12;
	public var cameraBaseZoom:Float = 0;
	public var hideHud:Bool = false;
	public var hideSustainSplash:Bool = true;
	public var showKeyViewer:Bool = false;
	public var iconBounceType:String = 'Default';
	public var judgementCounter:Bool = false;
	public var showRating:Bool = true;
	public var showCombo:Bool = false;
	public var showComboNum:Bool = true;
	public var comboInGame:Bool = false;
	public var nfRatingStyle:Bool = false;
	public var showEndCountdown:Bool = false; // Enables/disables the end countdown
	public var endCountdownSeconds:Int = 10;  // End countdown seconds (10-30)
	public var camera3dEnabled:Bool = true; // Enables 3D camera transformations
	public var zScale:Float = 1.0; // Z-axis depth scale (0.1-5.0)
	public var renderArrowPaths:Bool = false; // Renders arrow trajectory lines (performance intensive)
	public var styledArrowPaths:Bool = false; // Applies colors/transparency to arrow paths
	public var arrowPathBoundary:Int = 300; // Pixels beyond screen to render paths (0-1000)
	public var optimizeHolds:Bool = false; // Optimizes hold rendering (not recommended for complex modcharts)
	public var holdsBehindStrum:Bool = false; // Renders sustains behind strum line
	public var holdEndScale:Float = 1.0; // Scale multiplier for hold note endings (0.1-3.0)
	public var holdCacheEnabled:Bool = true; // Hold graphics cache for performance
	public var holdAlphaDivisions:Int = 20; // Pre-calculated alpha variants (10-30)
	public var columnSpecificModifiers:Bool = true; // Enables per-lane modifier calculations
	public var modchartDebug:Bool = false; // Shows the NotITG-style modchart debug overlay

	public var noteOffset:Int = 0;
	public var arrowRGB:Array<Array<FlxColor>> = [
		[0xFFC24B99, 0xFFFFFFFF, 0xFF3C1F56],
		[0xFF00FFFF, 0xFFFFFFFF, 0xFF1542B7],
		[0xFF12FA05, 0xFFFFFFFF, 0xFF0A4447],
		[0xFFF9393F, 0xFFFFFFFF, 0xFF651038]];
	public var arrowRGBPixel:Array<Array<FlxColor>> = [
		[0xFFE276FF, 0xFFFFF9FF, 0xFF60008D],
		[0xFF3DCAFF, 0xFFF4FFFF, 0xFF003060],
		[0xFF71E300, 0xFFF6FFE6, 0xFF003100],
		[0xFFFF884E, 0xFFFFFAF5, 0xFF6C0000]];
	public var arrowHSV:Array<Array<Float>> = [
		[0, 0, 0],
		[0, 0, 0],
		[0, 0, 0],
		[0, 0, 0]
	];

	public var ghostTapping:Bool = true;
	public var timeBarType:String = 'Time Left';
	public var shadedTimeBar:Bool = false;
	public var scoreZoom:Bool = true;
	public var timeBump:Bool = false;
	public var noReset:Bool = false;
	public var healthBarAlpha:Float = 1;
	public var smoothHealthBar:Bool = true;
	public var smoothHPBug:Bool = false;
	public var usePsychScoreText:Bool = true;
	public var hitsoundVolume:Float = 0;
	public var hitSounds:String = "None";
	public var hitsoundType:String = "None";
	public var pauseMusic:String = 'Tea Time';
	public var checkForUpdates:Bool = false;
	public var comboStacking:Bool = true;
	public var gameplaySettings:Map<String, Dynamic> = [
		'scrollspeed' => 1.0,
		'scrolltype' => 'multiplicative',
		// anyone reading this, amod is multiplicative speed mod, cmod is constant speed mod, and xmod is bpm based speed mod.
		// an amod example would be chartSpeed * multiplier
		// cmod would just be constantSpeed = chartSpeed
		// and xmod basically works by basing the speed on the bpm.
		// iirc (beatsPerSecond * (conductorToNoteDifference / 1000)) * noteSize (110 or something like that depending on it, prolly just use note.height)
		// bps is calculated by bpm / 60
		// oh yeah and you'd have to actually convert the difference to seconds which I already do, because this is based on beats and stuff. but it should work
		// just fine. but I wont implement it because I don't know how you handle sustains and other stuff like that.
		// oh yeah when you calculate the bps divide it by the songSpeed or rate because it wont scroll correctly when speeds exist.
		// -kade
		'songspeed' => 1.0,
		'healthgain' => 1.0,
		'healthloss' => 1.0,
		'instakill' => false,
		'practice' => false,
		'botplay' => false,
		'opponentdrain' => false,
		'drainstrength' => 1.0,
		'drainfloor' => 0.10,
		'drainsinglechord' => false,
		'opponentplay' => false,
		'perfect' => false, // Perfect Mode - insta-kill on any judgement below Sick
		'nodroppenalty' => false // Hold drops don't cause misses
	];

	public var comboOffset:Array<Int> = [0, 0, 0, 0];
	public var keyViewerOffset:Array<Int> = [0, 0]; // X, Y offset for key viewer
	public var keyViewerColor:String = 'Gray'; // Color name for key viewer
	public var ratingOffset:Int = 0;
	public var flawlessWindow:Float = 20.0;
	public var sickWindow:Float = 45.0;
	public var goodWindow:Float = 90.0;
	public var badWindow:Float = 135.0;
	public var safeFrames:Float = 10.0;
	public var guitarHeroSustains:Bool = false;
	public var discordRPC:Bool = true;
	public var language:String = 'en-US';
	public var abbreviateScore:Bool = true;
	public var dynamicComboDigits:Bool = false;
	public var newfreeplay:Bool = true;
	public var resultsStateAtEnd:Bool = true;
	public var vanillaTransition:Bool = false; // Use vanilla Psych Engine transition instead of custom
	public var pauseCountdown:Bool = false; // Enable countdown when resuming from pause
	public var heyIntro:Bool = false; // Boyfriend and Girlfriend do Hey! animation on countdown Go!
	public var breakTimer:Bool = false; // Show timer when next notes are approaching
	public var usePsychFreeplay:Bool = true; // Use Psych-style legacy Freeplay instead of PlusEngine Freeplay
	public var useScriptableCustomStates:Bool = false; // Allow scripted state overrides through ScriptableState and CustomState
	public var dragCharacterToMove:Bool = false; // Allow to drag position character with cursor like in Codename Engine
}

class ClientPrefs {
	public static var arrowHSV(get, set):Array<Array<Int>>;
	static function get_arrowHSV():Array<Array<Int>> return data.legacyArrowHSV;
	static function set_arrowHSV(value:Array<Array<Int>>):Array<Array<Int>> return data.legacyArrowHSV = value;
	public static var globalAntialiasing(get, set):Bool;
	static function get_globalAntialiasing():Bool return data.antialiasing;
	static function set_globalAntialiasing(value:Bool):Bool return data.antialiasing = value;
	public static var noteSplashes(get, set):Bool;
	static function get_noteSplashes():Bool return data.splashAlpha > 0;
	static function set_noteSplashes(value:Bool):Bool { data.splashAlpha = value ? 0.6 : 0; return value; }
	public static var controllerMode(get, set):Bool;
	static function get_controllerMode():Bool return Controls.instance != null && Controls.instance.controllerMode;
	static function set_controllerMode(value:Bool):Bool { if(Controls.instance != null) Controls.instance.controllerMode = value; return value; }
	public static var cursing(get, set):Bool;
	static function get_cursing():Bool return data.cursing;
	static function set_cursing(value:Bool):Bool return data.cursing = value;
	public static var violence(get, set):Bool;
	static function get_violence():Bool return data.violence;
	static function set_violence(value:Bool):Bool return data.violence = value;
	// Legacy static preference fields share the normal data object.
	public static var strumlineBackgroundOpacity(get, set):Float;
	static function get_strumlineBackgroundOpacity():Float return data.strumlineBackgroundOpacity;
	static function set_strumlineBackgroundOpacity(value:Float):Float return data.strumlineBackgroundOpacity = value;
	public static var cameraMovement(get, set):Bool;
	static function get_cameraMovement():Bool return data.cameraMovement;
	static function set_cameraMovement(value:Bool):Bool return data.cameraMovement = value;
	public static var cameraMovementAmount(get, set):Int;
	static function get_cameraMovementAmount():Int return data.cameraMovementAmount;
	static function set_cameraMovementAmount(value:Int):Int return data.cameraMovementAmount = value;
	public static var modcharts(get, set):Bool;
	static function get_modcharts():Bool return data.modcharts;
	static function set_modcharts(value:Bool):Bool return data.modcharts = value;
	public static var autoFullscreen(get, set):Bool;
	static function get_autoFullscreen():Bool return data.autoFullscreen;
	static function set_autoFullscreen(value:Bool):Bool return data.autoFullscreen = value;
	public static var vsync(get, set):Bool;
	static function get_vsync():Bool return data.vsync;
	static function set_vsync(value:Bool):Bool return data.vsync = value;
	public static var boostFramerate(get, set):Bool;
	static function get_boostFramerate():Bool return data.boostFramerate;
	static function set_boostFramerate(value:Bool):Bool return data.boostFramerate = value;
	public static var boostSensitivity(get, set):String;
	static function get_boostSensitivity():String return data.boostSensitivity;
	static function set_boostSensitivity(value:String):String return data.boostSensitivity = value;
	public static var debugDisplay(get, set):String;
	static function get_debugDisplay():String return data.debugDisplay;
	static function set_debugDisplay(value:String):String return data.debugDisplay = value;
	public static var debugDisplayBGOpacity(get, set):Float;
	static function get_debugDisplayBGOpacity():Float return data.debugDisplayBGOpacity;
	static function set_debugDisplayBGOpacity(value:Float):Float return data.debugDisplayBGOpacity = value;
	public static var debugDisplayOffsetX(get, set):Int;
	static function get_debugDisplayOffsetX():Int return data.debugDisplayOffsetX;
	static function set_debugDisplayOffsetX(value:Int):Int return data.debugDisplayOffsetX = value;
	public static var legacyModCompatibility(get, set):Bool;
	static function get_legacyModCompatibility():Bool return data.legacyModCompatibility;
	static function set_legacyModCompatibility(value:Bool):Bool return data.legacyModCompatibility = value;
	public static var downScroll(get, set):Bool;
	static function get_downScroll():Bool return data.downScroll;
	static function set_downScroll(value:Bool):Bool return data.downScroll = value;
	public static var middleScroll(get, set):Bool;
	static function get_middleScroll():Bool return data.middleScroll;
	static function set_middleScroll(value:Bool):Bool return data.middleScroll = value;
	public static var opponentStrums(get, set):Bool;
	static function get_opponentStrums():Bool return data.opponentStrums;
	static function set_opponentStrums(value:Bool):Bool return data.opponentStrums = value;
	public static var showFPS(get, set):Bool;
	static function get_showFPS():Bool return data.showFPS;
	static function set_showFPS(value:Bool):Bool return data.showFPS = value;
	public static var flashing(get, set):Bool;
	static function get_flashing():Bool return data.flashing;
	static function set_flashing(value:Bool):Bool return data.flashing = value;
	public static var autoPause(get, set):Bool;
	static function get_autoPause():Bool return data.autoPause;
	static function set_autoPause(value:Bool):Bool return data.autoPause = value;
	public static var antialiasing(get, set):Bool;
	static function get_antialiasing():Bool return data.antialiasing;
	static function set_antialiasing(value:Bool):Bool return data.antialiasing = value;
	public static var noteSkin(get, set):String;
	static function get_noteSkin():String return data.noteSkin;
	static function set_noteSkin(value:String):String return data.noteSkin = value;
	public static var splashSkin(get, set):String;
	static function get_splashSkin():String return data.splashSkin;
	static function set_splashSkin(value:String):String return data.splashSkin = value;
	public static var splashAlpha(get, set):Float;
	static function get_splashAlpha():Float return data.splashAlpha;
	static function set_splashAlpha(value:Float):Float return data.splashAlpha = value;
	public static var lowQuality(get, set):Bool;
	static function get_lowQuality():Bool return data.lowQuality;
	static function set_lowQuality(value:Bool):Bool return data.lowQuality = value;
	public static var shaders(get, set):Bool;
	static function get_shaders():Bool return data.shaders;
	static function set_shaders(value:Bool):Bool return data.shaders = value;
	public static var cacheOnGPU(get, set):Bool;
	static function get_cacheOnGPU():Bool return data.cacheOnGPU;
	static function set_cacheOnGPU(value:Bool):Bool return data.cacheOnGPU = value;
	public static var framerate(get, set):Int;
	static function get_framerate():Int return data.framerate;
	static function set_framerate(value:Int):Int return data.framerate = value;
	public static var camZooms(get, set):Bool;
	static function get_camZooms():Bool return data.camZooms;
	static function set_camZooms(value:Bool):Bool return data.camZooms = value;
	public static var hideHud(get, set):Bool;
	static function get_hideHud():Bool return data.hideHud;
	static function set_hideHud(value:Bool):Bool return data.hideHud = value;
	public static var noteOffset(get, set):Int;
	static function get_noteOffset():Int return data.noteOffset;
	static function set_noteOffset(value:Int):Int return data.noteOffset = value;
	public static var ghostTapping(get, set):Bool;
	static function get_ghostTapping():Bool return data.ghostTapping;
	static function set_ghostTapping(value:Bool):Bool return data.ghostTapping = value;
	public static var timeBarType(get, set):String;
	static function get_timeBarType():String return data.timeBarType;
	static function set_timeBarType(value:String):String return data.timeBarType = value;
	public static var scoreZoom(get, set):Bool;
	static function get_scoreZoom():Bool return data.scoreZoom;
	static function set_scoreZoom(value:Bool):Bool return data.scoreZoom = value;
	public static var noReset(get, set):Bool;
	static function get_noReset():Bool return data.noReset;
	static function set_noReset(value:Bool):Bool return data.noReset = value;
	public static var healthBarAlpha(get, set):Float;
	static function get_healthBarAlpha():Float return data.healthBarAlpha;
	static function set_healthBarAlpha(value:Float):Float return data.healthBarAlpha = value;
	public static var hitsoundVolume(get, set):Float;
	static function get_hitsoundVolume():Float return data.hitsoundVolume;
	static function set_hitsoundVolume(value:Float):Float return data.hitsoundVolume = value;
	public static var pauseMusic(get, set):String;
	static function get_pauseMusic():String return data.pauseMusic;
	static function set_pauseMusic(value:String):String return data.pauseMusic = value;
	public static var checkForUpdates(get, set):Bool;
	static function get_checkForUpdates():Bool return data.checkForUpdates;
	static function set_checkForUpdates(value:Bool):Bool return data.checkForUpdates = value;
	public static var comboStacking(get, set):Bool;
	static function get_comboStacking():Bool return data.comboStacking;
	static function set_comboStacking(value:Bool):Bool return data.comboStacking = value;
	public static var comboOffset(get, set):Array<Int>;
	static function get_comboOffset():Array<Int> return data.comboOffset;
	static function set_comboOffset(value:Array<Int>):Array<Int> return data.comboOffset = value;
	public static var ratingOffset(get, set):Int;
	static function get_ratingOffset():Int return data.ratingOffset;
	static function set_ratingOffset(value:Int):Int return data.ratingOffset = value;
	public static var sickWindow(get, set):Float;
	static function get_sickWindow():Float return data.sickWindow;
	static function set_sickWindow(value:Float):Float return data.sickWindow = value;
	public static var goodWindow(get, set):Float;
	static function get_goodWindow():Float return data.goodWindow;
	static function set_goodWindow(value:Float):Float return data.goodWindow = value;
	public static var badWindow(get, set):Float;
	static function get_badWindow():Float return data.badWindow;
	static function set_badWindow(value:Float):Float return data.badWindow = value;
	public static var safeFrames(get, set):Float;
	static function get_safeFrames():Float return data.safeFrames;
	static function set_safeFrames(value:Float):Float return data.safeFrames = value;
	public static var guitarHeroSustains(get, set):Bool;
	static function get_guitarHeroSustains():Bool return data.guitarHeroSustains;
	static function set_guitarHeroSustains(value:Bool):Bool return data.guitarHeroSustains = value;
	public static var discordRPC(get, set):Bool;
	static function get_discordRPC():Bool return data.discordRPC;
	static function set_discordRPC(value:Bool):Bool return data.discordRPC = value;
	public static var loadingScreen(get, set):Bool;
	static function get_loadingScreen():Bool return data.loadingScreen;
	static function set_loadingScreen(value:Bool):Bool return data.loadingScreen = value;
	public static var language(get, set):String;
	static function get_language():String return data.language;
	static function set_language(value:String):String return data.language = value;

	public static var data:SaveVariables = {};
	public static var defaultData:SaveVariables = {};
	public static var judgementCounter:Bool = false;
	public static final FRAMERATE_MODES:Array<String> = ['Psych', 'Fixed', 'Interpolated'];

	//Every key has two binds, add your key bind down here and then add your control on options/ControlsSubState.hx and Controls.hx
	public static var keyBinds:Map<String, Array<FlxKey>> = [
		//Key Bind, Name for ControlsSubState
		'p2_note_left'=>[LEFT],
		'p2_note_down'=>[DOWN],
		'p2_note_up'=>[UP],
		'p2_note_right'=>[RIGHT],
		'p2_accept'=>[SPACE],
		'p2_back'=>[ESCAPE],
		'p2_pause'=>[ESCAPE],
		'switch_mod'=>[TAB],
		'change_mode'=>[TAB],
		'note_up'		=> [W, UP],
		'note_left'		=> [A, LEFT],
		'note_down'		=> [S, DOWN],
		'note_right'	=> [D, RIGHT],

		'ui_up'			=> [W, UP],
		'ui_left'		=> [A, LEFT],
		'ui_down'		=> [S, DOWN],
		'ui_right'		=> [D, RIGHT],

		'accept'		=> [SPACE, ENTER],
		'back'			=> [BACKSPACE, ESCAPE],
		'pause'			=> [ENTER, ESCAPE],
		'reset'			=> [R],
		'character_select' => [C, NONE],

		'volume_mute'	=> [ZERO],
		'volume_up'		=> [NUMPADPLUS, PLUS],
		'volume_down'	=> [NUMPADMINUS, MINUS],

		'debug_1'		=> [SEVEN],
		'debug_2'		=> [EIGHT],
		'debug_3'		=> [SIX],

		'fullscreen'	=> [F11]
	];
	public static var gamepadBinds:Map<String, Array<FlxGamepadInputID>> = [
		'note_up'		=> [DPAD_UP, Y],
		'note_left'		=> [DPAD_LEFT, X],
		'note_down'		=> [DPAD_DOWN, A],
		'note_right'	=> [DPAD_RIGHT, B],

		'ui_up'			=> [DPAD_UP, LEFT_STICK_DIGITAL_UP],
		'ui_left'		=> [DPAD_LEFT, LEFT_STICK_DIGITAL_LEFT],
		'ui_down'		=> [DPAD_DOWN, LEFT_STICK_DIGITAL_DOWN],
		'ui_right'		=> [DPAD_RIGHT, LEFT_STICK_DIGITAL_RIGHT],

		'accept'		=> [A, START],
		'back'			=> [B],
		'pause'			=> [START],
		'reset'			=> [BACK],
		'character_select' => [X, NONE]
	];
	public static var mobileBinds:Map<String, Array<MobileInputID>> = [
		'note_up'		=> [NOTE_UP],
		'note_left'		=> [NOTE_LEFT],
		'note_down'		=> [NOTE_DOWN],
		'note_right'	=> [NOTE_RIGHT],

		'ui_up'			=> [UP],
		'ui_left'		=> [LEFT],
		'ui_down'		=> [DOWN],
		'ui_right'		=> [RIGHT],

		'accept'		=> [A],
		'back'			=> [B],
		'pause'			=> [#if android NONE #else P #end],
		'reset'			=> [NONE]
	];
	public static var defaultKeys:Map<String, Array<FlxKey>> = null;
	public static var defaultButtons:Map<String, Array<FlxGamepadInputID>> = null;
	public static var defaultMobileBinds:Map<String, Array<MobileInputID>> = null;
	static var controlsSaveCache:FlxSave = null;

	static function getControlsSave():FlxSave
	{
		if (controlsSaveCache == null)
		{
			controlsSaveCache = new FlxSave();
			controlsSaveCache.bind('controls_v3', CoolUtil.getSavePath());
		}
		return controlsSaveCache;
	}

	public static function resetKeys(controller:Null<Bool> = null) //Null = both, False = Keyboard, True = Controller
	{
		if(controller != true)
			for (key in keyBinds.keys())
				if(defaultKeys.exists(key))
					keyBinds.set(key, defaultKeys.get(key).copy());

		if(controller != false)
			for (button in gamepadBinds.keys())
				if(defaultButtons.exists(button))
					gamepadBinds.set(button, defaultButtons.get(button).copy());
	}

	public static function clearInvalidKeys(key:String)
	{
		var keyBind:Array<FlxKey> = keyBinds.get(key);
		var gamepadBind:Array<FlxGamepadInputID> = gamepadBinds.get(key);
		var mobileBind:Array<MobileInputID> = mobileBinds.get(key);
		while(keyBind != null && keyBind.contains(NONE)) keyBind.remove(NONE);
		while(gamepadBind != null && gamepadBind.contains(NONE)) gamepadBind.remove(NONE);
		while(mobileBind != null && mobileBind.contains(NONE)) mobileBind.remove(NONE);
	}

	public static function loadDefaultKeys()
	{
		defaultKeys = keyBinds.copy();
		defaultButtons = gamepadBinds.copy();
		defaultMobileBinds = mobileBinds.copy();
	}

	#if android
	public static function loadStorageTypeEarly():Void
	{
		var save:FlxSave = new FlxSave();
		save.bind('funkin', CoolUtil.getSavePath());
		if (save != null && save.data != null && Reflect.hasField(save.data, 'storageType'))
		{
			var storedType = Reflect.field(save.data, 'storageType');
			if (storedType != null)
			{
				data.storageType = switch (storedType)
				{
					case 'EXTERNAL': 'EXTERNAL';
					case 'INTERNAL', 'EXTERNAL_DATA': 'INTERNAL';
					default: 'INTERNAL';
				};
			}
		}
	}
	#end

	public static function saveSettings() {
		syncThemeModeFlags();
		normalizeFPSCounterPrefs();

		for (key in Reflect.fields(data))
			Reflect.setField(FlxG.save.data, key, Reflect.field(data, key));

		#if ACHIEVEMENTS_ALLOWED Achievements.save(); #end
		FlxG.save.flush();
		#if android
		StorageUtil.saveStorageTypePreference(data.storageType);
		#end

        //Wow counter =p
        Reflect.setField(FlxG.save.data, "judgementCounter", judgementCounter);
		data.judgementCounter = judgementCounter;

		//Placing this in a separate save so that it can be manually deleted without removing your Score and stuff
		var save = getControlsSave();
		save.data.keyboard = keyBinds;
		save.data.gamepad = gamepadBinds;
		save.data.mobile = mobileBinds;
		save.flush();
		FlxG.log.add("Settings saved!");
	}

	static function restorePreference(key:String, value:Dynamic):Void {
		var original = Reflect.field(defaultData, key);
		if (original != null) {
			if (Std.isOfType(original, Bool) && !Std.isOfType(value, Bool)) value = original;
			if (Std.isOfType(original, String) && !Std.isOfType(value, String)) value = key == 'scriptRuntime' ? 'Off' : original;
			if ((Std.isOfType(original, Int) || Std.isOfType(original, Float))
				&& (!(Std.isOfType(value, Int) || Std.isOfType(value, Float)) || !Math.isFinite(value))) value = original;
		}
		switch (key) {
			case 'cameraPulseStrength', 'hudPulseStrength', 'beatZoomGame', 'beatZoomHUD',
				'musicVolume', 'instrumentalVolume', 'playerVoiceVolume', 'opponentVoiceVolume',
				'backingVoiceVolume', 'sfxVolume', 'hitsoundVolume', 'splashAlpha':
				value = Math.max(0, Math.min(1, value));
			case 'cameraBaseZoom': value = Math.max(0, Math.min(4, value));
			case 'beatZoomInterval': value = Std.int(Math.max(1, Math.min(64, value)));
			case 'beatZoomDecay': value = Math.max(0.1, Math.min(30, value));
			case 'scriptRuntime':
				if (!['Both','Auto','HX / SScript','Lua','Off'].contains(value)) value = 'Off';
			default:
		}
		Reflect.setField(data, key, value);
	}

	public static function loadPrefs() {
		#if ACHIEVEMENTS_ALLOWED Achievements.load(); #end

		for (key in Reflect.fields(data))
			if (key != 'gameplaySettings' && Reflect.hasField(FlxG.save.data, key))
				restorePreference(key, Reflect.field(FlxG.save.data, key));

		if (!Reflect.hasField(FlxG.save.data, 'fpsCounterMode'))
		{
			if (Reflect.hasField(FlxG.save.data, 'showFPS') && Reflect.field(FlxG.save.data, 'showFPS') == false)
				data.fpsCounterMode = 'Hidden';
			else if (Reflect.hasField(FlxG.save.data, 'fpsDebugLevel'))
				data.fpsCounterMode = fpsModeFromLegacy(Std.int(Reflect.field(FlxG.save.data, 'fpsDebugLevel')));
		}
		normalizeFPSCounterPrefs();

		var storedFramerateMode:Dynamic = Reflect.field(FlxG.save.data, 'framerateMode');
		if (storedFramerateMode == null)
			data.framerateMode = Reflect.hasField(FlxG.save.data, 'fpsRework') ? ((Reflect.field(FlxG.save.data, 'fpsRework') == false) ? 'Psych' : 'Interpolated') : defaultData.framerateMode;
		else
			data.framerateMode = Std.string(storedFramerateMode);
		data.framerateMode = normalizeFramerateMode(data.framerateMode);
		syncLegacyFpsReworkFlag();
		if (!Reflect.hasField(FlxG.save.data, 'menuThemeMode'))
			data.menuThemeMode = data.menuDarkTheme ? 'Dark' : 'Light';
		syncThemeModeFlags();

		if(Main.fpsVar != null)
			Main.fpsVar.applyPrefs();

		#if (!html5 && !switch)
		FlxG.autoPause = ClientPrefs.data.autoPause;

		if(FlxG.save.data.framerate == null) {
			var refreshRate:Int = defaultData.framerate;
			try
			{
				if (FlxG.stage != null && FlxG.stage.application != null && FlxG.stage.application.window != null)
				{
					var mode = FlxG.stage.application.window.displayMode;
					if (mode != null && mode.refreshRate > 0)
						refreshRate = mode.refreshRate;
				}
			}
			catch (e:Dynamic)
			{
				// Display information may be unavailable during startup.
			}
			data.framerate = Std.int(FlxMath.bound(refreshRate, #if mobile 30 #else 60 #end, 240));
		}
		#end

		if (Reflect.hasField(FlxG.save.data, "judgementCounter"))
            judgementCounter = !!Reflect.field(FlxG.save.data, "judgementCounter");
		    judgementCounter = data.judgementCounter;

		applyFramePacing();

		#if (!html5 && !switch)
		try
		{
			if (FlxG.stage != null && FlxG.stage.application != null && FlxG.stage.application.window != null)
				Reflect.setProperty(FlxG.stage.application.window, 'vsync', data.vsync);
		}
		catch (e:Dynamic)
		{
			// Some targets may not expose window vsync.
		}
		#end

		if(FlxG.save.data.gameplaySettings != null)
		{
			var savedMap:Map<String, Dynamic> = FlxG.save.data.gameplaySettings;
			for (name => value in savedMap)
				data.gameplaySettings.set(name, switch (name)
				{
					case 'drainstrength': HealthDrain.setting(value, 1, 0, HealthDrain.MAX_STRENGTH);
					case 'drainfloor': HealthDrain.setting(value, 0.10, HealthDrain.MIN_FLOOR, HealthDrain.MAX_FLOOR);
					case 'drainsinglechord', 'opponentdrain': value == true;
					default: value;
				});
		}

		MoonSettings.apply();
		FlxG.sound.defaultMusicGroup.volume = FlxMath.bound(data.musicVolume, 0, 1);
		FlxG.sound.defaultSoundGroup.volume = FlxMath.bound(data.sfxVolume, 0, 1);

		// flixel automatically saves your volume!
		if(FlxG.save.data.volume != null)
			FlxG.sound.volume = FlxG.save.data.volume;
		if (FlxG.save.data.mute != null)
			FlxG.sound.muted = FlxG.save.data.mute;

		#if DISCORD_ALLOWED DiscordClient.check(); #end

		// controls on a separate save file
		var save:FlxSave = new FlxSave();
		save.bind('controls_v3', CoolUtil.getSavePath());
		if(save != null)
		{
			if(save.data.keyboard != null)
			{
				var loadedControls:Map<String, Array<FlxKey>> = save.data.keyboard;
				for (control => keys in loadedControls)
					if(keyBinds.exists(control) || control.indexOf('codename_p')==0) keyBinds.set(control, keys);
			}
			if(save.data.gamepad != null)
			{
				var loadedControls:Map<String, Array<FlxGamepadInputID>> = save.data.gamepad;
				for (control => keys in loadedControls)
					if(gamepadBinds.exists(control)) gamepadBinds.set(control, keys);
			}
			if(save.data.mobile != null) {
				var loadedControls:Map<String, Array<MobileInputID>> = save.data.mobile;
				for (control => keys in loadedControls)
					if(mobileBinds.exists(control)) mobileBinds.set(control, keys);
			}
			reloadVolumeKeys();
		}
	}

	public static function applyFramePacing():Void
	{
		data.framerateMode = normalizeFramerateMode(data.framerateMode);
		syncLegacyFpsReworkFlag();

		var safeFramerate:Int = Std.int(FlxMath.bound(data.framerate, 30, 240));
		var drawFramerate:Int = safeFramerate;

		switch (data.framerateMode)
		{
			case 'Psych':
				FlxG.fixedTimestep = false;
				FlxG.updateFramerate = safeFramerate;
				FlxG.drawFramerate = safeFramerate;
				FlxG.maxElapsed = 0.1;

			case 'Fixed':
				FlxG.fixedTimestep = true;
				FlxG.updateFramerate = safeFramerate;
				FlxG.drawFramerate = safeFramerate;
				FlxG.maxElapsed = 1 / safeFramerate;

			default:
				drawFramerate = getInterpolatedDrawFramerate(safeFramerate);
				FlxG.fixedTimestep = true;
				FlxG.updateFramerate = safeFramerate;
				FlxG.drawFramerate = drawFramerate;
				FlxG.maxElapsed = 1 / safeFramerate;
		}

		// VSync can block presentation below the requested update rate.
		// Keep elapsed-time simulation active without changing the saved mode.
		if (data.vsync)
		{
			FlxG.fixedTimestep = false;
			FlxG.maxElapsed = 0.1;
		}

		drawFramerate = FlxG.drawFramerate;

		#if (!html5 && !switch)
		try
		{
			if (FlxG.stage != null)
			{
				FlxG.stage.frameRate = drawFramerate;
				if (FlxG.stage.window != null)
					FlxG.stage.window.frameRate = drawFramerate;
			}
		}
		catch (e:Dynamic)
		{
			// Ignore targets that do not expose window frame rate at runtime.
		}
		#end
	}

	public static function normalizeFPSCounterPrefs():Void
	{
		final modes:Array<String> = ['Hidden', 'Visible No Background', 'Visible with Background', 'Basic Debug', 'Extended Debug'];
		if (data.fpsCounterMode == null || !modes.contains(data.fpsCounterMode))
			data.fpsCounterMode = #if mobile 'Visible No Background' #else 'Visible with Background' #end;

		data.fpsDebugLevel = switch (data.fpsCounterMode)
		{
			case 'Hidden': 0;
			case 'Visible No Background': 1;
			case 'Visible with Background': 2;
			case 'Basic Debug': 3;
			case 'Extended Debug': 4;
			default: 2;
		}
		data.showFPS = data.fpsCounterMode != 'Hidden';
	}

	static function fpsModeFromLegacy(level:Int):String
	{
		return switch (level)
		{
			case 0: 'Visible No Background';
			case 1: 'Visible with Background';
			case 2: 'Basic Debug';
			case 3: 'Extended Debug';
			default: #if mobile 'Hidden' #else 'Visible with Background' #end;
		}
	}

	public static function getTargetWindowFramerate():Int
	{
		var safeFramerate:Int = Std.int(FlxMath.bound(data.framerate, 30, 240));
		return switch (normalizeFramerateMode(data.framerateMode))
		{
			case 'Interpolated':
				getInterpolatedDrawFramerate(safeFramerate);
			default:
				safeFramerate;
		};
	}

	static function normalizeFramerateMode(mode:String):String
	{
		if (mode == null)
			return 'Interpolated';

		for (allowedMode in FRAMERATE_MODES)
			if (allowedMode == mode)
				return allowedMode;

		return switch (mode.toLowerCase())
		{
			case 'psych': 'Psych';
			case 'fixed': 'Fixed';
			default: 'Interpolated';
		};
	}

	static function syncLegacyFpsReworkFlag():Void
	{
		data.fpsRework = normalizeFramerateMode(data.framerateMode) != 'Psych';
	}

	public static function syncThemeModeFlags():Void
	{
		var themeMode:String = data.menuThemeMode;
		if (themeMode == null || themeMode.length == 0)
			themeMode = data.menuDarkTheme ? 'Dark' : 'Light';

		data.menuThemeMode = switch (themeMode.toLowerCase())
		{
			case 'dark': 'Dark';
			default: 'Light';
		};
		data.menuDarkTheme = data.menuThemeMode == 'Dark';
		data.menuAccentColorCustom = 0xFF000000 | (data.menuAccentColorCustom & 0x00FFFFFF);
	}

	static function getInterpolatedDrawFramerate(safeFramerate:Int):Int
	{
		#if mobile
		return safeFramerate;
		#end

		#if (!html5 && !switch)
		try
		{
			if (FlxG.stage != null && FlxG.stage.application != null && FlxG.stage.application.window != null)
			{
				var refreshRate:Int = FlxG.stage.application.window.displayMode.refreshRate;
				if (refreshRate > 0)
					return Std.int(FlxMath.bound(refreshRate, safeFramerate, Std.int(Math.min(240, safeFramerate * 2))));
			}
		}
		catch (e:Dynamic)
		{
			// Fallback to the gameplay framerate when refresh rate is unavailable.
		}
		#end

		return safeFramerate;
	}

	inline public static function getGameplaySetting(name:String, defaultValue:Dynamic = null, ?customDefaultValue:Bool = false):Dynamic
	{
		if(!customDefaultValue) defaultValue = defaultData.gameplaySettings.get(name);
		return /*PlayState.isStoryMode ? defaultValue : */ (data.gameplaySettings.exists(name) ? data.gameplaySettings.get(name) : defaultValue);
	}

	public static function reloadVolumeKeys()
	{
		TitleState.muteKeys = keyBinds.get('volume_mute').copy();
		TitleState.volumeDownKeys = keyBinds.get('volume_down').copy();
		TitleState.volumeUpKeys = keyBinds.get('volume_up').copy();
		toggleVolumeKeys(true);
	}
	public static function toggleVolumeKeys(?turnOn:Bool = true)
	{
		final emptyArray = [];
		FlxG.sound.muteKeys = (!Controls.instance.mobileC && turnOn) ? TitleState.muteKeys : emptyArray;
		FlxG.sound.volumeDownKeys = (!Controls.instance.mobileC && turnOn) ? TitleState.volumeDownKeys : emptyArray;
		FlxG.sound.volumeUpKeys = (!Controls.instance.mobileC && turnOn) ? TitleState.volumeUpKeys : emptyArray;
	}
}
