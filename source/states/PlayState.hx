package states;

import backend.CameraTarget;
import serein.play.GameplayRules;
import serein.play.CustomTimeline;
import serein.play.CustomTimeline.CustomFrame;
import serein.converter.VSliceEventPayload;
import serein.play.GameplayRules.HoldScoring;

import backend.SongAudioPlayback.VocalTrack;
import backend.Highscore;
import backend.BeatZoom;
import backend.BeatZoom.BeatZoomChannel;
import backend.StageData;
import backend.WeekData;
import backend.Song;
import serein.editor.SereinCutsceneIntro;
import backend.Rating;
import backend.AssetLoader;
import serein.timing.NoteRenderDistance;
import serein.converter.ScrollVelocityTimeline;
import serein.converter.ScrollVelocityTimeline.ScrollVelocityKeyframe;

import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.FlxSubState;
import flixel.math.FlxRect;
import flixel.math.FlxMath;
import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;
import flixel.util.FlxSave;
import flixel.util.FlxTimer;
import flixel.input.keyboard.FlxKey;
import flixel.animation.FlxAnimationController;
import lime.utils.Assets;
import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;
import openfl.events.KeyboardEvent;
import haxe.Json;
import haxe.Timer;

import cutscenes.DialogueBoxPsych;

import states.StoryMenuState;
import states.FreeplayState;
import states.play.BreakTimerHud;
import states.play.GameplayRuntimeBridge;
import states.play.StepmaniaHud;
import states.editors.ChartingState;
import states.editors.CharacterEditorState;

import substates.PauseSubState;
import substates.GameOverSubstate;

#if !flash
import openfl.filters.ShaderFilter;
#end

import shaders.ErrorHandledShader;
import flixel.util.FlxGradient;
import openfl.geom.Rectangle;
import Main;

import objects.VideoSprite;
import objects.JudCounter;
import objects.Note.EventNote;
import objects.*;
import states.stages.*;
import states.stages.objects.*;

#if windows
import slushithings.windows.WindowsAPI;
#end

#if LUA_ALLOWED
import psychlua.*;
#else
import psychlua.LuaUtils;
import psychlua.HScript;
#end

#if mobile
import mobile.backend.StorageUtil;
import mobile.backend.MobileScaleMode;
#end

#if LUA_ALLOWED
import modchart.Manager;
#end

#if HSCRIPT_ALLOWED
import psychlua.HScript.HScriptInfos;
import crowplexus.iris.Iris;
import crowplexus.hscript.Expr.Error as IrisError;
import crowplexus.hscript.Printer;
#end

/**
 * This is where all the Gameplay stuff happens and is managed
 *
 * here's some useful tips if you are making a mod in source:
 *
 * If you want to add your stage to the game, copy states/stages/Template.hx,
 * and put your stage code there, then, on PlayState, search for
 * "switch (curStage)", and add your stage to that list.
 *
 * If you want to code Events, you can either code it on a Stage file or on PlayState, if you're doing the latter, search for:
 *
 * "function eventPushed" - Only called *one time* when the game loads, use it for precaching events that use the same assets, no matter the values
 * "function eventPushedUnique" - Called one time per event, use it for precaching events that uses different assets based on its values
 * "function eventEarlyTrigger" - Used for making your event start a few MILLISECONDS earlier
 * "function triggerEvent" - Called when the song hits your event's timestamp, this is probably what you were looking for
**/
class PlayState extends MusicBeatState
{
	public final vsliceEvents = new serein.scripting.VSliceEventBus(serein.scripting.ScriptDiagnostics.session);

	#if (HSCRIPT_ALLOWED && MODS_ALLOWED)
	var songClass:serein.scripting.SongClassAdapter;
	#end
	var sentSongEnd = false;
	var customTimeline:CustomTimeline;
	var diner:states.stages.DinerStage;

	function dispatchCustomFrame(frame:CustomFrame):Void {
		if (diner != null) diner.onCue(frame);
		if (vsliceEvents.listening('CUSTOM_EVENT'))
			vsliceEvents.dispatch(new serein.scripting.VSliceScriptEvent('CUSTOM_EVENT',false,frame));
		callOnScripts('onVSliceEventProgress',[frame.name, frame.progress, frame.eased, frame.elapsedMs,
			frame.durationMs, frame.isFirst, frame.isLast, frame.isReplay]);
	}

	// Avoid creating an event and payload every frame when no mod subscribes.
	function emitSongEvent(kind:String, elapsed:Float = 0, ?note:Note, opponent:Bool = false):Void {
		if (!vsliceEvents.listening(kind)) return;
		vsliceEvents.dispatch(new serein.scripting.VSliceScriptEvent(kind,false,{
			beat:curBeat, step:curStep, elapsed:elapsed, note:note, isOpponent:opponent
		}));
	}

 public static var opponentMode:Bool=false;
 public static var coopMode:Bool=false;
 public var camNotes:FlxCamera;
 public var iconArray:Array<HealthIcon>=[];
 public var healthBarBG:FlxSprite;
 public var accuracyTxt:FlxText;
 public var missesTxt:FlxText;
 public var camZoomingInterval:Int=4;
 public var nativeBeatZoom:Dynamic;
 var gameBeatPulse:BeatZoomChannel = new BeatZoomChannel();
 var hudBeatPulse:BeatZoomChannel = new BeatZoomChannel();
 var lastPulseStep:Null<Float> = null;
 var observedCameraBase:Float = 1.05;
 #if SEREIN_3D
 public var scene3D:backend.serein3d.Scene3DRuntime;
 public var last3DError:String = '';
 #end
 public var gfStrums:FlxTypedGroup<StrumNote>=new FlxTypedGroup<StrumNote>();
 public var hasIndependentGFNotes:Bool=false;
 public var extraStrums(get,never):FlxTypedGroup<StrumNote>;
 function get_extraStrums():FlxTypedGroup<StrumNote> return gfStrums;
 public var camFollowPos(get,never):FlxObject;
 function get_camFollowPos():FlxObject return camFollow;
	public static function loadSong(name:String, ?difficulty:String, ?variation:Dynamic, opponent:Bool=false, coop:Bool=false):Void
	{
		var compat=backend.codename.CodenameCompat;
		if(!compat.active) throw 'PlayState.loadSong requires an active Codename pack';
		if(Std.isOfType(variation,Bool)) {coop=opponent;opponent=variation;variation=null;}
		if(variation!=null && variation!='') throw 'Codename song variations require a separate chart: '+variation;
		var diff=difficulty==null ? 'normal' : difficulty;
		compat.openChart(compat.packFolder,name,diff);
		Difficulty.copyFrom([diff]);storyDifficulty=0;
		opponentMode=opponent;coopMode=coop;isStoryMode=false;chartingMode=false;
		seenCutscene=false;deathCounter=0;startOnTime=0;
	}
	function gfNoteHit(note:Note):Void
	{
		if(note.hitByOpponent) return;
		note.hitByOpponent = true;
		if(note.codenameLine >= 0 && backend.codename.CodenameRuntime.hit(this,note)) {}
		else if(gf != null && !note.noAnimation)
		{
			var anim:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, note.noteData)))] + note.animSuffix;
			var cheerPlayed = backend.PSliceNoteAnimations.tryCheer(note, gf);
			if(!cheerPlayed && note.noteType == 'Hey!' && gf.hasAnimation('cheer'))
			{
				gf.playAnim('cheer', true);
				gf.specialAnim = true;
				gf.heyTimer = 0.6;
			}
			else if(!cheerPlayed)
			{
				var canPlay:Bool = true;
				if(note.isSustainNote)
				{
					var holdAnim:String = anim + '-hold';
					if(gf.animation.exists(holdAnim)) anim = holdAnim;
					if(gf.getAnimationName() == holdAnim || gf.getAnimationName() == holdAnim + '-loop') canPlay = false;
				}
				if(canPlay) gf.playAnim(anim, true);
			}
			gf.holdTimer = 0;
		}
		backend.GFStrumline.confirm(this,note);
		callOnLuas('gfNoteHit', [notes.members.indexOf(note), note.noteData, note.noteType, note.isSustainNote]);
		callOnHScript('gfNoteHit', [note]);
		invalidateNote(note);
	}

	public static var STRUM_X = 42;
	public static var STRUM_X_MIDDLESCROLL = -278;
	static inline final PERF_TRACE_HIT_MS:Float = #if mobile 1.5 #else 4.0 #end;
	static inline final PERF_TRACE_FRAME_MS:Float = #if mobile 18.5 #else 22.0 #end;
	static inline final PERF_TRACE_INTERVAL:Float = 1.0;

	public static var ratingStuff:Array<Dynamic> = [
		['You Suck!', 0.2], //From 0% to 19%
		['Shit', 0.4], //From 20% to 39%
		['Bad', 0.5], //From 40% to 49%
		['Bruh', 0.6], //From 50% to 59%
		['Meh', 0.69], //From 60% to 68%
		['Nice', 0.7], //69%
		['Good', 0.8], //From 70% to 79%
		['Great', 0.9], //From 80% to 89%
		['Sick!', 0.95], //From 90% to 94%
		['Flawless!!', 1], //From 95% to 99%
		['Perfect!!!', 1] //The value on this one isn't used actually, since Perfect is always "1"
	];

	public static function getRatingStuff():Array<Dynamic> {
		return [
			// Ratings Normales (0% - 100%) - Wife3 estándar no permite negativos
			[Language.getPhrase('rating_terrible', 'Terrible'), 0], // 0% a 20%

			// Ratings Normales (0% - 100%)
			[Language.getPhrase('rating_you_suck', 'You Suck!'), 0.2],
			[Language.getPhrase('rating_shit', 'Shit'), 0.4],
			[Language.getPhrase('rating_bad', 'Bad'), 0.5],
			[Language.getPhrase('rating_bruh', 'Bruh'), 0.6],
			[Language.getPhrase('rating_meh', 'Meh'), 0.69],
			[Language.getPhrase('rating_nice', 'Nice'), 0.7],
			[Language.getPhrase('rating_good', 'Good'), 0.8],
			[Language.getPhrase('rating_great', 'Great'), 0.9],
			[Language.getPhrase('rating_sick', 'Sick!'), 0.95],
			[Language.getPhrase('rating_flawless', 'Flawless!!'), 1],

			// Ratings Superiores (>100%) - Alcanzables con sistema de bonus
			[Language.getPhrase('rating_perfect', 'Perfect!!!'), 1.05], // 100% - 105%
			[Language.getPhrase('rating_marvelous', 'MARVELOUS!!!!'), 1.10], // 105% - 110%
			[Language.getPhrase('rating_legendary', '★ LEGENDARY ★'), 1.15] // >110% (máximo teórico ~115%)
		];
	}

	//event variables
	private var isCameraOnForcedPos:Bool = false;

	public var boyfriendMap:Map<String, Character> = new Map<String, Character>();
	public var dadMap:Map<String, Character> = new Map<String, Character>();
	public var gfMap:Map<String, Character> = new Map<String, Character>();

	// Script arrays - supporting multiple script types
	#if LUA_ALLOWED
	public var luaArray:Array<FunkinLua> = [];
	#end

	#if HSCRIPT_ALLOWED
	public var hscriptArray:Array<HScript> = [];
	#end

	//holy moly psych 0.7.3
	#if LUA_ALLOWED
	public var modchartTweens:Map<String, FlxTween> = new Map<String, FlxTween>();
	public var modchartSprites:Map<String, FlxSprite> = new Map<String, FlxSprite>();
	public var modchartTexts:Map<String, FlxText> = new Map<String, FlxText>();
	#end

	public var BF_X:Float = 770;
	public var BF_Y:Float = 100;
	public var DAD_X:Float = 100;
	public var DAD_Y:Float = 100;
	public var GF_X:Float = 400;
	public var GF_Y:Float = 130;

	public var songSpeedTween:FlxTween;
	public var songSpeed(default, set):Float = 1;
	public var songSpeedType:String = "multiplicative";
	public var noteKillOffset:Float = 350;

	public var playbackRate(default, set):Float = 1;

	// Variables para guardar el estado original de la ventana
	public var windowResizedByScript:Bool = false;
	var originalWinWidth:Int;
	var originalWinHeight:Int;
	var originalWinX:Int;
	var originalWinY:Int;

	public var originalStrumY:Array<Float> = [];

	public var boyfriendGroup:FlxSpriteGroup;
	public var dadGroup:FlxSpriteGroup;
	public var gfGroup:FlxSpriteGroup;
	public static var curStage:String = '';
	public static var stageUI(default, set):String = "normal";
	public static var uiPrefix:String = "";
	public static var uiPostfix:String = "";
	public static var isPixelStage(get, never):Bool;

	@:noCompletion
	static function set_stageUI(value:String):String
	{
		uiPrefix = uiPostfix = "";
		if (value != "normal")
		{
			uiPrefix = value.split("-pixel")[0].trim();
			if (value == "pixel" || value.endsWith("-pixel")) uiPostfix = "-pixel";
		}
		return stageUI = value;
	}

	@:noCompletion
	static function get_isPixelStage():Bool
		return stageUI == "pixel" || stageUI.endsWith("-pixel");

	public static var SONG:SwagSong = null;
	public static var isStoryMode:Bool = false;
	public static var storyWeek:Int = 0;
	public static var storyPlaylist:Array<String> = [];
	public static var storyDifficulty:Int = 1;

	// Ruta personalizada para archivos de audio de StepMania
	public static var customAudioPath:String = null;

	public var spawnTime:Float = 2000;
	final noteRenderDistance = new NoteRenderDistance();

	public var dadHealthColor:Array<Int> = [];
	public var boyfriendHealthColor:Array<Int> = [];
	public var gfHealthColor:Array<Int> = [];

	final songStreams = new backend.audio.SongStreams();
	public var inst:FlxSound;
	public var vocals:FlxSound;
	public var opponentVocals:FlxSound;
	public var girlfriendVocals:FlxSound;
	public var songAudio:backend.SongAudioResolver.SongAudioSelection;
	var extraPlayer:Array<FlxSound> = [];
	var extraOpponent:Array<FlxSound> = [];
	public function vocalTracks():Array<FlxSound> {
		var primary = [vocals, opponentVocals, girlfriendVocals];
		return extraPlayer.length + extraOpponent.length == 0 ? primary : primary.concat(extraPlayer).concat(extraOpponent);
	}

	function loadExtraVocals(paths:Array<String>, target:Array<FlxSound>, volume:Float, role:Int):Void {
		for (path in paths) {
			var resource = songStreams.load(path);
			if (resource == null || resource.length <= 0) continue;
			var track = new VocalTrack(role,songAudio.offsetForRole(role)).loadEmbedded(resource);
			track.volume = volume;
			target.push(track);
		}
	}

	function setNoteVocalVolume(note:Note, volume:Float):Void
	{
		if (songAudio == null || songAudio.mode == 'mixed') { if (vocals != null) vocals.volume = volume * ClientPrefs.data.playerVoiceVolume; return; }
		var role = note != null && (note.gfNote || note.gfLane) ? 2
			: ((note == null ? !playOpponent : note.mustPress != playOpponent) ? 1 : 0);
		if (note != null && note.codenameLine >= 0)
		{
			var line = backend.codename.CodenameRuntime.getLine(note.codenameLine);
			if (line != null) role = line.role;
		}
		var track = role == 2 ? girlfriendVocals : role == 0 ? opponentVocals : vocals;
		var gain = volume * (role == 2 ? ClientPrefs.data.backingVoiceVolume : role == 0 ? ClientPrefs.data.opponentVoiceVolume : ClientPrefs.data.playerVoiceVolume);
		if (track != null) track.volume = gain;
		if (role != 2) for (other in (role == 0 ? extraOpponent : extraPlayer)) other.volume = gain;
	}

	public var dad:Character = null;
	public var gf:Character = null;
	public var boyfriend:Character = null;

	public var notes:FlxTypedGroup<Note>;
	public var unspawnNotes:Array<Note> = [];
	public var eventNotes:Array<EventNote> = [];

	public var camFollow:FlxObject;
	public var chartCameraFocus:String = null;
	var stageDancers:Array<{sprite:FlxSprite, every:Int, alternate:Bool, first:String}> = [];
	var vsliceStageZoom:Float = 1;
	var vsliceFocus:Dynamic = null;
	var vsliceZoom:Dynamic = null;
	var vsliceScroll:Dynamic = null;
	// Only override the requested side. The base song speed remains script-visible.
	var sideSpeeds:Array<Null<Float>> = [null,null];
	var sideTweens:Array<Dynamic> = [null,null];

	inline function lineSpeed(i:Int):Float return sideSpeeds[i] ?? songSpeed;
	function clearSideSpeeds():Void {
		for (i in 0...2) { sideSpeeds[i] = null; sideTweens[i] = null; }
	}
	var playerVelocity:Null<ScrollVelocityTimeline>;
	var opponentVelocity:Null<ScrollVelocityTimeline>;
	var vsliceSnap:Bool = false;
	private static var prevCamFollow:FlxObject;

	public var strumLineNotes:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var opponentStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var playerStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var grpNoteSplashes:FlxTypedGroup<NoteSplash> = new FlxTypedGroup<NoteSplash>();
	public var grpHoldSplashes:FlxTypedGroup<SustainSplash> = new FlxTypedGroup<SustainSplash>();

	public var camZooming:Bool = false;
	public var camZoomingMult:Float = 1;
	public var camZoomingDecay:Float = 1;
	private var curSong:String = "";

	public var gfSpeed:Int = 1;
	public var health(default, set):Float = 1;
	public var combo:Int = 0;

	var comboStr:String;
	var digitCount:Int;

	public var healthBar:Bar;
	public var timeBar:Bar;
	var songPercent:Float = 0;

	public var ratingsData:Array<Rating> = Rating.loadDefault();

	private var generatedMusic:Bool = false;
	public var endingSong:Bool = false;
	public var startingSong:Bool = false;
	private var updateTime:Bool = true;
	public static var changedDifficulty:Bool = false;
	public static var chartingMode:Bool = false;
	public var stagePreviewMode:Bool = false;

	//Gameplay settings
	public var healthGain:Float = 1;
	public var healthLoss:Float = 1;

	public var guitarHeroSustains:Bool = false;
	public var instakillOnMiss:Bool = false;
	public var cpuControlled:Bool = false;
	public var practiceMode:Bool = false;
	public var perfectMode:Bool = false; // Perfect Mode - miss on anything below Sick
	public var playOpponent:Bool = false; // Opponent Mode - play as opponent
	public var noDropPenalty:Bool = false; // Hold drops don't cause misses
	public var opponentDrain:Bool = false; // Opponent notes drain player health
	public var OPPONENT_DRAIN_FLOOR:Float = 0.2;
	public var opponentDrainStrength:Float = 1;
	public var opponentDrainSingleChord:Bool = false;
	final healthDrain = new backend.HealthDrain();
	public var pressMissDamage:Float = 0.05;

	public var botplaySine:Float = 0;
	public var botplayTxt:FlxText;

	public var iconP1:HealthIcon;
	public var iconP2:HealthIcon;
	public var iconGF:HealthIcon;
	public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
	public var camOther:FlxCamera;
	public var luaTpadCam:FlxCamera;
	public var cameraSpeed:Float = 1;

	public var gfIconSide:String = '';
	public var gfIconSwapOnSing:Bool = false;

	// 3D Curve Effect Shaders
	public var curveEffectGame:shaders.CurveEffect;
	public var curveEffectHUD:shaders.CurveEffect;
	public var curveEffectOther:shaders.CurveEffect;

	public var songScore:Int = 0;
	public var gameplayProfile(default,null):String = GameplayRules.NATIVE;
	var previewHolds = new HoldScoring();
	var ghostDelay:Float = 0;
	inline function isSlice():Bool return gameplayProfile == GameplayRules.SLICE;
	inline function psychScoring():Bool return gameplayProfile == GameplayRules.LEGACY || gameplayProfile == GameplayRules.MODERN;
	inline function accuracyName():String return isSlice() ? 'PBOT1' : psychScoring() ? 'Psych' : ClientPrefs.data.accuracySystem;

	function allowedGhost():Bool {
		if (!isSlice()) return ClientPrefs.data.ghostTapping;
		#if mobile
		if (!ClientPrefs.data.ghostTapping || ghostDelay > 0 || previewHolds.holding()) return false;
		for (n in notes.members) if (n != null && n.mustPress && !n.wasGoodHit && !n.ignoreNote && !n.tooLate && n.canBeHit) return false;
		return true;
		#else
		return false;
		#end
	}

	function configureGameplay():Void {
		if (!backend.NativeSong.active(SONG)) backend.NativeSong.clear();
		var pack = Mods.currentModDirectory == null || Mods.currentModDirectory == '' ? null : Mods.getPack();
		gameplayProfile = GameplayRules.select(ClientPrefs.data.gameplayProfile, pack, backend.NativeSong.active(SONG), backend.codename.CodenameCompat.active);
		if (psychScoring() || isSlice()) {
			for (i in 1...5) {
				ratingsData[i].score = [0,350,200,100,50][i];
				ratingsData[i].ratingMod = GameplayRules.weight(gameplayProfile,i);
				if (isSlice()) ratingsData[i].hitWindow = [0.,45.,90.,135.,160.][i];
			}
		}
	}
	public var songHits:Int = 0;
	public var songMisses:Int = 0;
	public var comboBreaks:Int = 0; // Contador de combo breaks (incluye misses + bad/shit si está activado)
	public var scoreTxt:FlxText;
	public var scoreTxtOverridden:Bool = false; // Bandera para detectar si un script modificó el texto
	private var lastScoreTxtContent:String = ""; // Último texto conocido del motor
	public var maxCombo:Int = 0;
	public var totalNotes:Int = 0;
	var timeTxt:FlxText;
	var scoreTxtTween:FlxTween;
	var timeTxtTween:FlxTween;

	public var lyricText:FlxText;
	var lyricTween:FlxTween;

	var versionTextTween:FlxTween;
	var judgementCounter:JudCounter;

	// StepMania UI
	var stepmaniaHud:StepmaniaHud;
	var isStepManiaChart:Bool = false;

	// TPS/NPS System
	var recentHits = new backend.HitWindow();
	var presses:Int = 0;
	var ghostPresses:Int = 0;
	var emptyPresses:Int = 0;
	var recoveredNotes:Int = 0;
	var lastReplayMs:Float = 0;
	var lastDelta:Float = Math.NaN;
	public final extraInput = new mobile.input.ExtraActionBuffer();

	inline function updateProfiling():Void {
		serein.scripting.ScriptDiagnostics.session.profiling = Main.fpsVar != null && Main.fpsVar.debugLevel >= 4;
	}

	public function inputSummary():String {
		var text = 'Press ' + presses + ' | Ghost ' + ghostPresses + ' | Empty ' + emptyPresses
			+ '\nMisses ' + songMisses + ' | Last hit ' + (Math.isFinite(lastDelta) ? Math.round(lastDelta * 10) / 10 + ' ms' : '--');
		#if android
		var expired = taps.droppedExpired + extraInput.queue.droppedExpired;
		var overflow = taps.droppedOverflow + extraInput.queue.droppedOverflow;
		text += '\nTouches ' + FlxG.touches.list.length + ' | Replayed ' + recoveredNotes + ' + ' + extraInput.recovered
			+ '\nQueue age ' + Math.round(lastReplayMs * 10) / 10 + ' ms | Expired ' + expired + ' | Full ' + overflow;
		#end
		return text;
	}
	public var nps:Int = 0;
	public var maxNPS:Int = 0;
	var npsCheck:Int = 0;

	// Key Viewer System
	public var keyViewer:objects.KeyViewer;
	var popupTimer:FlxTimer = null;
	var popupVisible:Bool = false;
	var botplayKeyReleaseTimers:Array<FlxTimer> = [null, null, null, null];
	var turnValue:Int = 10;
	public var displayedScore:Int = 0;
	var cameraBopFrequency:Float = 1;
	var cameraBopIntensity:Float = 1;
	var cameraBopEnabled:Bool = false;
	var cameraBopFromChart:Bool = false;
	var vsliceBop:Bool = false;
	var vsliceBopOffset:Float = 0;
	var vsliceAuthoredZoom:Bool = false;

	// Variables para animación de íconos DNB
	var iconTurnValue:Float = 10;
	var iconAnimationEnabled:Bool = true;

	// ← VARIABLES DE OPTIMIZACIÓN
	var missSpritesPool:Array<FlxSprite> = [];
	var MAX_MISS_SPRITES:Int = 3;
	var missedHoldParent:Note = null;
	var missedHoldEndTime:Float = -1;
	var endCountdownText:FlxText = null;
	var lastEndCountdown:Int = -1;
	var lastJudName:String = "None";
	var breakTimerHud:BreakTimerHud = null;
	var gameplayRuntimeBridge:GameplayRuntimeBridge = null;
	var gameplayPerfTimer:Float = 0;
	var gameplayPerfFrames:Int = 0;
	var gameplayPerfLowFrames:Int = 0;
	var gameplayPerfMinFPS:Float = 999;
	var gameplayPerfWorstFrameMS:Float = 0;
	var gameplayPerfSlowHits:Int = 0;

	#if windows
	// Window border color tween system (Slushi Engine method)
	var windowBorderColorTween:flixel.tweens.misc.NumTween;
	var defaultBorderColor:Array<Int> = [128, 41, 182]; // Purple from Main.hx
	#end

	// Modchart warning variables
	var modchartWarningShown:Bool = false;
	var isShowingModchartWarning:Bool = false;
	#if MODCHARTS_NOTITG_ALLOWED
	var modchartDebugTxt:FlxText = null;
	var modchartDebugEnabled:Bool = false;
	var modchartDebugAccum:Float = 0;
	var modchartDebugSamples:Int = 0;
	var modchartAverageFPS:Float = 0;
	var modchartDebugRefresh:Float = 0;
	var modchartInitCallback:Void->Void = null;
	#end

	// Variables para mantener animación hold
	var keysHeld:Array<Bool> = [false, false, false, false];
	var inputHoldStates:Array<Bool> = [false, false, false, false];
	var inputPressStates:Array<Bool> = [false, false, false, false];
	var inputReleaseStates:Array<Bool> = [false, false, false, false];

	public static var campaignScore:Int = 0;
	public static var campaignMisses:Int = 0;
	public static var seenCutscene:Bool = false;
	public static var deathCounter:Int = 0;

	// Variables para acumular estadísticas de toda la semana
	public static var campaignFlawlesss:Int = 0;
	public static var campaignSicks:Int = 0;
	public static var campaignGoods:Int = 0;
	public static var campaignBads:Int = 0;
	public static var campaignShits:Int = 0;
	public static var campaignMaxCombo:Int = 0;
	public static var campaignTotalNotes:Int = 0;
	public static var campaignSongsPlayed:Array<String> = [];
	public static var campaignAccuracySum:Float = 0; // Suma de accuracy de cada canción
	public static var campaignSongsCount:Int = 0; // Cantidad de canciones jugadas

	public var defaultCamZoom:Float = 1.05;

	// how big to stretch the pixel art assets
	public static var daPixelZoom:Float = 6;
	private var singAnimations:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

	public var inCutscene(default,set):Bool = false;
	function set_inCutscene(value:Bool):Bool {
		if (value == inCutscene) return value;
		inCutscene = value;
		if (vsliceEvents != null) emitSongEvent(value ? 'CUTSCENE_START' : 'CUTSCENE_END');
		return value;
	}

	function emitSongResume():Void {
		emitSongEvent('RESUME');
		if (inCutscene) emitSongEvent('CUTSCENE_RESUME');
	}

	public function notifySongRetry():Void emitSongEvent('SONG_RETRY');
	public var skipCountdown:Bool = false;
	var songLength:Float = 0;

	public var boyfriendCameraOffset:Array<Float> = null;
	public var opponentCameraOffset:Array<Float> = null;
	public var girlfriendCameraOffset:Array<Float> = null;

	#if DISCORD_ALLOWED
	// Discord RPC variables
	var storyDifficultyText:String = "";
	var detailsText:String = "";
	var detailsPausedText:String = "";
	#end

	//Achievement shit
	var keysPressed:Array<Int> = [];
	var boyfriendIdleTime:Float = 0.0;
	var boyfriendIdled:Bool = false;

	//Version shit
	var versionText:FlxText;

	// Lua shit
	public static var instance:PlayState;

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	private var luaDebugGroup:FlxTypedGroup<psychlua.DebugLuaText>;
	#end
	public var introSoundsSuffix:String = '';

	// Less laggy controls
	private var keysArray:Array<String>;
	public var songName:String;

	// Callbacks for stages
	public var startCallback:Void->Void = null;
	public var endCallback:Void->Void = null;

	private var syncSuspended:Bool = false;

	private static var _lastLoadedModDirectory:String = '';
	public static var nextReloadAll:Bool = false;

	public var luaTouchPad:TouchPad;
	public var pauseButton:TouchButton;

	/**
	 * Detecta si la canción actual es de StepMania basándose en varias pistas
	 */
	function isStepManiaLevel():Bool
	{
		// Verificar si el directorio de audio personalizado está configurado (indicador de StepMania)
		if (customAudioPath != null && (customAudioPath.contains('/sm/') || customAudioPath.contains('sm/')))
			return true;

		// Verificar si el nombre de la canción tiene formato StepMania (con guión)
		if (SONG != null && SONG.song != null)
		{
			var songName = SONG.song.toLowerCase();
			// Los archivos de StepMania suelen tener formato "nombre-dificultad"
			if (songName.contains('-normal') || songName.contains('-hard') ||
				songName.contains('-expert') || songName.contains('-challenge') ||
				songName.contains('-beginner') || songName.contains('-easy'))
				return true;
		}

		// Verificar si estamos viniendo desde FreeplayState con una canción marcada como StepMania
		if (FreeplayState.instance != null && FreeplayState.instance.songs != null)
		{
			var curSel = FreeplayState.curSelected;
			if (curSel >= 0 && curSel < FreeplayState.instance.songs.length)
			{
				var selectedSong = FreeplayState.instance.songs[curSel];
				if (selectedSong != null && selectedSong.isStepMania)
					return true;
			}
		}

		return false;
	}

	override public function create()
	{

		// Resetear contador de errores de scripts
		#if LUA_ALLOWED
		FunkinLua.lua_Errors = 0;
		#end

		//trace('Playback Rate: ' + playbackRate);
		_lastLoadedModDirectory = Mods.currentModDirectory;
		Paths.clearStoredMemory();

		// Optimización inicial para Android
		#if android
		backend.MemoryManager.reportMemoryUsage();
		backend.MemoryManager.clearPreloadedCharacters();
		#end
		if(nextReloadAll)
		{
			Paths.clearUnusedMemory();
			Language.reloadPhrases();
		}
		nextReloadAll = false;

		customTimeline = new CustomTimeline(vsliceEasedFraction,dispatchCustomFrame);
		startCallback = startCountdown;
		endCallback = endSong;

		// for lua
		instance = this;
		serein.scripting.ScriptDiagnostics.session.clear();
		updateProfiling();

		PauseSubState.songName = null; //Reset to default
		configureGameplay();
		// FlxSound.time and authored note times are both in source milliseconds.
		// Changing pitch changes elapsed playback time, not the chart's audio offset.
		Conductor.offset = Reflect.hasField(PlayState.SONG, 'offset') && Math.isFinite(PlayState.SONG.offset) ? PlayState.SONG.offset : 0;
		playbackRate = ClientPrefs.getGameplaySetting('songspeed');

		keysArray = [
			'note_left',
			'note_down',
			'note_up',
			'note_right'
		];

		// Initialize TPS/NPS system
		recentHits.clear();
		nps = 0;
		maxNPS = 0;
		npsCheck = 0;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();

		// Gameplay settings
		healthGain = ClientPrefs.getGameplaySetting('healthgain');
		healthLoss = ClientPrefs.getGameplaySetting('healthloss');
		instakillOnMiss = ClientPrefs.getGameplaySetting('instakill');
		practiceMode = ClientPrefs.getGameplaySetting('practice');
		perfectMode = ClientPrefs.getGameplaySetting('perfect');
		playOpponent = ClientPrefs.getGameplaySetting('opponentplay');
		noDropPenalty = ClientPrefs.getGameplaySetting('nodroppenalty');
		opponentDrain = ClientPrefs.getGameplaySetting('opponentdrain');
		opponentDrainStrength = ClientPrefs.getGameplaySetting('drainstrength');
		OPPONENT_DRAIN_FLOOR = 2.0 * ClientPrefs.getGameplaySetting('drainfloor');
		opponentDrainSingleChord = ClientPrefs.getGameplaySetting('drainsinglechord');
		cpuControlled = ClientPrefs.getGameplaySetting('botplay');
		guitarHeroSustains = ClientPrefs.data.guitarHeroSustains;
		showCombo = ClientPrefs.data.showCombo;

		if (ClientPrefs.data.shadedTimeBar) {
			reloadGradientColors();
			gradientTimebar();
		}

		if(stagePreviewMode){
			chartingMode=true;isStoryMode=false;opponentMode=false;coopMode=false;
			cpuControlled=true;practiceMode=true;perfectMode=false;instakillOnMiss=false;
			playOpponent=false;opponentDrain=false;playbackRate=1;
		}

		// Perfect Mode enables Instakill and disables Practice
		if (perfectMode) {
			practiceMode = false;
			instakillOnMiss = true;
		}

		// var gameCam:FlxCamera = FlxG.camera;
		camGame = initPsychCamera();
		camHUD = backend.codename.CodenameCompat.active ? new backend.PsychCamera() : new FlxCamera();
		camOther = backend.codename.CodenameCompat.active ? new backend.PsychCamera() : new FlxCamera();
		camNotes=camHUD;
		luaTpadCam = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		camOther.bgColor.alpha = 0;
		luaTpadCam.bgColor.alpha = 0;

		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.add(camOther, false);
		FlxG.cameras.add(luaTpadCam, false);

		// Initialize 3D Curve Effect Shaders
		curveEffectGame = new shaders.CurveEffect();
		curveEffectHUD = new shaders.CurveEffect();
		curveEffectOther = new shaders.CurveEffect();

		persistentUpdate = true;
		persistentDraw = true;

		backend.ChartStrumlines.prepareSong(SONG);
		Conductor.mapBPMChanges(SONG);
		Conductor.bpm = Conductor.getBPMFromSeconds(0).bpm;

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		luaDebugGroup = new FlxTypedGroup<psychlua.DebugLuaText>();
		luaDebugGroup.cameras = [camOther];
		add(luaDebugGroup);
		#end

		#if DISCORD_ALLOWED
		// String that contains the mode defined here so it isn't necessary to call changePresence for each mode
		storyDifficultyText = Difficulty.getString();

		var storyWeekData = isStoryMode ? WeekData.getCurrentWeek() : null;
		detailsText = !isStoryMode ? "Freeplay" : (storyWeekData == null ? "Story Mode" : "Story Mode: " + storyWeekData.weekName);

		// String for when the game is paused
		detailsPausedText = "Paused - " + detailsText;
		#end

		GameOverSubstate.resetVariables();
		songName = Paths.formatToSongPath(SONG.song);
		SONG.stage = StageData.resolveSongStage(SONG);

		// Detectar si es una canción de StepMania y usar stage NotITG
		if (isStepManiaLevel()) {
			SONG.stage = 'notitg';
		}

		curStage = SONG.stage;

		// Flag para etapas NotITG (StepMania) donde ocultamos HUD y personajes
		var isNotITG:Bool = (curStage == 'notitg');

		var stageData:StageFile = StageData.getStageFile(curStage);
		if (stageData.stageCues != null)
			try stageCues = new serein.converter.StageCueBindings(stageData.stageCues)
			catch (error:Dynamic) FlxG.log.warn('Stage events: ' + Std.string(error));
		defaultCamZoom = Math.max(0.05, BeatZoom.finite(stageData.defaultZoom, 1));
		vsliceStageZoom = defaultCamZoom;
		nativeBeatZoom=backend.BeatZoom.config(ClientPrefs.data,SONG);
		if(nativeBeatZoom.base>0) defaultCamZoom=Math.max(0.05,nativeBeatZoom.base);

		stageUI = StageData.interfaceStyle(stageData);

		BF_X = stageData.boyfriend[0];
		BF_Y = stageData.boyfriend[1];
		GF_X = stageData.girlfriend[0];
		GF_Y = stageData.girlfriend[1];
		DAD_X = stageData.opponent[0];
		DAD_Y = stageData.opponent[1];

		if(stageData.camera_speed != null)
			cameraSpeed = stageData.camera_speed;

		boyfriendCameraOffset = stageData.camera_boyfriend;
		if(boyfriendCameraOffset == null) //Fucks sake should have done it since the start :rolling_eyes:
			boyfriendCameraOffset = [0, 0];

		opponentCameraOffset = stageData.camera_opponent;
		if(opponentCameraOffset == null)
			opponentCameraOffset = [0, 0];

		girlfriendCameraOffset = stageData.camera_girlfriend;
		if(girlfriendCameraOffset == null)
			girlfriendCameraOffset = [0, 0];

		boyfriendGroup = new FlxSpriteGroup(BF_X, BF_Y);
		dadGroup = new FlxSpriteGroup(DAD_X, DAD_Y);
		gfGroup = new FlxSpriteGroup(GF_X, GF_Y);
		nativeLayout = backend.NativeSong.active(SONG) && Reflect.field(stageData,'sereinNativeLayout') == true;
		if (nativeLayout) {
			// Retain the story callbacks without constructing a second set of backgrounds.
			switch (curStage) {
				case 'stage': new StageWeek1();
				case 'mainStageErect': new states.stages.BackstageLighting();
				case 'spooky', 'spookyMansionErect': new Spooky();
				case 'mall', 'mallXmasErect': new Mall();
				case 'mallEvil': new MallEvil();
				case 'school', 'schoolErect', 'schoolPico': new School();
				case 'schoolEvil', 'schoolEvilErect': new SchoolEvil();
				case 'limo','limoRideErect','philly','phillyTrainErect': new states.stages.PackTraffic(curStage);
			}
			if (ClientPrefs.data.shaders && curStage != 'mainStageErect' && (StringTools.endsWith(curStage,'Erect') || curStage=='schoolPico'))
				new states.stages.CampaignLighting(curStage);
		}
		else if(
			(!backend.codename.CodenameCompat.active || backend.codename.CodenameCompat.stageFile(curStage)==null))
		{
			switch (curStage)
			{
				case 'stage': new StageWeek1();
				case 'mainStageErect': new states.stages.BackstageLighting();
				case 'serein3d-demo':
					// Keep the supplied demonstration playable with native 3D off.
					#if SEREIN_3D
					if (!ClientPrefs.data.scene3dEnabled)
					#end
						new StageWeek1();
				case 'spooky', 'spookyMansionErect': new Spooky();
				case 'philly', 'phillyTrainErect': new Philly();
				case 'limo', 'limoRideErect': new Limo();
				case 'mall', 'mallXmasErect': new Mall();
				case 'mallEvil': new MallEvil();
				case 'school', 'schoolErect', 'schoolPico': new School();
				case 'schoolEvil', 'schoolEvilErect': new SchoolEvil();
				case 'tank', 'tankmanBattlefieldErect': new Tank();
				case 'phillyStreets', 'phillyStreetsErect': new PhillyStreets();
				case 'phillyBlazin': new PhillyBlazin();
				case 'notitg': new NotITG();
			}
			if (ClientPrefs.data.shaders && curStage != 'mainStageErect' && (StringTools.endsWith(curStage, 'Erect') || curStage == 'schoolPico'))
				new states.stages.CampaignLighting(curStage);
		}
		if(isPixelStage) introSoundsSuffix = '-pixel';


		if (!isNotITG) {
			if (!stageData.hide_girlfriend)
			{
				if(SONG.gfVersion == null || SONG.gfVersion.length < 1) SONG.gfVersion = 'gf'; //Fix for the Chart Editor
				gf = new Character(0, 0, SONG.gfVersion, false, false, true);
				startCharacterPos(gf);
				gfGroup.scrollFactor.set(0.95, 0.95);
				gfGroup.add(gf);
			}

			dad = new Character(0, 0, SONG.player2);
			dadGroup.add(dad);
			// Match Change Character: establish the group position before applying
			// the GF anchor and the character's own position offset.
			startCharacterPos(dad, true);

			boyfriend = new Character(0, 0, SONG.player1, true);
			startCharacterPos(boyfriend);
			boyfriendGroup.add(boyfriend);
		} else {
			// En NotITG no mostraremos personajes: crear instancias pero ocultarlas para evitar NPEs
			// Usamos las versiones por defecto de los nombres de personaje si faltan
			var p1 = (SONG.player1 == null || SONG.player1.length == 0) ? 'bf' : SONG.player1;
			var p2 = (SONG.player2 == null || SONG.player2.length == 0) ? 'dad' : SONG.player2;
			var gfver = (SONG.gfVersion == null || SONG.gfVersion.length == 0) ? 'gf' : SONG.gfVersion;
			gf = new Character(0, 0, gfver, false, false, true);
			startCharacterPos(gf);
			gf.visible = false;
			// No añadir al grupo para mantener el stage limpio

			dad = new Character(0, 0, p2);
			startCharacterPos(dad, true);
			dad.visible = false;

			boyfriend = new Character(0, 0, p1, true);
			startCharacterPos(boyfriend);
			boyfriend.visible = false;
		}

		if(stageData.objects != null && stageData.objects.length > 0)
		{
			var list:Map<String, FlxSprite> = StageData.addObjectsToState(stageData.objects, !stageData.hide_girlfriend ? gfGroup : null, dadGroup, boyfriendGroup, this);
			for (prop in stageData.objects) {
				var every = serein.timing.DanceBeat.interval(prop.sereinDanceEvery);
				if (prop.name == null || prop.type != 'animatedSprite') continue;
				var sprite = list.get(prop.name);
				if (sprite != null) stageDancers.push({sprite:sprite, every:every, alternate:prop.sereinAlternate == true, first:prop.firstAnimation});
			}
			for (key => spr in list)
				if(!StageData.reservedNames.contains(key))
					variables.set(key, spr);
			if (nativeLayout && curStage == 'sserafim' && list.exists('truck') && list.exists('solidCover')) {
				diner = new states.stages.DinerStage();
				diner.attach(list,stageData.objects);
			}
			#if SEREIN_3D
			for (prop in stageData.objects) if (prop.hideWith3D == true && prop.name != null && !StageData.reservedNames.contains(prop.name))
				register3DFallback(list.get(prop.name));
			#end
		}
		else
		{
			// Sólo añadir grupos si no es NotITG (mantener stage vacío para StepMania)
			if (!isNotITG) {
				add(gfGroup);
				add(dadGroup);
				add(boyfriendGroup);
			}
		}

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// "SCRIPTS FOLDER" SCRIPTS
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'scripts/'))
			for (file in CoolUtil.sortAlphabetically(Paths.readDirectory(folder)))
			{
				#if LUA_ALLOWED
				if(file.toLowerCase().endsWith('.lua'))
					if (backend.ScriptRuntimeProfile.allowLua()) new FunkinLua(folder + file);
				#end

				#if HSCRIPT_ALLOWED
				if(backend.PsychScriptFiles.available(file))
					initHScript(folder + file);
				#end
			}
		#end

		if (dad.curCharacter.startsWith('gf') && gf != null) gf.visible = false;
		var camPos = gf != null && gf.visible
			? CameraTarget.point(gf, CameraTarget.GIRLFRIEND, girlfriendCameraOffset)
			: CameraTarget.point(dad, CameraTarget.OPPONENT, opponentCameraOffset);

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// STAGE SCRIPTS
		#if LUA_ALLOWED startLuasNamed('stages/' + curStage + '.lua'); #end
		#if HSCRIPT_ALLOWED startHScriptsNamed('stages/' + curStage + '.hx'); #end

		// CHARACTER SCRIPTS
		backend.codename.CodenameRuntime.setup(this,stageData);
		#if HSCRIPT_ALLOWED backend.codename.CodenameCompat.scriptLines=null; #end
		if(backend.codename.CodenameCompat.active) playOpponent=opponentMode;
		if(gf != null) startCharacterScripts(gf.curCharacter);
		startCharacterScripts(dad.curCharacter);
		startCharacterScripts(boyfriend.curCharacter);
		#end

		uiGroup = new FlxSpriteGroup();
		comboGroup = new FlxSpriteGroup();
		noteGroup = new FlxTypedGroup<FlxBasic>();
		add(comboGroup);
		add(uiGroup);
		add(noteGroup);

		initJudgementCounter();

		if (ClientPrefs.data.versionTextOnGameplay)
		{
			var versionStr = backend.EngineInfo.NAME + ' ' + backend.EngineInfo.DISPLAY_VERSION + " | " + SONG.song + " (" + Difficulty.getString() + ")";
			versionText = new FlxText(getGameplaySafeX(), -50, getGameplaySafeWidth(), versionStr, 14);
			versionText.setFormat(Paths.font("vcr.ttf"), 14, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			versionText.scrollFactor.set();
			versionText.alpha = 1.0;
			versionText.borderSize = 1;
			versionText.visible = true;
			versionText.cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
		}

		Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		var showTime:Bool = (ClientPrefs.data.timeBarType != 'Disabled');
		timeTxt = new FlxText(getGameplaySafeX() + STRUM_X + (getGameplaySafeWidth() / 2) - 248, 19, 400, "", 32);
		timeTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		timeTxt.scrollFactor.set();
		timeTxt.alpha = 1; // Alpha siempre visible
		timeTxt.borderSize = 2;
		timeTxt.visible = updateTime = showTime;
		if(ClientPrefs.data.downScroll) timeTxt.y = getGameplaySafeY() + getGameplaySafeHeight() - 44;
		if(ClientPrefs.data.timeBarType == 'Song Name') timeTxt.text = SONG.song;

		timeBar = new Bar(0, timeTxt.y + (timeTxt.height / 4), 'timeBar', function() return songPercent, 0, 1);
		timeBar.scrollFactor.set();
		timeBar.x = getGameplaySafeX() + (getGameplaySafeWidth() - timeBar.width) / 2;
		timeBar.alpha = 1; // Alpha siempre visible
		timeBar.scale.x = 0; // Inicia con escala X en 0
		timeBar.visible = showTime;
		uiGroup.add(timeBar);
		uiGroup.add(timeTxt);

		lyricText = new FlxText(getGameplaySafeX(), getGameplaySafeY() + getGameplaySafeHeight() * 0.75, getGameplaySafeWidth(), "", 32);
		lyricText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		lyricText.scrollFactor.set();
		lyricText.borderSize = 2;
		lyricText.alpha = 0;
		lyricText.cameras = [camHUD];
		add(lyricText);

		noteGroup.add(strumLineNotes);

		if(ClientPrefs.data.timeBarType == 'Song Name')
		{
			timeTxt.size = 24;
			timeTxt.y += 3;
		}

		try generateSong()
		catch (error:Dynamic)
		{
			backend.SongAudioPlayback.stop(vocalTracks());
			var message = 'Unable to load song: ' + Std.string(error);
			var back = function() MusicBeatState.switchState(isStoryMode
				? backend.ScriptableState.tryCreate('StoryMenuState', new StoryMenuState()) : FreeplayStateSelector.createAfterSong());
			MusicBeatState.switchState(new ErrorState(message, back, back));
			return;
		}
		initBreakTimerHud();

		noteGroup.add(grpNoteSplashes);
		noteGroup.add(grpHoldSplashes);

		camFollow = new FlxObject();
		camFollow.setPosition(camPos.x, camPos.y);
		camPos.put();

		if (prevCamFollow != null)
		{
			camFollow = prevCamFollow;
			prevCamFollow = null;
		}
		add(camFollow);

		FlxG.camera.follow(camFollow, LOCKON, 0);
		FlxG.camera.zoom = defaultCamZoom;
		observedCameraBase = defaultCamZoom;
		FlxG.camera.snapToTarget();

		FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);
		moveCameraSection();

		healthBar = new Bar(0, getGameplaySafeY() + getGameplaySafeHeight() * (!ClientPrefs.data.downScroll ? 0.89 : 0.11), 'healthBar', function() return health, 0, 2);
		healthBar.x = getGameplaySafeX() + (getGameplaySafeWidth() - healthBar.width) / 2;
		healthBar.leftToRight = playOpponent ? true : false;
		healthBar.scrollFactor.set();
		healthBar.visible = !ClientPrefs.data.hideHud && !isNotITG;
		healthBar.alpha = ClientPrefs.data.healthBarAlpha;
		reloadHealthBarColors();
		if (!isNotITG) uiGroup.add(healthBar);

		// Cargar íconos con soporte para animación
		var bf_animatedIcon:Bool = (boyfriend != null && boyfriend.animatedIcon == true) || (SONG.isAnimated == true);
		var dad_animatedIcon:Bool = (dad != null && dad.animatedIcon == true) || (SONG.isAnimated == true);
		var gf_animatedIcon:Bool = (gf != null && gf.animatedIcon == true) || (SONG.isAnimated == true);

		iconP1 = new HealthIcon(boyfriend != null ? boyfriend.healthIcon : 'bf', true);
		if(bf_animatedIcon) iconP1.changeIcon(iconP1.getCharacter(), true, true);
		if (ClientPrefs.data.iconBounceType == 'Old')
		{
			iconP1.y = healthBar.y - (iconP1.height / 2);
		}
		else
		{
			iconP1.y = healthBar.y - 75;
		}
		// Ocultar iconos en NotITG
		iconP1.visible = !ClientPrefs.data.hideHud && !isNotITG;
		iconP1.alpha = ClientPrefs.data.healthBarAlpha;
		if (!isNotITG) uiGroup.add(iconP1);

		iconP2 = new HealthIcon(dad != null ? dad.healthIcon : 'dad', false);
		if(dad_animatedIcon) iconP2.changeIcon(iconP2.getCharacter(), true, true);
		if (ClientPrefs.data.iconBounceType == 'Old')
		{
			iconP2.y = healthBar.y - (iconP2.height / 2);
		}
		else
		{
			iconP2.y = healthBar.y - 75;
		}
		iconP2.visible = !ClientPrefs.data.hideHud && !isNotITG;
		iconP2.alpha = ClientPrefs.data.healthBarAlpha;
		if (!isNotITG) uiGroup.add(iconP2);

		iconGF = new HealthIcon(gf != null ? gf.healthIcon : 'gf', true, false);
		if(gf_animatedIcon) iconGF.changeIcon(iconGF.getCharacter(), false, true);
		if (ClientPrefs.data.iconBounceType == 'Old')
		{
			iconGF.y = healthBar.y - (iconGF.height / 2);
		}
       else
		{
			iconGF.y = healthBar.y - 75;
		}
		iconGF.visible = false;
		iconGF.alpha = ClientPrefs.data.healthBarAlpha;
		if (!isNotITG) uiGroup.add(iconGF);

		function reloadHealthBarColors() {
			healthBar.setColors(FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]),
				FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]));

			reloadGradientColors();
		}

		scoreTxt = new FlxText(getGameplaySafeX(), healthBar.y + 40, getGameplaySafeWidth(), "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreTxt.scrollFactor.set();
		scoreTxt.borderSize = 1.25;
		scoreTxt.visible = !ClientPrefs.data.hideHud;
		uiGroup.add(scoreTxt);

		// Detectar si es un chart de StepMania o si usa el stage notitg
		isStepManiaChart = (customAudioPath != null && (customAudioPath.contains('/sm/') || customAudioPath.contains('sm/'))) || (curStage == 'notitg');
		initStepmaniaHudIfNeeded();

		botplayTxt = new FlxText(getGameplaySafeX() + 400, healthBar.y - 90, getGameplaySafeWidth() - 800, "", 32);
		botplayTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		botplayTxt.scrollFactor.set();
		botplayTxt.borderSize = 1.25;

		// Actualiza el texto según el modo activo
		if (cpuControlled)
			botplayTxt.text = Language.getPhrase("Botplay").toUpperCase();
		else if (practiceMode)
			botplayTxt.text = Language.getPhrase("Practice Mode").toUpperCase();
		else if (perfectMode)
			botplayTxt.text = Language.getPhrase("Perfect Mode").toUpperCase();
		else if (playOpponent)
			botplayTxt.text = Language.getPhrase("Opponent Mode").toUpperCase();

		botplayTxt.visible = (cpuControlled || practiceMode || perfectMode || playOpponent);
		uiGroup.add(botplayTxt);
		if(ClientPrefs.data.downScroll)
			botplayTxt.y = healthBar.y + 70;

		// Key Viewer
		if(ClientPrefs.data.showKeyViewer) {
			keyViewer = new objects.KeyViewer(0, 0, this);
			keyViewer.visible = !ClientPrefs.data.hideHud;
			uiGroup.insert(0, keyViewer);
		}

		uiGroup.cameras = [camHUD];
		noteGroup.cameras = [camHUD];
		comboGroup.cameras = [ClientPrefs.data.comboInGame ? camGame : camHUD];
		showRating = ClientPrefs.data.showRating;
		showCombo = ClientPrefs.data.showCombo;
		showComboNum = ClientPrefs.data.showComboNum;

		startingSong = true;

		#if LUA_ALLOWED
		for (notetype in noteTypes)
			startLuasNamed('custom_notetypes/' + notetype + '.lua');
		for (event in eventsPushed)
			startLuasNamed('custom_events/' + event + '.lua');
		#end

		#if HSCRIPT_ALLOWED
		for (notetype in noteTypes)
			startHScriptsNamed('custom_notetypes/' + notetype + '.hx');
		for (event in eventsPushed)
			startHScriptsNamed('custom_events/' + event + '.hx');
		#end
		noteTypes = null;
		eventsPushed = null;

		// SONG SPECIFIC SCRIPTS
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// Para canciones de StepMania/NotITG, buscar scripts en la carpeta songs/
		if (isStepManiaLevel() && customAudioPath != null)
		{
			#if sys
			// Extraer la ruta de la carpeta de la canción de StepMania
			var smFolder:String = haxe.io.Path.directory(customAudioPath);

			if (sys.FileSystem.exists(smFolder))
			{
				var files = CoolUtil.sortAlphabetically(sys.FileSystem.readDirectory(smFolder));

				for (file in files)
				{
					#if LUA_ALLOWED
					if(file.toLowerCase().endsWith('.lua'))
					{
						trace('Loading SM Lua script: $file');
						if (backend.ScriptRuntimeProfile.allowLua()) new FunkinLua(smFolder + '/' + file);
					}
					#end

					#if HSCRIPT_ALLOWED
					if(backend.PsychScriptFiles.available(file))
					{
						trace('Loading SM HScript: $file');
						initHScript(smFolder + '/' + file);
					}
					#end
				}
			}
			else
			{
				trace('SM folder not found: $smFolder');
			}
			#end
		}
		else // Para canciones normales, buscar en data/
		{
			var scriptFolder = Paths.formatToSongPath(Song.resourceName(SONG));
			for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'data/$scriptFolder/'))
				for (file in CoolUtil.sortAlphabetically(Paths.readDirectory(folder)))
				{
					#if LUA_ALLOWED
					if(file.toLowerCase().endsWith('.lua'))
						if (backend.ScriptRuntimeProfile.allowLua()) new FunkinLua(folder + file);
					#end

					#if HSCRIPT_ALLOWED
					if(backend.PsychScriptFiles.available(file))
						initHScript(folder + file);
					#end
				}
		}
		#end

		#if mobile
		addMobileControls();
		mobileControls.instance.visible = true;
		mobileControls.onButtonDown.add(onButtonPress);
		mobileControls.onButtonUp.add(onButtonRelease);
		#if android
		if (Std.isOfType(mobileControls,mobile.objects.Hitbox)) {
			// Flixel registers its point in the priority-0 handler first.
			FlxG.stage.addEventListener(openfl.events.TouchEvent.TOUCH_BEGIN, rememberTouch,false,-10);
			FlxG.stage.addEventListener(openfl.events.TouchEvent.TOUCH_END, finishTouch,false,-10);
		}
		#end

		#end

		if (backend.SereinPerspective3D.shouldCreate(ClientPrefs.data.serein3DMode, Reflect.field(stageData, 'perspectiveFloor')))
		{
			var floor = backend.SereinPerspective3D.createFloor(FlxG.width, FlxG.height);
			floor.cameras = [camGame];
			var index = members.indexOf(gfGroup);
			if (index < 0) index = members.indexOf(dadGroup);
			insert(index < 0 ? 0 : index, floor);
		}
		if(eventNotes.length > 0)
		{
			for (event in eventNotes) event.strumTime -= eventEarlyTrigger(event);
			haxe.ds.ArraySort.sort(eventNotes, sortByTime);
			prepareScrollVelocity();
		}

		#if (HSCRIPT_ALLOWED && MODS_ALLOWED)
		songClass = backend.NativeSong.loadSongClass(this);
		#end
		emitSongEvent('CREATE');
		// Play the chart's configured video intro or the supplied fallback video.
		// Missing assets and disabled codecs fall back to the normal countdown.
		if (!trySereinVideoIntro()) startCallback();
		RecalculateRating(false, false);

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		//PRECACHING THINGS THAT GET USED FREQUENTLY TO AVOID LAGSPIKES
		if(shouldUseGlobalHitsounds())
			Paths.sound('hitsounds/' + ClientPrefs.data.hitSounds);
		if(isSlice() || !ClientPrefs.data.ghostTapping) for (i in 1...4) Paths.sound('missnote$i');
		Paths.image('alphabet');

		if (PauseSubState.songName != null)
			Paths.music(PauseSubState.songName);
		else if(Paths.formatToSongPath(ClientPrefs.data.pauseMusic) != 'none')
			Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic));

		resetRPC();

		#if SEREIN_3D
		if (ClientPrefs.data.scene3dEnabled && scene3D == null && Std.isOfType(stageData.scene3D, String) && stageData.scene3D.trim() != '')
			load3DScene(stageData.scene3D);
		if (ClientPrefs.data.scene3dEnabled && scene3D == null && Paths.fileExists('stages3d/' + curStage + '.json', TEXT)) load3DScene(curStage);
		#end
		stagesFunc(function(stage:BaseStage) stage.createPost());
		iconArray=[iconP1,iconP2];healthBarBG=healthBar.bg;
		if(backend.codename.CodenameCompat.active) backend.codename.CodenameCompat.loadScripts(this);
		callOnScripts('onCreatePost');

		// Initialize modcharts after all scripts are loaded
		initModchart();
		#if MODCHARTS_NOTITG_ALLOWED
		if (Manager.instance != null && ClientPrefs.data.modchartDebug)
			createModchartDebugOverlay();
		#end

		// Initialize gradient time bar
		if (ClientPrefs.data.shadedTimeBar) {
			reloadGradientColors();
			gradientTimebar();
		}

		var splash:NoteSplash = new NoteSplash();
		grpNoteSplashes.add(splash);
		splash.alpha = 0.000001; //cant make it invisible or it won't allow precaching

		SustainSplash.startCrochet = Conductor.stepCrochet;
		SustainSplash.frameRate = Math.floor(24 / 100 * SONG.bpm);
		var holdSplash:SustainSplash = new SustainSplash();
		holdSplash.alpha = 0.0001;

		#if mobile
		addTouchPad('NONE', 'P');
		addTouchPadCamera();
		pauseButton = touchPad.buttonP;
		pauseButton.onDown.callback = function() {
			requestGameplayPause();
		};
		if (Std.isOfType(mobileControls, mobile.objects.Hitbox))
			(cast mobileControls:mobile.objects.Hitbox).inputAllowed = point ->
				!mobile.backend.MobileControls.ownsGameplayPoint(point.x, point.y);
		#end

		super.create();
		initGameplayRuntimeBridgeIfNeeded();

		updateScriptStats();

		cacheCountdown();
		cachePopUpScore();

		if (versionText != null)
			add(versionText);

		if(eventNotes.length > 0) checkEventNote();
	}

	function hasModchart():Bool
	{
		#if MODCHARTS_NOTITG_ALLOWED
		var hasModchartFunction:Bool = false;

		#if LUA_ALLOWED
		for (script in luaArray) {
			if (script != null && !script.closed && script.lua != null) {
				Lua.getglobal(script.lua, 'onInitModchart');
				var type:Int = Lua.type(script.lua, -1);
				Lua.pop(script.lua, 1);

				if (type == Lua.LUA_TFUNCTION) {
					hasModchartFunction = true;
					break;
				}
			}
		}
		#end

		#if HSCRIPT_ALLOWED
		if (!hasModchartFunction) {
			for (script in hscriptArray) {
				@:privateAccess
				if (script != null && script.exists('onInitModchart')) {
					hasModchartFunction = true;
					break;
				}
			}
		}
		#end

		return hasModchartFunction;
		#else
		return false;
		#end
	}

	function showModchartWarning():Void
	{
		isShowingModchartWarning = true;

		// Fondo negro
		var blackBG:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		blackBG.scrollFactor.set();
		blackBG.cameras = [camHUD];
		add(blackBG);

		// Texto "EVENT MODE" estilo NotITG
		var warningText:FlxText = new FlxText(getGameplaySafeX(), 0, getGameplaySafeWidth(), "EVENTS MODE!");
		warningText.setFormat(Paths.font("aller.ttf"), 72, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		warningText.borderSize = 4;
		warningText.screenCenter();
		warningText.y -= 100;
		warningText.scrollFactor.set();
		warningText.cameras = [camHUD];
		warningText.alpha = 0;
		add(warningText);

		// Texto secundario
		var subText:FlxText = new FlxText(getGameplaySafeX(), 0, getGameplaySafeWidth(), "Modcharts Enabled");
		subText.setFormat(Paths.font("aller.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		subText.borderSize = 2;
		subText.screenCenter();
		subText.y += 50;
		subText.scrollFactor.set();
		subText.cameras = [camHUD];
		subText.alpha = 0;
		add(subText);

		// Animación de entrada
		FlxTween.tween(warningText, {alpha: 1}, 0.3, {ease: FlxEase.cubeOut});

		FlxTween.tween(subText, {alpha: 1}, 0.4, {
			ease: FlxEase.cubeOut,
			startDelay: 0.2,
			onComplete: function(twn:FlxTween) {
				// Esperar un poco y hacer el efecto de confirmación
				new FlxTimer().start(0.3, function(tmr:FlxTimer) {
					// Sonido de confirmación
					FlxG.sound.play(Paths.sound('confirmMenu'));

					// Cambiar textos a verde
					warningText.color = FlxColor.LIME;
					subText.color = FlxColor.LIME;

					// Crear partículas de explosión desde el centro
					var centerX:Float = getGameplaySafeX() + getGameplaySafeWidth() / 2;
					var centerY:Float = getGameplaySafeY() + getGameplaySafeHeight() / 2;

					for (i in 0...16) {
						var angle:Float = (360 / 16) * i;
						var particle:FlxSprite = new FlxSprite(centerX, centerY);
						particle.makeGraphic(10, 10, FlxColor.LIME);
						particle.scrollFactor.set();
						particle.cameras = [camHUD];
						add(particle);

						var targetX:Float = particle.x + Math.cos(angle * Math.PI / 180) * 200;
						var targetY:Float = particle.y + Math.sin(angle * Math.PI / 180) * 200;

						FlxTween.tween(particle, {x: targetX, y: targetY, alpha: 0}, 0.8, {
							ease: FlxEase.cubeOut,
							onComplete: function(twn:FlxTween) {
								particle.destroy();
							}
						});
					}
				});
			}
		});

		// Después de 2 segundos, desaparecer instantáneamente y continuar
		new FlxTimer().start(2.0, function(tmr:FlxTimer) {
			blackBG.destroy();
			warningText.destroy();
			subText.destroy();
			isShowingModchartWarning = false;
			modchartWarningShown = true;

			// Iniciar countdown ahora
			startCountdown();
		});
	}

	function initModchart()
	{
		#if MODCHARTS_NOTITG_ALLOWED
		// Verificar si algún script tiene la función onInitModchart
		var hasModchartFunction:Bool = false;

		#if LUA_ALLOWED
		for (script in luaArray) {
			if (script != null && !script.closed && script.lua != null) {
				Lua.getglobal(script.lua, 'onInitModchart');
				var type:Int = Lua.type(script.lua, -1);
				Lua.pop(script.lua, 1);

				if (type == Lua.LUA_TFUNCTION) {
					hasModchartFunction = true;
					break;
				}
			}
		}
		#end

		#if HSCRIPT_ALLOWED
		if (!hasModchartFunction) {
			for (script in hscriptArray) {
				@:privateAccess
				if (script != null && script.exists('onInitModchart')) {
					hasModchartFunction = true;
					break;
				}
			}
		}
		#end

		// Si no hay función onInitModchart, no inicializar el manager
		if (!hasModchartFunction) {
			//trace("No onInitModchart function found - modchart manager not initialized");
			return;
		}

		// Si hay función onInitModchart, activar automáticamente el modcharting
		//trace("onInitModchart function detected - initializing modchart manager");

		try {
			if (Manager.instance == null) {
				var manager = new Manager();
				add(manager);
				trace("Modchart Manager initialized successfully");
			}
			setOnScripts('instance', Manager.instance);
			setOnScripts('manager', Manager.instance);
			setOnScripts('modManager', Manager.instance);
			setOnScripts('modchartManager', Manager.instance);

			// Wait a frame to ensure Manager is fully initialized
			modchartInitCallback = function() {
				if (PlayState.instance != this || Manager.instance == null || luaArray == null) {
					FlxG.signals.postUpdate.remove(modchartInitCallback);
					modchartInitCallback = null;
					return;
				}
				setOnScripts('instance', Manager.instance);
				setOnScripts('manager', Manager.instance);
				setOnScripts('modManager', Manager.instance);
				setOnScripts('modchartManager', Manager.instance);
				callOnScripts('onInitModchart');
				FlxG.signals.postUpdate.remove(modchartInitCallback);
				modchartInitCallback = null;
			};
			FlxG.signals.postUpdate.add(modchartInitCallback);
		} catch (e:Dynamic) {
			trace("Error initializing modcharts: " + e);
		}
		#end
	}

	#if MODCHARTS_NOTITG_ALLOWED
	function createModchartDebugOverlay():Void
	{
		if (modchartDebugTxt != null || Manager.instance == null)
			return;

		modchartDebugEnabled = true;
		modchartDebugAccum = 0;
		modchartDebugSamples = 0;
		modchartDebugRefresh = 999;
		modchartAverageFPS = ClientPrefs.data.framerate;
		Manager.instance.rendererStats.collectDebugStats = true;

		modchartDebugTxt = new FlxText(0, 10, 360, "", 18);
		modchartDebugTxt.setFormat(Paths.font("NotoSans-Medium.ttf"), 18, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.SHADOW, FlxColor.BLACK);
		modchartDebugTxt.scrollFactor.set();
		modchartDebugTxt.borderSize = 1.2;
		modchartDebugTxt.alpha = 0.7;
		modchartDebugTxt.wordWrap = false;
		modchartDebugTxt.cameras = [camOther];
		add(modchartDebugTxt);

		positionModchartDebugOverlay();
		updateModchartDebugOverlay(0);
	}

	function destroyModchartDebugOverlay():Void
	{
		modchartDebugEnabled = false;
		modchartDebugRefresh = 0;
		if (Manager.instance != null)
			Manager.instance.rendererStats.collectDebugStats = false;
		if (modchartDebugTxt != null)
		{
			remove(modchartDebugTxt);
			modchartDebugTxt.destroy();
			modchartDebugTxt = null;
		}
	}

	function syncModchartDebugOverlay(elapsed:Float):Void
	{
		if (Manager.instance == null)
		{
			destroyModchartDebugOverlay();
			return;
		}

		if (!ClientPrefs.data.modchartDebug)
		{
			destroyModchartDebugOverlay();
			return;
		}

		if (modchartDebugTxt == null)
			createModchartDebugOverlay();

		updateModchartDebugOverlay(elapsed);
	}

	inline function positionModchartDebugOverlay():Void
	{
		if (modchartDebugTxt == null)
			return;

		modchartDebugTxt.x = FlxG.width - modchartDebugTxt.width - 10;
		modchartDebugTxt.y = 10;
	}

	function updateModchartDebugOverlay(elapsed:Float):Void
	{
		if (!modchartDebugEnabled || modchartDebugTxt == null || Manager.instance == null)
			return;

		Manager.instance.rendererStats.collectDebugStats = true;

		if (elapsed > 0)
		{
			modchartDebugAccum += elapsed;
			modchartDebugSamples++;
			if (modchartDebugSamples >= 30)
			{
				modchartAverageFPS = modchartDebugSamples / modchartDebugAccum;
				modchartDebugAccum = 0;
				modchartDebugSamples = 0;
			}

			modchartDebugRefresh += elapsed;
			if (modchartDebugRefresh < 0.12)
				return;
			modchartDebugRefresh = 0;
		}

		final stats = Manager.instance.rendererStats;
		final currentFPS = Main.fpsVar != null ? Main.fpsVar.currentFPS : ClientPrefs.data.framerate;
		final averageFPS = modchartAverageFPS > 0 ? modchartAverageFPS : currentFPS;
		final verticesPerFrame = stats != null ? stats.dbgVertices : 0;
		final drawsPerFrame = stats != null ? stats.dbgDrawCmds : 0;
		final drawsPerSecond = Std.int(Math.round(drawsPerFrame * averageFPS));
		final memoryText = Main.fpsVar != null ? Std.int(Math.round(Main.fpsVar.memoryMegas / 1048576)) + " MB" : "0 MB";
		final activeHolds = stats != null ? stats.dbgActiveHolds : 0;
		final holdCmds = stats != null ? stats.dbgHoldCmds : 0;
		final pathCmds = stats != null ? stats.dbgPathCmds : 0;
		final emitMs = stats != null ? stats.dbgEmitMs : 0.0;
		final holdSubdivisions = stats != null ? stats.dbgHoldSubdivisions : 0;
		final pathQuality = stats != null ? stats.dbgPathQuality : 1.0;
		final itemText = stats != null ? '${stats.dbgArrows}N/${stats.dbgHolds}H/${stats.dbgReceptors}R/${stats.dbgAttachments}A' : '0N/0H/0R/0A';

		modchartDebugTxt.text =
			'${currentFPS} FPS / ${Std.int(Math.round(averageFPS))} AVG' +
			'\n${formatFloatLocal(frameTimeFromFPS(currentFPS), 1)} ms frame' +
			'\nPF ${Manager.instance.activePlayfieldCount} | Mods ${Manager.instance.totalModifierCount} | Events ${Manager.instance.totalEventCount}' +
			'\nItems ${itemText}' +
			'\nVerts ${verticesPerFrame} | Draws ${drawsPerFrame} (${drawsPerSecond}/s)' +
			'\nHolds ${holdCmds}/${activeHolds} | Paths ${pathCmds}' +
			'\nEmit ${formatFloatLocal(emitMs, 2)} ms | Subdiv ${holdSubdivisions} | Q ${formatFloatLocal(pathQuality, 2)}' +
			'\nGC ${memoryText} | OpenFL';

		positionModchartDebugOverlay();
	}

	inline function frameTimeFromFPS(fps:Int):Float
		return fps > 0 ? 1000 / fps : 0;

	function formatFloatLocal(value:Float, decimals:Int):String
	{
		var multiplier = Math.pow(10, decimals);
		var rounded = Math.round(value * multiplier) / multiplier;
		var str = Std.string(rounded);
		if (str.indexOf('.') == -1)
			str += '.';
		var parts = str.split('.');
		while (parts[1].length < decimals)
			parts[1] += '0';
		return parts[0] + '.' + parts[1];
	}
	#end

	function set_songSpeed(value:Float):Float
	{
		if(generatedMusic)
		{
			var ratio:Float = value / songSpeed; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members) note.resizeByRatio(ratio);
				for (note in unspawnNotes) note.resizeByRatio(ratio);
			}
		}
		songSpeed = value;
		noteKillOffset = Math.max(Conductor.stepCrochet, 350 / songSpeed * playbackRate);
		return value;
	}

	function set_playbackRate(value:Float):Float
	{
		#if FLX_PITCH
		if(generatedMusic)
		{
			backend.SongAudioPlayback.setPitch(vocalTracks(), value);
			FlxG.sound.music.pitch = value;

			var ratio:Float = playbackRate / value; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members) note.resizeByRatio(ratio);
				for (note in unspawnNotes) note.resizeByRatio(ratio);
			}
		}
		playbackRate = value;
		FlxG.animationTimeScale = value;
		Conductor.safeZoneOffset = (isSlice() ? 160.0 : (ClientPrefs.data.safeFrames / 60) * 1000) * value;
		#if VIDEOS_ALLOWED
		setVideoCutsceneRate(value);
		#end
		setOnScripts('playbackRate', playbackRate);
		#else
		playbackRate = 1.0; // ensuring -Crow
		#end
		return playbackRate;
	}

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	public function addTextToDebug(text:String, color:FlxColor) {
        backend.Startup.mark(text);
        if(luaDebugGroup == null || luaDebugGroup.members == null) {
            debug.TraceDisplay.addDebugText(Std.string(text), color);
            Sys.println(text);
            return;
        }
		var debugPanel:psychlua.DebugLuaText = null;
		for (spr in luaDebugGroup.members)
		{
			if (spr != null)
			{
				debugPanel = spr;
				break;
			}
		}
		if (debugPanel == null)
		{
			debugPanel = new psychlua.DebugLuaText();
			luaDebugGroup.add(debugPanel);
		}
		debugPanel.pushMessage(text, color);
		debug.TraceDisplay.addDebugText(Std.string(text), color);

		Sys.println(text);
	}
	#end

	public function reloadHealthBarColors() {
		healthBar.setColors(FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]),
			FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]));
	}

	public function addCharacterToList(newCharacter:String, type:Int) {
		switch(type) {
			case 0:
				if(!boyfriendMap.exists(newCharacter)) {
					var newBoyfriend:Character = new Character(0, 0, newCharacter, true);
					boyfriendMap.set(newCharacter, newBoyfriend);
					boyfriendGroup.add(newBoyfriend);
					startCharacterPos(newBoyfriend);
					newBoyfriend.alpha = 0.00001;
					startCharacterScripts(newBoyfriend.curCharacter);
				}

			case 1:
				if(!dadMap.exists(newCharacter)) {
					var newDad:Character = new Character(0, 0, newCharacter);
					dadMap.set(newCharacter, newDad);
					dadGroup.add(newDad);
					startCharacterPos(newDad, true);
					newDad.alpha = 0.00001;
					startCharacterScripts(newDad.curCharacter);
				}

			case 2:
				if(gf != null && !gfMap.exists(newCharacter)) {
					var newGf:Character = new Character(0, 0, newCharacter, false, false, true);
					newGf.scrollFactor.set(0.95, 0.95);
					gfMap.set(newCharacter, newGf);
					gfGroup.add(newGf);
					startCharacterPos(newGf);
					newGf.alpha = 0.00001;
					startCharacterScripts(newGf.curCharacter);
				}
		}
	}

	function startCharacterScripts(name:String)
	{
		if(backend.codename.CodenameCompat.active) return;
		// Lua
		#if LUA_ALLOWED
		var doPush:Bool = false;
		var luaFile:String = 'characters/$name.lua';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(luaFile);
		if(AssetLoader.exists(replacePath, TEXT))
		{
			luaFile = replacePath;
			doPush = true;
		}
		else
		{
			luaFile = Paths.getSharedPath(luaFile);
			if(AssetLoader.exists(luaFile, TEXT))
				doPush = true;
		}
		#else
		luaFile = Paths.getSharedPath(luaFile);
		if(AssetLoader.exists(luaFile, TEXT)) doPush = true;
		#end

		if(doPush)
		{
			for (script in luaArray)
			{
				if(script.scriptName == luaFile)
				{
					doPush = false;
					break;
				}
			}
			if(doPush) if (backend.ScriptRuntimeProfile.allowLua()) new FunkinLua(luaFile);
		}
		#end

		#if HSCRIPT_ALLOWED
		startHScriptsNamed('characters/' + name + '.hx');
		#end
	}

	public function getLuaObject(tag:String):Dynamic
		return variables.get(tag);

	function startCharacterPos(char:Character, ?gfCheck:Bool = false) {
		if(gfCheck && char.curCharacter.startsWith('gf')) { //IF DAD IS GIRLFRIEND, HE GOES TO HER POSITION
			char.setPosition(GF_X, GF_Y);
			char.scrollFactor.set(0.95, 0.95);
			char.danceEveryNumBeats = 2;
		}
		char.x += char.positionArray[0];
		char.y += char.positionArray[1];
	}

	public var videoCutscene:VideoSprite = null;
	#if VIDEOS_ALLOWED
	inline function setVideoCutsceneRate(rate:Float)
	{
		if (videoCutscene != null) videoCutscene.syncPlaybackRate(rate);
	}
	#end
	var videoFailurePending:Bool = false;
	function recoverFailedVideo(forMidSong:Bool, ?continuation:Void->Void):Void
	{
		inCutscene = false;
		canPause = true;
		if(forMidSong || videoFailurePending) return;
		videoFailurePending = true;
		// Let the calling Lua/HScript finish setting its seen-cutscene flag first.
		new FlxTimer().start(0.001, function(_)
		{
			videoFailurePending = false;
			if (PlayState.instance == this && !isDead && !transitioning && videoCutscene == null)
			{
				if (continuation != null) continuation();
				else startAndEnd();
			}
		});
	}
	public function startVideo(name:String, forMidSong:Bool = false, canSkip:Bool = true, loop:Bool = false, playOnLoad:Bool = true)
	{
		return startVideoWithContinuation(name, forMidSong, canSkip, loop, playOnLoad, null);
	}

	public function startVideoWithContinuation(name:String, forMidSong:Bool, canSkip:Bool, loop:Bool, playOnLoad:Bool, continuation:Void->Void)
	{
		#if VIDEOS_ALLOWED
		inCutscene = !forMidSong;
		canPause = true;

		var fileName = backend.NativeSong.localVideo(name) ?? Paths.video(name);
		var foundFile = AssetLoader.exists(fileName, BINARY);
		if (foundFile)
		{
			if(videoCutscene != null) { videoCutscene.destroy(); videoCutscene = null; }
			try videoCutscene = new VideoSprite(fileName, forMidSong, canSkip, loop)
			catch(e:Dynamic)
			{
				trace('Video could not load: ' + Std.string(e));
				recoverFailedVideo(forMidSong, continuation);
				return null;
			}
			if(!videoCutscene.loaded)
			{
				videoCutscene.destroy(); videoCutscene = null;
				recoverFailedVideo(forMidSong, continuation);
				return null;
			}
			if(forMidSong) setVideoCutsceneRate(playbackRate);

			// Clear the reference for both cutscenes and in-song videos.
			var cutscene = videoCutscene;
			function onVideoEnd()
			{
				if (videoCutscene != cutscene) return;
				videoCutscene = null;
				if (forMidSong || PlayState.instance != this || transitioning) return;
				if (continuation != null && !isDead)
				{
					continuation();
					return;
				}
				if (!isDead && generatedMusic && PlayState.SONG.notes[Std.int(curStep / 16)] != null && !endingSong && !isCameraOnForcedPos)
				{
					moveCameraSection();
					FlxG.camera.snapToTarget();
				}
				canPause = true;
				inCutscene = false;
				startAndEnd();
			}
			videoCutscene.finishCallback = onVideoEnd;
			videoCutscene.onSkip = onVideoEnd;
			if (GameOverSubstate.instance != null && isDead) GameOverSubstate.instance.add(videoCutscene);
			else add(videoCutscene);

			if (playOnLoad && !cutscene.play() && videoCutscene == cutscene)
			{
				cutscene.destroy(); videoCutscene = null;
				recoverFailedVideo(forMidSong, continuation);
				return null;
			}
			return videoCutscene;
		}
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		else addTextToDebug("Video not found: " + fileName, FlxColor.RED);
		#else
		else FlxG.log.error("Video not found: " + fileName);
		#end
		recoverFailedVideo(forMidSong, continuation);
		#else
		FlxG.log.warn('Platform not supported!');
		recoverFailedVideo(forMidSong, continuation);
		#end
		return null;
	}

	#if VIDEOS_ALLOWED
	function playSongVideos(queue:Array<serein.editor.SereinCutsceneIntro.SereinIntroVideo>):Bool
	{
		var playable = SereinCutsceneIntro.forMode(queue,isStoryMode).filter(function(item) {
			var path = backend.NativeSong.localVideo(item.clip) ?? Paths.video(item.clip);
			if (AssetLoader.exists(path, BINARY)) return true;
			FlxG.log.warn('Missing cutscene clip: ' + item.clip);
			return false;
		});
		if (playable.length == 0) return false;
		function advance():Void
		{
			if (PlayState.instance != this || transitioning || isDead) return;
			var item = playable.shift();
			// The last clip owns the normal camera/countdown or end-song handoff.
			startVideoWithContinuation(item.clip, false, item.skippable, false, true,
				playable.length == 0 ? null : advance);
		}
		advance();
		return videoCutscene != null || videoFailurePending;
	}
	#end

	function trySereinVideoIntro():Bool
	{
		#if VIDEOS_ALLOWED
		if (seenCutscene || chartingMode || startOnTime > 0 || skipCountdown || videoCutscene != null)
			return false;
		var cutscene = AssetLoader.loadText(Paths.json(Paths.formatToSongPath(Song.resourceName(SONG)) + '/intro-video'));
		if (cutscene != null)
		{
			try
			{
				var intro = SereinCutsceneIntro.readQueue(Paths.stripBOM(cutscene));
				if (SereinCutsceneIntro.forMode(intro,isStoryMode).length == 0) return false;
				if (playSongVideos(intro)) return true;
			}
			catch (error:Dynamic) FlxG.log.warn('Invalid song intro for $songName: $error');
		}
		// Darnell stays with PhillyStreets so its can animation runs exactly once.
		var clip = backend.NativeSong.tankIntro(songName,ClientPrefs.data.cursing);
		if (clip == null || (!isStoryMode && !backend.NativeSong.freeplayMovie(clip))) return false;
		var path = backend.NativeSong.localVideo(clip) ?? Paths.video(clip);
		if (!AssetLoader.exists(path,BINARY)) {
			// A legacy MP4 is an option only for the same, uncensored Pico mix.
			if (!isStoryMode || clip != 'stressPicoCutscene.mkv' ||
				!AssetLoader.exists(Paths.video('stressPicoCutscene'),BINARY)) return false;
			clip = 'stressPicoCutscene';
		}
		return startVideo(clip) != null || videoFailurePending;
		#else
		return false;
		#end
	}

	var endingVideoAttempted:Bool = false;
	function trySereinVideoEnding():Bool
	{
		#if VIDEOS_ALLOWED
		if (endingVideoAttempted || chartingMode || startingSong || (videoCutscene != null && !videoCutscene.waiting)) return false;
		endingVideoAttempted = true;
		var ending:serein.editor.SereinCutsceneIntro.SereinIntroVideo = null;
		var configuration = AssetLoader.loadText(Paths.json(Paths.formatToSongPath(Song.resourceName(SONG)) + '/ending-video'));
		if (configuration != null) {
			try return playSongVideos(SereinCutsceneIntro.readQueue(Paths.stripBOM(configuration)))
			catch (error:Dynamic) FlxG.log.warn('Invalid song ending for $songName: $error');
		} else {
			var clip = switch (songName) {
				case '2hot': '2hotCutscene';
				case 'blazin': 'blazinCutscene';
				default: null;
			};
			if (clip != null && (isStoryMode || backend.NativeSong.freeplayMovie(clip)))
				ending = SereinCutsceneIntro.make(clip, true, isStoryMode);
		}
		if (ending == null || (ending.storyOnly && !isStoryMode)) return false;
		var path = backend.NativeSong.localVideo(ending.clip) ?? Paths.video(ending.clip);
		if (!(#if sys sys.FileSystem.exists(path) || #end AssetLoader.exists(path, BINARY))) return false;
		return startVideo(ending.clip, false, ending.skippable) != null || videoFailurePending;
		#else
		return false;
		#end
	}
	function startAndEnd()
	{
		if(endingSong)
			endSong();
		else
			startCountdown();
	}

	var dialogueCount:Int = 0;
	public var psychDialogue:DialogueBoxPsych;
	//You don't have to add a song, just saying. You can just do "startDialogue(DialogueBoxPsych.parseDialogue(Paths.json(songName + '/dialogue')))" and it should load dialogue.json
	public function startDialogue(dialogueFile:DialogueFile, ?song:String = null):Void
	{
		// TO DO: Make this more flexible, maybe?
		if(psychDialogue != null) return;

		if(dialogueFile.dialogue.length > 0) {
			inCutscene = true;
			psychDialogue = new DialogueBoxPsych(dialogueFile, song);
			psychDialogue.scrollFactor.set();
			if(endingSong) {
				psychDialogue.finishThing = function() {
					psychDialogue = null;
					endSong();
				}
			} else {
				psychDialogue.finishThing = function() {
					psychDialogue = null;
					startCountdown();
				}
			}
			psychDialogue.nextDialogueThing = startNextDialogue;
			psychDialogue.skipDialogueThing = skipDialogue;
			psychDialogue.cameras = [camHUD];
			add(psychDialogue);
		} else {
			FlxG.log.warn('Your dialogue file is badly formatted!');
			startAndEnd();
		}
	}

	var startTimer:FlxTimer;
	var finishTimer:FlxTimer = null;

	// For being able to mess with the sprites on Lua
	public var countdownReady:FlxSprite;
	public var countdownSet:FlxSprite;
	public var countdownGo:FlxSprite;
	public static var startOnTime:Float = 0;

	function cacheCountdown()
	{
		var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
		var introImagesArray:Array<String> = switch(stageUI) {
			case "pixel": ['pixelUI/ready-pixel', 'pixelUI/set-pixel', 'pixelUI/date-pixel'];
			case "normal": ["ready", "set" ,"go"];
			default: ['${uiPrefix}UI/ready${uiPostfix}', '${uiPrefix}UI/set${uiPostfix}', '${uiPrefix}UI/go${uiPostfix}'];
		}
		introAssets.set(stageUI, introImagesArray);
		var introAlts:Array<String> = introAssets.get(stageUI);
		for (asset in introAlts) Paths.image(asset);

		Paths.sound('intro3' + introSoundsSuffix);
		Paths.sound('intro2' + introSoundsSuffix);
		Paths.sound('intro1' + introSoundsSuffix);
		Paths.sound('introGo' + introSoundsSuffix);
	}

	public function startCountdown()
	{
		if(startedCountdown) {
			callOnScripts('onStartCountdown');
			return false;
		}

		seenCutscene = true;
		inCutscene = false;

		var introBpm:Float = SONG.bpm;
		if (SONG.notes != null && SONG.notes.length > 0 && SONG.notes[0] != null && SONG.notes[0].changeBPM && SONG.notes[0].bpm > 0)
			introBpm = SONG.notes[0].bpm;
		Conductor.bpm = introBpm;
		setOnScripts('curBpm', Conductor.bpm);
		setOnScripts('crochet', Conductor.crochet);
		setOnScripts('stepCrochet', Conductor.stepCrochet);

		var ret:Dynamic = callOnScripts('onStartCountdown', null, true);
		if(ret != LuaUtils.Function_Stop) {
			if (skipCountdown || startOnTime > 0) skipArrowStartTween = true;

			canPause = true;
			generateStaticArrows(0);
			generateStaticArrows(1);
			backend.codename.CodenameCompat.applyStrums(this);
			backend.GFStrumline.create(this);
			for (i in 0...playerStrums.length) {
				setOnScripts('defaultPlayerStrumX' + i, playerStrums.members[i].x);
				setOnScripts('defaultPlayerStrumY' + i, playerStrums.members[i].y);
			}
			for (i in 0...opponentStrums.length) {
				setOnScripts('defaultOpponentStrumX' + i, opponentStrums.members[i].x);
				setOnScripts('defaultOpponentStrumY' + i, opponentStrums.members[i].y);
				//if(ClientPrefs.data.middleScroll) opponentStrums.members[i].visible = false;
			}

			startedCountdown = true;
			emitSongEvent('COUNTDOWN_START');
			Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
			setOnScripts('startedCountdown', true);
			callOnScripts('onCountdownStarted');

			var swagCounter:Int = 0;
			if (startOnTime > 0 || skipCountdown) {
				if (startOnTime > 0) clearNotesBefore(startOnTime);
				// startSong owns the first seek after installing this song's master.
				Conductor.songPosition = Conductor.offset;
				return true;
			}
			moveCameraSection();

			final countdownStepTime:Float = Conductor.crochet / 1000 / playbackRate;
			startTimer = new FlxTimer().start(countdownStepTime, function(tmr:FlxTimer)
			{
				characterBopper(tmr.loopsLeft);

				var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
				var introImagesArray:Array<String> = switch(stageUI) {
					case "pixel": ['pixelUI/ready-pixel', 'pixelUI/set-pixel', 'pixelUI/date-pixel'];
					case "normal": ["ready", "set" ,"go"];
					default: ['${uiPrefix}UI/ready${uiPostfix}', '${uiPrefix}UI/set${uiPostfix}', '${uiPrefix}UI/go${uiPostfix}'];
				}
				introAssets.set(stageUI, introImagesArray);

				var introAlts:Array<String> = introAssets.get(stageUI);
				var antialias:Bool = (ClientPrefs.data.antialiasing && !isPixelStage);
				var tick:Countdown = THREE;

				switch (swagCounter)
				{
					case 0:
						FlxG.sound.play(Paths.sound('intro3' + introSoundsSuffix), 0.6);
						tick = THREE;
					case 1:
						countdownReady = createCountdownSprite(introAlts[0], antialias);
						FlxG.sound.play(Paths.sound('intro2' + introSoundsSuffix), 0.6);
						tick = TWO;
					case 2:
						countdownSet = createCountdownSprite(introAlts[1], antialias);
						FlxG.sound.play(Paths.sound('intro1' + introSoundsSuffix), 0.6);
						tick = ONE;
					case 3:
						countdownGo = createCountdownSprite(introAlts[2], antialias);
						FlxG.sound.play(Paths.sound('introGo' + introSoundsSuffix), 0.6);
						tick = GO;
						if (ClientPrefs.data.heyIntro)
						{
							if (boyfriend != null && boyfriend.hasAnimation('hey'))
							{
								boyfriend.playAnim('hey', true);
								boyfriend.specialAnim = true;
								boyfriend.heyTimer = 0.6;
							}
							if (gf != null && gf.hasAnimation('cheer'))
							{
								gf.playAnim('cheer', true);
								gf.specialAnim = true;
								gf.heyTimer = 0.6;
							}
						}
					case 4:
						tick = START;
				}

				if(!skipArrowStartTween)
				{
					notes.forEachAlive(function(note:Note) {
						if(ClientPrefs.data.opponentStrums || note.mustPress)
						{
							note.copyAlpha = false;
							note.alpha = note.multAlpha;
							if(ClientPrefs.data.middleScroll && !note.mustPress)
								note.alpha *= 0.35;
						}
					});
				}

				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);
				callOnHScript('onCountdownTick', [tick, swagCounter]);

				swagCounter += 1;
			}, 5);
		}

		// Limpiar UI no utilizada después del countdown (Android)
		#if android
		backend.MemoryManager.clearUnusedUI();
		#end

		return true;
	}

	inline private function createCountdownSprite(image:String, antialias:Bool):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(image));
		spr.cameras = [camHUD];
		spr.scrollFactor.set();
		spr.updateHitbox();

		if (PlayState.isPixelStage)
			spr.setGraphicSize(Std.int(spr.width * daPixelZoom));

		spr.screenCenter();
		spr.antialiasing = antialias;
		insert(members.indexOf(noteGroup), spr);
		FlxTween.tween(spr, {/*y: spr.y + 100,*/ alpha: 0}, Conductor.crochet / 1000, {
			ease: FlxEase.cubeInOut,
			onComplete: function(twn:FlxTween)
			{
				remove(spr);
				spr.destroy();
			}
		});
		return spr;
	}

	public function resumeWithCountdown(?pauseSubState:PauseSubState):Void
	{
		var ret:Dynamic = callOnScripts('onResumeCountdown', null, true);
		if (ret != LuaUtils.Function_Stop)
		{
			var swagCounter:Int = 0;
			new FlxTimer().start(Conductor.crochet / 1000 / playbackRate, function(tmr:FlxTimer)
			{
				var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
				var introImagesArray:Array<String> = switch (stageUI)
				{
					case "pixel": ['pixelUI/get-pixel', 'pixelUI/ready-pixel', 'pixelUI/set-pixel', 'pixelUI/date-pixel'];
					case "normal": ["get", "ready", "set", "go"];
					default: ['${uiPrefix}UI/get${uiPostfix}', '${uiPrefix}UI/ready${uiPostfix}', '${uiPrefix}UI/set${uiPostfix}', '${uiPrefix}UI/go${uiPostfix}'];
				}
				introAssets.set(stageUI, introImagesArray);

				var introAlts:Array<String> = introAssets.get(stageUI);
				var antialias:Bool = (ClientPrefs.data.antialiasing && !isPixelStage);
				var tick:Countdown = THREE;

				switch (swagCounter)
				{
					case 0:
						FlxG.sound.play(Paths.sound('intro3' + introSoundsSuffix), 0.6);
						tick = THREE;
					case 1:
						countdownReady = createCountdownSprite(introAlts[1], antialias);
						FlxG.sound.play(Paths.sound('intro2' + introSoundsSuffix), 0.6);
						tick = TWO;
					case 2:
						countdownSet = createCountdownSprite(introAlts[2], antialias);
						FlxG.sound.play(Paths.sound('intro1' + introSoundsSuffix), 0.6);
						tick = ONE;
					case 3:
						countdownGo = createCountdownSprite(introAlts[3], antialias);
						FlxG.sound.play(Paths.sound('introGo' + introSoundsSuffix), 0.6);
						tick = GO;
					case 4:
						if (pauseSubState != null)
						{
							pauseSubState.close();
						}
						else
						{
							if (FlxG.sound.music != null && !startingSong && canResync) resyncVocals();
							#if LUA_ALLOWED
							psychlua.LuaVideo.resumeAll();
							#end
							paused = false;
							resumingWithCountdown = false;
							callOnScripts('onResume');
							emitSongResume();
							resetRPC(startTimer != null && startTimer.finished);
							runSongSyncThread();
						}
						callOnScripts('onResumeCountdownFinished');
						return;
				}

				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);
				callOnHScript('onCountdownTick', [tick, swagCounter]);
				swagCounter += 1;
			}, 5);
		}
		else
		{
			if (pauseSubState != null)
			{
				pauseSubState.close();
			}
			else
			{
				if (FlxG.sound.music != null && !startingSong && canResync) resyncVocals();
				paused = false;
				resumingWithCountdown = false;
				callOnScripts('onResume');
				emitSongResume();
				resetRPC(startTimer != null && startTimer.finished);
				runSongSyncThread();
			}
		}
	}

	function cacheBreakTimerNotes():Void
	{
		if (breakTimerHud != null)
			breakTimerHud.cacheNotes(unspawnNotes);
	}

	function refreshBreakTimerVisualStyle():Void
	{
		if (breakTimerHud != null)
			breakTimerHud.refreshVisualStyle();
	}

	inline function getRenderedStrumCenterX(strum:StrumNote):Float
	{
		#if (MODCHARTS_NOTITG_ALLOWED && LUA_ALLOWED)
		final renderedPoint = LuaModchart.getRenderedStrumPosition(strum);
		if (renderedPoint != null)
			return renderedPoint.x + Manager.ARROW_SIZEDIV2;
		#end
		return strum.x + strum.width / 2;
	}

	inline function getRenderedStrumTopY(strum:StrumNote):Float
	{
		#if (MODCHARTS_NOTITG_ALLOWED && LUA_ALLOWED)
		final renderedPoint = LuaModchart.getRenderedStrumPosition(strum);
		if (renderedPoint != null)
			return renderedPoint.y;
		#end
		return strum.y;
	}

	inline function getMobileAlignedReceptorX(noteData:Int, strumWidth:Float):Float
	{
		#if mobile
		var laneWidth:Float = getGameplaySafeWidth() / 4;
		return getGameplaySafeX() + laneWidth * noteData + (laneWidth - strumWidth) / 2;
		#else
		return 0;
		#end
	}

	inline function getGameplaySafeX():Float
	{
		#if mobile
		return MobileScaleMode.getHorizontalOffset();
		#else
		return 0;
		#end
	}

	inline function getGameplaySafeY():Float
	{
		#if mobile
		return MobileScaleMode.getVerticalOffset();
		#else
		return 0;
		#end
	}

	inline function getGameplaySafeWidth():Float
	{
		#if mobile
		return MobileScaleMode.getSafeWidth();
		#else
		return FlxG.width;
		#end
	}

	inline function getGameplaySafeHeight():Float
	{
		#if mobile
		return MobileScaleMode.getSafeHeight();
		#else
		return FlxG.height;
		#end
	}

	public function addBehindGF(obj:FlxBasic)
	{
		insert(members.indexOf(gfGroup), obj);
	}
	public function addBehindBF(obj:FlxBasic)
	{
		insert(members.indexOf(boyfriendGroup), obj);
	}
	public function addBehindDad(obj:FlxBasic)
	{
		insert(members.indexOf(dadGroup), obj);
	}

	public function clearNotesBefore(time:Float)
	{
		var i:Int = unspawnNotes.length - 1;
		while (i >= 0) {
			var daNote:Note = unspawnNotes[i];
			if(daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;

				//if(!ClientPrefs.data.lowQuality || !cpuControlled) daNote.kill();
				unspawnNotes.remove(daNote);
				daNote.destroy();
			}
			--i;
		}

		i = notes.length - 1;
		while (i >= 0) {
			var daNote:Note = notes.members[i];
			if(daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;
				invalidateNote(daNote);
			}
			--i;
		}
	}

	// fun fact: Dynamic Functions can be overriden by just doing this
	// `updateScore = function(miss:Bool = false) { ... }
	// its like if it was a variable but its just a function!
	// cool right? -Crow
	public dynamic function updateScore(miss:Bool = false, scoreBop:Bool = true)
	{
		var ret:Dynamic = callOnScripts('preUpdateScore', [miss], true);
		if (ret == LuaUtils.Function_Stop)
			return;

		updateScoreText();
		if (!miss && !cpuControlled && scoreBop)
			doScoreBop();

		callOnScripts('onUpdateScore', [miss]);
	}

	/**
	 * Permite a los scripts resetear el control del scoreTxt al motor
	 * Llama a esta función desde Lua con: callMethod('resetScoreTxtOverride')
	 */
	public function resetScoreTxtOverride():Void {
		scoreTxtOverridden = false;
		lastScoreTxtContent = "";
		updateScoreText();
	}

	function abbreviateScore(score:Int):String {
		if (score >= 1_000_000)
			return Std.string(Math.round(score / 10000) / 100) + "M";
		else if (score >= 10_000)
			return Std.string(Math.round(score / 10) / 100) + "K";
		else
			return Std.string(score);
	}

	public dynamic function updateScoreText()
	{
		// Si es un chart de StepMania, actualizar UI personalizado
		if (isStepManiaChart) {
			if (stepmaniaHud != null)
				stepmaniaHud.updateScore(songScore, ratingPercent, ratingName, ratingFC);
			return;
		}

		// Wife3 estándar: rango 0-100%
		var percent:Float = CoolUtil.floorDecimal(ratingPercent * 100, 2);

		// Formateo estándar (sin soporte para >100%)
		var percentDisplay:String = Std.string(percent) + '%';

		var str:String = '';

		var scoreStr:String = ClientPrefs.data.abbreviateScore ? abbreviateScore(songScore) : Std.string(songScore);

		if (ClientPrefs.data.usePsychScoreText)
		{
			str = Language.getPhrase('rating_$ratingName', ratingName);
			if (totalPlayed != 0)
				str += ' (${percent}%) - ' + Language.getPhrase(ratingFC);

			var psychScore:String;
			if(!instakillOnMiss)
				psychScore = Language.getPhrase('score_text', 'Score: {1} | Misses: {2} | Rating: {3}', [scoreStr, songMisses, str]);
			else
				psychScore = Language.getPhrase('score_text_instakill', 'Score: {1} | Rating: {2}', [scoreStr, str]);

			if (scoreTxt.text != lastScoreTxtContent && scoreTxt.text != psychScore)
				scoreTxtOverridden = true;

			if (!scoreTxtOverridden)
			{
				scoreTxt.text = psychScore;
				lastScoreTxtContent = psychScore;
			}
			return;
		}

		str = percentDisplay + ' / ' + ratingName + ' [' + ratingFC + ']';

		var tempScore:String;
		if(!instakillOnMiss)
		{
			// Determinar qué contador mostrar
			var missLabel:String = ClientPrefs.data.badShitBreakCombo ? Language.getPhrase('combo_breaks', 'Combo Breaks') : Language.getPhrase('misses', 'Misses');
			var missCount:Int = ClientPrefs.data.badShitBreakCombo ? comboBreaks : songMisses;

			tempScore = Language.getPhrase('score_text_new', 'Score: {1} | {2}: {3} | Rating: {4} | TPS: {5}/{6}', [scoreStr, missLabel, missCount, str, nps, maxNPS]);
		}
		else
			tempScore = Language.getPhrase('score_text_new_instakill', 'Score: {1} | Rating: {2} | TPS: {3}/{4}', [scoreStr, str, nps, maxNPS]);

		// Detectar si un script modificó el texto externamente
		if (scoreTxt.text != lastScoreTxtContent && scoreTxt.text != tempScore) {
			scoreTxtOverridden = true;
		}

		// Solo actualizar si no ha sido sobrescrito por un script
		if (!scoreTxtOverridden) {
			scoreTxt.text = tempScore;
			lastScoreTxtContent = tempScore;
		}
	}

	function showStepManiaJudgement(ratingName:String)
	{
		if (stepmaniaHud != null)
			stepmaniaHud.showJudgement(ratingName, ClientPrefs.data.hideHud);
	}

	public dynamic function fullComboFunction()
	{
		var flawlesss:Int = ratingsData[0].hits;
		var sicks:Int = ratingsData[1].hits;
		var goods:Int = ratingsData[2].hits;
		var bads:Int = ratingsData[3].hits;
		var shits:Int = ratingsData[4].hits;

		ratingFC = "";
		if(songMisses == 0)
		{
			// ← USAR TRADUCCIONES PARA FC RATINGS
			if (shits > 0) ratingFC = Language.getPhrase('rating_fc', 'FC');
			else if (bads > 0) ratingFC = Language.getPhrase('rating_bfc', 'BFC');
			else if (goods > 0) ratingFC = Language.getPhrase('rating_gfc', 'GFC');
			else if (sicks > 0) ratingFC = Language.getPhrase('rating_sfc', 'SFC');
			else if (flawlesss > 0) ratingFC = Language.getPhrase('rating_efc', 'FFC');
		} else {
			if (songMisses < 2) ratingFC = Language.getPhrase('rating_smc', 'SMC');
			else if (songMisses < 5) ratingFC = Language.getPhrase('rating_lmc', 'LMC');
			else if (songMisses < 10) ratingFC = Language.getPhrase('rating_mmc', 'MMC');
			else ratingFC = Language.getPhrase('rating_hmc', 'HMC');
		}
	}

	public function doScoreBop():Void {
		if(!ClientPrefs.data.scoreZoom)
			return;

		// Para charts StepMania, no animar el contador (el score se actualiza instantáneamente)
		if (isStepManiaChart) {
			return;
		}

		if(scoreTxtTween != null)
			scoreTxtTween.cancel();

		scoreTxt.scale.x = 1.075;
		scoreTxt.scale.y = 1.075;
		scoreTxtTween = FlxTween.tween(scoreTxt.scale, {x: 1, y: 1}, 0.2, {
			onComplete: function(twn:FlxTween) {
				scoreTxtTween = null;
			}
		});
	}

	public function doTimeBump():Void {
		if (!ClientPrefs.data.timeBump)
			return;

		if(timeTxtTween != null)
			timeTxtTween.cancel();

			timeTxt.scale.set(1.5, 1.5);
			timeTxtTween = FlxTween.tween(timeTxt.scale, {x: 1, y: 1}, 0.3, {
				ease: FlxEase.expoOut, // <-- Easing suave
				onComplete: function(twn:FlxTween) {
					timeTxtTween = null;
			}
		});
	}

	public function doVerBump():Void {
		if (versionText == null)
			return;

		if(versionTextTween != null)
			versionTextTween.cancel();

			versionText.scale.set(1.5, 1.5);
			versionTextTween = FlxTween.tween(versionText.scale, {x: 1, y: 1}, 0.3, {
				ease: FlxEase.expoOut, // <-- Easing suave
				onComplete: function(twn:FlxTween) {
					versionTextTween = null;
			}
		});
	}

	public function setSongTime(time:Float)
	{
		if (!Math.isFinite(time) || FlxG.sound.music == null) return;
		previewHolds.clear();
		healthDrain.reset();
		ghostDelay = 0;
		FlxG.sound.music.pause();
		backend.codename.CodenameRuntime.pauseAudio();
		backend.SongAudioPlayback.pause(vocalTracks());

		var masterTime = Math.max(0, Math.min(time - Conductor.offset, Math.max(0, FlxG.sound.music.length - 1)));
		FlxG.sound.music.time = masterTime;
		time = masterTime + Conductor.offset;
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		if (!paused) FlxG.sound.music.play(false, masterTime);

		backend.SongAudioPlayback.sync(vocalTracks(), masterTime, !paused, playbackRate);
		backend.codename.CodenameRuntime.syncAudio(this, masterTime, !paused);
		Conductor.songPosition = time;
		clearCameraPulses();
		lastPulseStep = Conductor.getStep(time - ClientPrefs.data.noteOffset);
		Conductor.bpm = Conductor.getBPMFromSeconds(time - ClientPrefs.data.noteOffset).bpm;
		setOnScripts('curBpm', Conductor.bpm);
		setOnScripts('crochet', Conductor.crochet);
		setOnScripts('stepCrochet', Conductor.stepCrochet);
	}

	public function startNextDialogue() {
		dialogueCount++;
		callOnScripts('onNextDialogue', [dialogueCount]);
		stagesFunc(function(stage:BaseStage) stage.startNextDialogue(dialogueCount));
	}

	public function skipDialogue() {
		callOnScripts('onSkipDialogue', [dialogueCount]);
		stagesFunc(function(stage:BaseStage) stage.onSkipDialogue(dialogueCount));
	}

	function startSong():Void
	{
		startingSong = false;

		@:privateAccess
		FlxG.sound.playMusic(inst._sound, ClientPrefs.data.instrumentalVolume, false);
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		FlxG.sound.music.onComplete = finishSong.bind();
		setSongTime(startOnTime > 0 ? Math.max(Conductor.offset, startOnTime - 500) : Conductor.offset);
		if (startOnTime <= 0) lastPulseStep = null;
		startOnTime = 0;

		if(paused) {
			//trace('Oopsie doopsie! Paused sound');
			FlxG.sound.music.pause();
		backend.codename.CodenameRuntime.pauseAudio();
			backend.SongAudioPlayback.pause(vocalTracks());
		}

		stagesFunc(function(stage:BaseStage) stage.startSong());

		// Song duration in a float, useful for the time left feature
		songLength = FlxG.sound.music.length;
		if (timeBar != null)
			FlxTween.tween(timeBar.scale, {x: 1}, 0.5, {ease: FlxEase.circOut});
		if (versionText != null)
			FlxTween.tween(versionText, {y: 5}, 0.5, {ease: FlxEase.circOut});

		// Después de 5 segundos, cambiar el alpha a 0.6
		if (versionText != null)
		{
			new FlxTimer().start(5.0, function(tmr:FlxTimer)
			{
				if (versionText != null)
					FlxTween.tween(versionText, {alpha: 0.4}, 1.0, {ease: FlxEase.sineInOut});
			});
		}

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence (with Time Left)
		if(autoUpdateRPC) {
			var iconChar:String = (iconP2 != null) ? iconP2.getCharacter() : 'dad';
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconChar, true, songLength);
		}
		#end
		setOnScripts('songLength', songLength);
		callOnScripts('onSongStart');
		emitSongEvent('SONG_START');

		runSongSyncThread();
	}

	private var noteTypes:Array<String> = [];
	private var eventsPushed:Array<String> = [];
	private var totalColumns: Int = 4;

	private function generateSong():Void
	{
		// FlxG.log.add(ChartParser.parse());
		songSpeed = PlayState.SONG.speed;
		songSpeedType = ClientPrefs.getGameplaySetting('scrolltype');
		switch(songSpeedType)
		{
			case "multiplicative":
				songSpeed = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed');
			case "constant":
				songSpeed = ClientPrefs.getGameplaySetting('scrollspeed');
		}

		var songData = SONG;
		Conductor.bpm = Conductor.getBPMFromSeconds(0).bpm;

		curSong = songData.song;

		songAudio = backend.NativeSong.active(songData) ? backend.NativeSong.audio() : backend.SongAudio.resolve(Song.resourceName(songData), {
			mode:backend.SongAudio.modeOf(songData),
			player:boyfriend == null ? null : boyfriend.vocalsFile,
			opponent:dad == null ? null : dad.vocalsFile,
			girlfriend:gf == null ? null : gf.vocalsFile,
			directory:customAudioPath
		});
		if (!backend.NativeSong.active(songData)) songAudio.applyOffsets(songData);
		// Preserve StepMania's explicitly selected audio directory. Its files
		// need not use FNF names, but never fall back into another song or mod.
		if (customAudioPath != null && !songAudio.ready)
		{
			#if sys
			var files = Paths.safeReadDirectory(customAudioPath).filter(file -> file.toLowerCase().endsWith('.ogg'));
			files.sort(Reflect.compare);
			if (files.length > 0) songAudio.instrumental = haxe.io.Path.join([customAudioPath, files[0]]);
			#end
		}
		if (!songAudio.ready) throw songAudio.warnings.join('\n');
		var instrumental = songStreams.load(songAudio.instrumental, 'inst');
		if (instrumental == null) throw 'Cannot decode ' + songAudio.instrumental;
		inst = new FlxSound().loadEmbedded(instrumental);
		if (inst.length <= 0) throw 'The instrumental is empty or cannot be decoded: ' + songAudio.instrumental;
		FlxG.sound.list.add(inst);

		vocals = new VocalTrack(0,songAudio.playerOffset);
		opponentVocals = new VocalTrack(1,songAudio.opponentOffset);
		girlfriendVocals = new VocalTrack(2);
		if (songData.needsVoices != false)
		{
			var paths = songAudio.mode == 'mixed' ? [songAudio.mixed, null, null]
				: [songAudio.player, songAudio.opponent, songAudio.girlfriend];
			var tracks = vocalTracks();
			for (i in 0...tracks.length)
			{
				var sound = songStreams.load(paths[i]);
				if (sound != null) tracks[i].loadEmbedded(sound);
			}
			loadExtraVocals(songAudio.extraPlayer,extraPlayer,ClientPrefs.data.playerVoiceVolume,0);
			loadExtraVocals(songAudio.extraOpponent,extraOpponent,ClientPrefs.data.opponentVoiceVolume,1);
		}
		backend.SongAudioPlayback.setPitch(vocalTracks(), playbackRate);
		vocals.volume = ClientPrefs.data.playerVoiceVolume;
		opponentVocals.volume = ClientPrefs.data.opponentVoiceVolume;
		girlfriendVocals.volume = ClientPrefs.data.backingVoiceVolume;
		for (track in vocalTracks()) FlxG.sound.list.add(track);

		notes = new FlxTypedGroup<Note>();
		noteGroup.add(notes);

		var eventsChart:SwagSong = null;
		try
		{
			if (!backend.NativeSong.active(SONG)) eventsChart = Song.getChart('events', Paths.formatToSongPath(Song.resourceName(SONG)));
			if (eventsChart != null)
			{
				Conductor.mapBPMChanges(SONG, eventsChart.events);
				Conductor.bpm = Conductor.getBPMFromSeconds(0).bpm;
			}
		}
		catch (error:Dynamic)
		{
			FlxG.log.warn('External events for $songName: $error');
		}
		if (eventsChart != null) queueChartEvents(eventsChart.events);

		var oldNote:Note = null;
		var sectionsData:Array<SwagSection> = PlayState.SONG.notes;
		var ghostNotesCaught:Int = 0;
		var generatedNoteHeads:Map<String, Note> = [];
		hasIndependentGFNotes=false;
		backend.codename.CodenameRuntime.loadAudio(this);

		function noteHeadKey(strumTime:Float, noteColumn:Int, mustPress:Bool, noteType:String):String
		{
			return Std.string(strumTime) + '|' + noteColumn + '|' + (mustPress ? '1' : '0') + '|' + (noteType == null ? '' : noteType);
		}

		for (section in sectionsData)
		{
			for (i in 0...section.sectionNotes.length)
			{
				final songNotes: Array<Dynamic> = section.sectionNotes[i];
				var spawnTime: Float = songNotes[0];
				var noteColumn: Int = Std.int(songNotes[1] % totalColumns);
				var holdLength: Float = songNotes[2];
				var noteType: String = !Std.isOfType(songNotes[3], String) ? Note.defaultNoteTypes[songNotes[3]] : songNotes[3];
				if (Math.isNaN(holdLength))
					holdLength = 0.0;

                var independentGF:Bool=totalColumns==4 && backend.ChartNoteLane.isGf(Std.int(songNotes[1]));
                var nativeLine:Int=backend.codename.CodenameCompat.active && songNotes.length>4 ? Std.int(songNotes[4]) : backend.codename.CodenameRuntime.lines.length>0 ? backend.ChartStrumlines.lineForColumn(Std.int(songNotes[1])) : -1;
                if(nativeLine>=0 && !backend.codename.CodenameCompat.active && noteType=='GF Sing') nativeLine=2;
                if(nativeLine>=0) {var cfg=backend.codename.CodenameRuntime.getLine(nativeLine);independentGF=cfg!=null && cfg.role==2 && !backend.codename.CodenameRuntime.isPlayerLine(nativeLine,false);}
                var gottaHitNote:Bool=!independentGF && songNotes[1]<totalColumns;
                var mustPress:Bool=independentGF ? false : playOpponent ? !gottaHitNote : gottaHitNote;
                if(nativeLine>=0) mustPress=backend.codename.CodenameRuntime.isPlayerLine(nativeLine,mustPress);
                hasIndependentGFNotes=hasIndependentGFNotes || independentGF;
                var noteKey:String=noteHeadKey(spawnTime,noteColumn,mustPress,noteType)+'|'+(independentGF ? 'GF' : 'MAIN')+'|'+nativeLine;
				var evilNote:Note = generatedNoteHeads.get(noteKey);
				if (evilNote != null)
				{
					if (evilNote.tail.length > 0)
						for (tail in evilNote.tail)
						{
							tail.destroy();
							unspawnNotes.remove(tail);
						}
					evilNote.destroy();
					unspawnNotes.remove(evilNote);
					generatedNoteHeads.remove(noteKey);
					ghostNotesCaught++;
				}

				var swagNote:Note = new Note(spawnTime, noteColumn, oldNote);
				var isAlt: Bool = section.altAnim && !gottaHitNote;
				swagNote.gfLane=independentGF;swagNote.codenameLine=nativeLine;
				swagNote.gfNote=independentGF || (section.gfSection && gottaHitNote==section.mustHitSection);
				swagNote.animSuffix = isAlt ? "-alt" : "";

				// Opponent Mode: Invierte quien debe tocar la nota
				swagNote.mustPress = mustPress;
				swagNote.isOpponentMode = playOpponent; // Marcar si está en Opponent Mode

				swagNote.sustainLength = holdLength;
				swagNote.noteType = noteType;

				swagNote.scrollFactor.set();
				unspawnNotes.push(swagNote);
				generatedNoteHeads.set(noteKey, swagNote);

				var startStep = Conductor.getStep(spawnTime);
				final roundSus:Int = Math.round(Conductor.getStep(spawnTime + swagNote.sustainLength) - startStep);
				if(roundSus > 0)
				{
					for (susNote in 0...roundSus)
					{
						oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

						var sustainTime = Conductor.beatToSeconds((startStep + susNote) / 4);
						var curStepCrochet = susNote > 0
							? sustainTime - Conductor.beatToSeconds((startStep + susNote - 1) / 4)
							: Conductor.getCrotchetAtTime(spawnTime) / 4;
						var sustainNote:Note = new Note(sustainTime, noteColumn, oldNote, true);
						sustainNote.isSustainEnd = (susNote == roundSus - 1);
						sustainNote.animSuffix = swagNote.animSuffix;
						sustainNote.mustPress = swagNote.mustPress;
						sustainNote.gfNote=swagNote.gfNote;sustainNote.gfLane=swagNote.gfLane;sustainNote.codenameLine=swagNote.codenameLine;
						sustainNote.noteType = swagNote.noteType;
						sustainNote.isOpponentMode = swagNote.isOpponentMode;
						sustainNote.scrollFactor.set();
						sustainNote.parent = swagNote;
						unspawnNotes.push(sustainNote);
						swagNote.tail.push(sustainNote);

						sustainNote.correctionOffset = swagNote.height / 2;
						if(!PlayState.isPixelStage)
						{
							if(oldNote.isSustainNote)
							{
								oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
								oldNote.scale.y /= playbackRate;
								oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
							}

							if(ClientPrefs.data.downScroll)
								sustainNote.correctionOffset = 0;
						}
						else if(oldNote.isSustainNote)
						{
							oldNote.scale.y /= playbackRate;
							oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
						}

						sustainNote.x += getGameplaySafeX();
						if (sustainNote.mustPress) sustainNote.x += getGameplaySafeWidth() / 2; // general offset
						else if(ClientPrefs.data.middleScroll)
						{
							sustainNote.x += 310;
							if(noteColumn > 1) //Up and Right
								sustainNote.x += getGameplaySafeWidth() / 2 + 25;
						}
					}
				}

				if (swagNote.mustPress)
				{
					swagNote.x += getGameplaySafeX();
					swagNote.x += getGameplaySafeWidth() / 2; // general offset
				}
				else
				{
					swagNote.x += getGameplaySafeX();
					if(ClientPrefs.data.middleScroll)
					{
						swagNote.x += 310;
						if(noteColumn > 1) //Up and Right
						{
							swagNote.x += getGameplaySafeWidth() / 2 + 25;
						}
					}
				}
				if(!noteTypes.contains(swagNote.noteType))
					noteTypes.push(swagNote.noteType);

				oldNote = swagNote;
			}
		}
		trace('["${SONG.song.toUpperCase()}" CHART INFO]: Ghost Notes Cleared: $ghostNotesCaught');
		queueChartEvents(songData.events);

		unspawnNotes.sort(sortByTime);

		generatedMusic = true;

		totalNotes = 0;
		for (note in unspawnNotes)
		{
			if (!note.isSustainNote && note.mustPress)
				totalNotes++;
		}
	}

	// called only once per different event (Used for precaching)
	function eventPushed(event:EventNote) {
		eventPushedUnique(event);
		if(eventsPushed.contains(event.event)) {
			return;
		}

		stagesFunc(function(stage:BaseStage) stage.eventPushed(event));
		eventsPushed.push(event.event);
	}

	// called by every event with the same name
	function eventPushedUnique(event:EventNote) {
		switch(event.event) {
			case "Change Character":
				var charType:Int = 0;
				switch(event.value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						var val1:Int = Std.parseInt(event.value1);
						if(Math.isNaN(val1)) val1 = 0;
						charType = val1;
				}

				var newCharacter:String = event.value2;
				if (newCharacter.trim() != '') addCharacterToList(newCharacter, charType);

			case 'Play Sound':
				if (event.value1.trim() != '') Paths.sound(event.value1); //Precache sound
		}
		stagesFunc(function(stage:BaseStage) stage.eventPushedUnique(event));
	}

	function eventEarlyTrigger(event:EventNote):Float {
		var returnedValue:Dynamic = callOnScripts('eventEarlyTrigger', [event.event, event.value1, event.value2, event.strumTime], true);
		if (serein.chart.ChartEvents.validTime(returnedValue) && returnedValue != 0 && Math.isFinite(event.strumTime - returnedValue)) {
			return returnedValue;
		}

		switch(event.event) {
			case 'Kill Henchmen': //Better timing so that the kill sound matches the beat intended
				return 280; //Plays 280ms before the actual position
		}
		return 0;
	}

	public static function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);

	function queueChartEvents(rows:Array<Dynamic>):Void
	{
		if (rows == null) return;
		for (row in rows)
		{
			if (row == null || row[1] == null) continue;
			for (i in 0...row[1].length)
			{
				// A missing mod asset must not truncate the remainder of events.json.
				try { makeEvent(row, i); }
				catch (error:Dynamic) { FlxG.log.warn('Event at ${row[0]} ms (index $i): $error'); }
			}
		}
	}

	function makeEvent(event:Array<Dynamic>, i:Int)
	{
		var fields:Array<Dynamic> = event[1][i];
		if (fields == null || !Std.isOfType(fields[0], String) || !serein.chart.ChartEvents.validTime(event[0])) return;
		var subEvent:EventNote = {
			strumTime: event[0] + ClientPrefs.data.noteOffset,
			event: fields[0],
			value1: serein.chart.ChartEvents.text(fields[1]),
			value2: serein.chart.ChartEvents.text(fields[2])
		};
		if(subEvent.event=='V-Slice Zoom Camera' || subEvent.event=='Zoom Camera')vsliceAuthoredZoom=true;
		if (subEvent.event == 'V-Slice Custom Event') try {
			var timing = VSliceEventPayload.custom(Json.parse(subEvent.value2));
			if (timing != null && Math.isFinite(subEvent.strumTime + timing.offset)) subEvent.strumTime += timing.offset;
		} catch (_:Dynamic) {}
		eventNotes.push(subEvent);
		eventPushed(subEvent);
		callOnScripts('onEventPushed', [subEvent.event, subEvent.value1 != null ? subEvent.value1 : '', subEvent.value2 != null ? subEvent.value2 : '', subEvent.strumTime]);
	}

	public var skipArrowStartTween:Bool = false; //for lua
	private function generateStaticArrows(player:Int):Void
	{
		// Para charts de StepMania, centrar strums del jugador y ocultar del oponente
		var strumLineX:Float = ClientPrefs.data.middleScroll ? STRUM_X_MIDDLESCROLL : STRUM_X;
		var strumLineY:Float = getGameplaySafeY() + (ClientPrefs.data.downScroll ? (getGameplaySafeHeight() - 150) : 50);

		// En StepMania, siempre centrar los strums del jugador
		if (isStepManiaChart) {
			strumLineX = STRUM_X_MIDDLESCROLL;
		}

		for (i in 0...4)
		{
			// FlxG.log.add(i);
			// Determinar si esta strum es del jugador considerando opponent mode
			var isPlayerStrum:Bool = playOpponent ? (player == 0) : (player == 1);

			var targetAlpha:Float = 1;
			if (!isPlayerStrum) // Es una strum del oponente (no controlada por el jugador)
			{
				// En StepMania, ocultar completamente las strums del oponente
				if (isStepManiaChart) {
					targetAlpha = 0;
				}
				else if(!ClientPrefs.data.opponentStrums) targetAlpha = 0;
				else if(ClientPrefs.data.middleScroll) targetAlpha = 0.35;
			}

			var babyArrow:StrumNote = new StrumNote(strumLineX, strumLineY, i, player);
			babyArrow.downScroll = ClientPrefs.data.downScroll;
			if (!isStoryMode && !skipArrowStartTween)
			{
				//babyArrow.y -= 10;
				babyArrow.alpha = 0;
				FlxTween.tween(babyArrow, {/*y: babyArrow.y + 10,*/ alpha: targetAlpha}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
			}
			else babyArrow.alpha = targetAlpha;

			// Opponent Mode: Invertir las strums
			// player=1 normalmente va a playerStrums (boyfriend), pero en modo opponent debe ir a opponentStrums (porque ahora boyfriend es IA)
			// player=0 normalmente va a opponentStrums (dad), pero en modo opponent debe ir a playerStrums (porque ahora dad es el jugador)
			// (Ya calculado arriba: isPlayerStrum)

			if (isPlayerStrum)
				playerStrums.add(babyArrow);
			else
			{
				// En StepMania, no ajustar posición de strums del oponente (ya están ocultas)
				if(!isStepManiaChart && ClientPrefs.data.middleScroll)
				{
					babyArrow.x += 310;
					if(i > 1) { //Up and Right
						babyArrow.x += getGameplaySafeWidth() / 2 + 25;
					}
				}
				opponentStrums.add(babyArrow);
			}

			strumLineNotes.add(babyArrow);

			// Usar el player correcto para calcular la posición considerando opponent mode
			// En opponent mode, el player visual es el inverso del original
			var visualPlayer:Int = isPlayerStrum ? 1 : 0;
			babyArrow.playerPosition(visualPlayer);
			#if mobile
			if (isPlayerStrum && ClientPrefs.data.mobileReceptorAlign)
				babyArrow.x = getMobileAlignedReceptorX(i, babyArrow.width);
			#end
		}
	}

	#if HSCRIPT_ALLOWED
	var acceptedPause:FlxSubState;
	#end
	override function openSubState(SubState:FlxSubState)
	{
		#if HSCRIPT_ALLOWED
		if (acceptedPause != null && acceptedPause == SubState) acceptedPause = null;
		else if (!backend.codename.CodenameScripting.allowSubstate(this,SubState,true)) return;
		#end
		#if android
		clearTouchQueues();
		#end
		#if VIDEOS_ALLOWED
		if (videoCutscene != null) videoCutscene.pause();
		#end
		stagesFunc(function(stage:BaseStage) stage.openSubState(SubState));
		if (paused)
		{
			if (FlxG.sound.music != null)
			{
				FlxG.sound.music.pause();
		backend.codename.CodenameRuntime.pauseAudio();
				backend.SongAudioPlayback.pause(vocalTracks());
			}
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = false);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = false);
		}

		super.openSubState(SubState);
	}

	public var canResync:Bool = true;
	override function closeSubState()
	{
		#if HSCRIPT_ALLOWED
		if (!backend.codename.CodenameScripting.allowSubstate(this,subState,false)) return;
		#end
		super.closeSubState();

		#if VIDEOS_ALLOWED
		if (videoCutscene != null && !resumingWithCountdown) videoCutscene.resume();
		#end
		stagesFunc(function(stage:BaseStage) stage.closeSubState());
		if (paused)
		{
			if (ClientPrefs.data.pauseCountdown && videoCutscene == null && !inCutscene)
			{
				resumingWithCountdown = true;
			}

			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = true);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = true);

			if (resumingWithCountdown)
			{
				resumeWithCountdown();
				return;
			}

			if (FlxG.sound.music != null && !startingSong && canResync)
			{
				resyncVocals();
			}

			paused = false;

			// Reanudar todos los videos de Lua
			#if LUA_ALLOWED
			psychlua.LuaVideo.resumeAll();
			#end

			callOnScripts('onResume');

			emitSongResume();
			resetRPC(startTimer != null && startTimer.finished);
			runSongSyncThread();
		}
	}

	override public function onFocus():Void
	{
		super.onFocus();
		if (!paused && health > 0)
		{
			resetRPC(Conductor.songPosition > 0.0);
		}
		syncSuspended = false;
		runSongSyncThread();
	}

	override public function onFocusLost():Void
	{
		super.onFocusLost();
		#if android
		clearTouchQueues();
		#end
		#if DISCORD_ALLOWED
		if (!paused && health > 0 && autoUpdateRPC)
		{
			var iconChar:String = (iconP2 != null) ? iconP2.getCharacter() : 'dad';
			DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconChar);
		}
		#end
		syncSuspended = true;
	}

	// Updating Discord Rich Presence.
	public var autoUpdateRPC:Bool = true; //performance setting for custom RPC things
	function resetRPC(?showTime:Bool = false)
	{
		#if DISCORD_ALLOWED
		if(!autoUpdateRPC) return;

		var iconChar:String = (iconP2 != null) ? iconP2.getCharacter() : 'dad';
		if (showTime)
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconChar, true, songLength - (Conductor.songPosition - Conductor.offset) - ClientPrefs.data.noteOffset);
		else
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconChar);
		#end
	}

	function resyncVocals():Void
	{
		if(finishTimer != null) return;

		trace('resynced vocals at ' + (Math.floor(Conductor.songPosition / 10) / 100) + 's');

		FlxG.sound.music.play();
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

		backend.SongAudioPlayback.sync(vocalTracks(), FlxG.sound.music.time, true, playbackRate);
			backend.codename.CodenameRuntime.syncAudio(this,FlxG.sound.music.time,true);
	}

	function lerpColor(color1:Int, color2:Int, t:Float):Int {
		var a1 = (color1 >> 24) & 0xFF;
		var r1 = (color1 >> 16) & 0xFF;
		var g1 = (color1 >> 8) & 0xFF;
		var b1 = color1 & 0xFF;

		var a2 = (color2 >> 24) & 0xFF;
		var r2 = (color2 >> 16) & 0xFF;
		var g2 = (color2 >> 8) & 0xFF;
		var b2 = color2 & 0xFF;

		var a = Std.int(a1 + (a2 - a1) * t);
		var r = Std.int(r1 + (r2 - r1) * t);
		var g = Std.int(g1 + (g2 - g1) * t);
		var b = Std.int(b1 + (b2 - b1) * t);

		return (a << 24) | (r << 16) | (g << 8) | b;
	}

	// ← NUEVAS FUNCIONES DE OPTIMIZACIÓN
	public var paused:Bool = false;
	public var resumingWithCountdown:Bool = false;
	public var canReset:Bool = true;
	var startedCountdown:Bool = false;
	var canPause:Bool = true;
	var freezeCamera:Bool = false;
	var allowDebugKeys:Bool = true;

	override public function update(elapsed:Float)
	{
		if(!inCutscene && !paused && !freezeCamera) {
			FlxG.camera.followLerp = vsliceSnap ? 1 : 0.04 * cameraSpeed * playbackRate;
			var idleAnim:Bool = (boyfriend.getAnimationName().startsWith('idle') || boyfriend.getAnimationName().startsWith('danceLeft') || boyfriend.getAnimationName().startsWith('danceRight'));
			if(!startingSong && !endingSong && idleAnim) {
				boyfriendIdleTime += elapsed;
				if(boyfriendIdleTime >= 0.15) { // Kind of a mercy thing for making the achievement easier to get as it's apparently frustrating to some playerss
					boyfriendIdled = true;
				}
			} else {
				boyfriendIdleTime = 0;
			}
		}
		else FlxG.camera.followLerp = 0;
		updateProfiling();
		#if mobile
		if (!paused && !inCutscene && startedCountdown && !endingSong && !isDead && !transitioning && subState == null) {
			if (extraInput.dodge > 0) callOnScripts('onExtraAction', ['dodge', extraInput.dodge]);
			if (extraInput.attack > 0 && !paused && subState == null) callOnScripts('onExtraAction', ['attack', extraInput.attack]);
			if ((extraInput.released & 1) != 0) callOnScripts('onExtraActionReleased', ['dodge']);
			if ((extraInput.released & 2) != 0) callOnScripts('onExtraActionReleased', ['attack']);
		}
		#end
		callOnScripts('onUpdate', [elapsed]);
		if (!paused) emitSongEvent('UPDATE',elapsed);

		super.update(elapsed);
		updateGameplayPerformanceTracker(elapsed);

		#if VIDEOS_ALLOWED
		setVideoCutsceneRate(paused ? 0 : playbackRate);
		#end

		setOnScripts('curDecStep', curDecStep);
		setOnScripts('curDecBeat', curDecBeat);
		#if SEREIN_3D
		if (scene3D != null && !paused) scene3D.update(curDecBeat, Conductor.songPosition);
		#end

		if(botplayTxt != null && botplayTxt.visible) {
			botplaySine += 180 * elapsed;
			botplayTxt.alpha = 1 - Math.sin((Math.PI * botplaySine) / 180);
		}

		if (stagePreviewMode && (controls.PAUSE || controls.BACK #if android || FlxG.android.justReleased.BACK #end)) {openChartEditor();return;}
		// Enter and Space are held to skip an intro. Escape pauses it without skipping.
		var pauseKey = startedCountdown && controls.PAUSE;
		#if FLX_KEYBOARD
		if (!startedCountdown && FlxG.keys.justPressed.ESCAPE) pauseKey = true;
		#end
		#if android
		if (FlxG.android.justReleased.BACK) pauseKey = true;
		#end
		if (pauseKey) requestGameplayPause();

		if(!endingSong && !inCutscene && allowDebugKeys)
		{
			if (controls.justPressed('debug_1'))
				openChartEditor();
			else if (controls.justPressed('debug_2'))
				openCharacterEditor();
		}

		if (healthBar.bounds.max != null && health > healthBar.bounds.max)
		{
			if (!ClientPrefs.data.smoothHPBug)
			{
				health = healthBar.bounds.max;
			}
			else if (shouldRelaxOverflowHealth())
			{
				var springBack:Float = Math.min(1, elapsed * 3.6);
				health = FlxMath.lerp(health, healthBar.bounds.max, springBack);
				if (health - healthBar.bounds.max < 0.001)
					health = healthBar.bounds.max;
			}
		}

		updateIconsScale(elapsed);
		updateIconsPosition();

		if (startedCountdown && !paused)
		{
			Conductor.songPosition += elapsed * 1000 * playbackRate;
			if (!startingSong && FlxG.sound.music != null && Conductor.songPosition >= Conductor.offset)
			{
				Conductor.songPosition = FlxMath.lerp(FlxG.sound.music.time + Conductor.offset, Conductor.songPosition, Math.exp(-elapsed * 5));
				Conductor.songPosition = serein.timing.SongClock.correctDiscontinuity(
					Conductor.songPosition, FlxG.sound.music.time + Conductor.offset, playbackRate);
			}
		}

		initGameplayRuntimeBridgeIfNeeded();
		if (gameplayRuntimeBridge != null)
			gameplayRuntimeBridge.sync(curStep, curBeat, curSection, songSpeed, Conductor.bpm, health, capitalizeFirst(lastJudName), combo);

		#if MODCHARTS_NOTITG_ALLOWED
		syncModchartDebugOverlay(elapsed);
		#end

		if (judgementCounter != null)
		{
			judgementCounter.updateCounter(ratingsData, songMisses, combo, maxCombo);
		}
		if (startingSong)
		{
			if (startedCountdown && Conductor.songPosition >= Conductor.offset)
				startSong();
			else if(!startedCountdown)
				Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		}
		else if (!paused && updateTime)
		{
			if (breakTimerHud != null && playerStrums != null && playerStrums.length > 0)
				breakTimerHud.updateDisplay(Conductor.songPosition, startingSong, playerStrums, ClientPrefs.data.downScroll, getRenderedStrumCenterX,
					getRenderedStrumTopY);

			var curTime:Float = Math.max(0, Conductor.songPosition - Conductor.offset - ClientPrefs.data.noteOffset);
			songPercent = songLength > 0 ? Math.min(1, curTime / songLength) : 0;
			var songCalc:Float = (songLength - curTime);
			if(ClientPrefs.data.timeBarType == 'Time Elapsed') songCalc = curTime;

			var secondsTotal:Int = Math.floor(songCalc / 1000);
			if(secondsTotal < 0) secondsTotal = 0;

			if(ClientPrefs.data.timeBarType != 'Song Name')
				timeTxt.text = FlxStringUtil.formatTime(secondsTotal, false);

			// --- INICIO: Lógica de cuenta regresiva al final ---
			if (ClientPrefs.data.showEndCountdown)
			{
				var countdownSeconds = ClientPrefs.data.endCountdownSeconds;
				var timeLeft = Math.floor((songLength - curTime) / 1000);
				if (timeLeft <= countdownSeconds && timeLeft > 0)
				{
					if (endCountdownText == null)
					{
						endCountdownText = new FlxText(0, 0, 0, "", 40);
						endCountdownText.setFormat(Paths.font("vcr.ttf"), 40, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
						endCountdownText.cameras = [camOther];
						endCountdownText.scrollFactor.set();
						endCountdownText.alpha = 1;
						endCountdownText.borderSize = 3;
						endCountdownText.x = getGameplaySafeX() + getGameplaySafeWidth() / 2 - endCountdownText.width / 2;
						endCountdownText.y = getGameplaySafeY() + getGameplaySafeHeight() / 2 - 150;

						add(endCountdownText);
					}

					endCountdownText.text = Std.string(timeLeft);

					// Animación tipo "bump" cada segundo
					if (lastEndCountdown != timeLeft)
					{
						endCountdownText.scale.set(2, 2);
						FlxTween.tween(endCountdownText.scale, {x: 1, y: 1}, 0.25, {ease: FlxEase.circOut});
						lastEndCountdown = timeLeft;
					}
				}
				else if (endCountdownText != null)
				{
					endCountdownText.destroy();
					endCountdownText = null;
				}
			}
		}

		// TPS/NPS System Update
		{
			nps = recentHits.sample(Timer.stamp());
			if (nps > maxNPS)
				maxNPS = nps;

			setOnScripts('nps', nps);
			setOnScripts('maxNPS', maxNPS);

			if (npsCheck != nps)
			{
				npsCheck = nps;
				updateScoreText();
			}
		}


		advanceCameraPulses(elapsed);

		#if debug
		FlxG.watch.addQuick("secShit", curSection);
		FlxG.watch.addQuick("beatShit", curBeat);
		FlxG.watch.addQuick("stepShit", curStep);
		#end

		// RESET = Quick Game Over Screen
		if (!ClientPrefs.data.noReset && controls.RESET && canReset && !inCutscene && startedCountdown && !endingSong)
		{
			health = 0;
			trace("RESET = True");
		}
		doDeathCheck();

		var songPosition = Conductor.songPosition;
		var playerVisual = playerVelocity == null ? songPosition : playerVelocity.visualTime(songPosition);
		var opponentVisual = opponentVelocity == null ? songPosition : opponentVelocity.visualTime(songPosition);
		if (unspawnNotes[0] != null)
		{
			var time:Float = spawnTime * playbackRate;
			var slowest = Math.min(songSpeed,Math.min(lineSpeed(0),lineSpeed(1)));
			if(slowest < 1) time /= slowest;
			if(unspawnNotes[0].multSpeed < 1) time /= unspawnNotes[0].multSpeed;

			var furthestPosition = Math.max(songPosition, Math.max(playerVisual, opponentVisual));
			var horizon = noteRenderDistance.spawnHorizon(time) + (furthestPosition - songPosition);
			var nextNote = 0;
			while (nextNote < unspawnNotes.length)
			{
				var dunceNote:Note = unspawnNotes[nextNote];
				if (dunceNote.strumTime - songPosition > horizon) break;
				var visualPosition = dunceNote.gfLane ? songPosition : dunceNote.mustPress ? playerVisual : opponentVisual;
				var timeUntilNote = dunceNote.strumTime - Math.max(songPosition, visualPosition);
				if (timeUntilNote >= time)
				{
					var range = noteRenderDistance.forNote(dunceNote.mustPress, dunceNote.gfLane);
					if (range == null || timeUntilNote > range)
					{
						nextNote++;
						continue;
					}
				}
				updateNoteRenderDistance(dunceNote, visualPosition);
				notes.insert(0, dunceNote);
				dunceNote.spawned = true;

				callOnLuas('onSpawnNote', [notes.members.indexOf(dunceNote), dunceNote.noteData, dunceNote.noteType, dunceNote.isSustainNote, dunceNote.strumTime]);
				callOnHScript('onSpawnNote', [dunceNote]);

				var index:Int = unspawnNotes.indexOf(dunceNote);
				if (index >= 0) unspawnNotes.splice(index, 1);
			}
		}

		#if android
		if (generatedMusic && acceptsTaps()) taps.flush(Timer.stamp(),replayTap); else taps.clear();
		#end
		if (generatedMusic)
		{
			if(!inCutscene)
			{
				if(!cpuControlled)
				{
					keysCheck();
					if (isSlice() && !paused && startedCountdown && !endingSong) {
						var oldScore = songScore;
						songScore += previewHolds.advance(Conductor.songPosition,inputHoldStates,playbackRate);
						health += previewHolds.health * healthGain;
						if (previewHolds.breaks > 0) {
							comboBreaks += previewHolds.breaks;
							combo = 0;
							setNoteVocalVolume(null,0);
						}
						if (oldScore != songScore) updateScore(false,false);
						if (ghostDelay > 0 && !Lambda.exists(notes.members, n -> n != null && n.mustPress && !n.wasGoodHit && !n.tooLate)) ghostDelay -= elapsed;
					}
					opponentDance(); // El oponente (IA) también debe hacer idle
				}
				else
					playerDance();

				if(notes.length > 0)
				{
					if(startedCountdown)
					{
						var fakeCrochet:Float = (60 / SONG.bpm) * 1000;
						var i:Int = 0;
						while(i < notes.length)
						{
							var daNote:Note = notes.members[i];
							if(daNote == null)
							{
								i++;
								continue;
							}

							var strumGroup:FlxTypedGroup<StrumNote> = playerStrums;
							if(!daNote.mustPress) strumGroup = opponentStrums;

                            var strum:StrumNote=daNote.gfLane ? backend.GFStrumline.receptor(this,daNote) : backend.codename.CodenameRuntime.receptor(this,daNote);
                            if(strum==null) {if(daNote.gfLane && daNote.strumTime<=Conductor.songPosition) gfNoteHit(daNote);if(daNote.exists)i++;continue;}
                            if(daNote.codenameLine>=0) daNote.multSpeed=backend.codename.CodenameRuntime.scrollRatio(this,daNote);
                            var visualPosition = daNote.gfLane ? songPosition : daNote.mustPress ? playerVisual : opponentVisual;
                            var scroll = daNote.gfLane ? songSpeed : lineSpeed(daNote.mustPress ? 0 : 1);
                            daNote.applyLineScale(scroll/songSpeed);
                            daNote.followStrumNote(strum,fakeCrochet,scroll/playbackRate,visualPosition);
							updateNoteRenderDistance(daNote, visualPosition);
                            if(daNote.gfLane) {
                                if(daNote.strumTime<=Conductor.songPosition) gfNoteHit(daNote);
                                if(daNote.exists)i++;
                                continue;
                            }

							if(daNote.mustPress)
							{
								if(cpuControlled && !daNote.blockHit && daNote.canBeHit && (daNote.isSustainNote || daNote.strumTime <= Conductor.songPosition))
									goodNoteHit(daNote);
							}
							else if (!daNote.hitByOpponent && !daNote.ignoreNote && daNote.strumTime <= Conductor.songPosition)
							{
								// Notas del oponente - se tocan automáticamente cuando llega el tiempo
								opponentNoteHit(daNote);
							}

							if(daNote.isSustainNote && strum.sustainReduce) daNote.clipToStrumNote(strum);							// Kill extremely late notes and cause misses
							if (Conductor.songPosition - daNote.strumTime > noteKillOffset)
							{
								// No Drop Penalty: Solo causa miss en sustains si la opción está desactivada
								var shouldMiss:Bool = daNote.mustPress && !cpuControlled && !daNote.ignoreNote && !endingSong && (daNote.tooLate || !daNote.wasGoodHit);

								// Si noDropPenalty está activo, no penalizar sustains soltadas
								if (shouldMiss && daNote.isSustainNote && noDropPenalty)
									shouldMiss = false;

								if (shouldMiss)
									noteMiss(daNote);

								daNote.active = daNote.visible = false;
								invalidateNote(daNote);
							}
							if(daNote.exists) i++;
						}
					}
					else
					{
						notes.forEachAlive(function(daNote:Note)
						{
							daNote.canBeHit = false;
							daNote.wasGoodHit = false;
						});
					}
				}
			}

			checkEventNote();
			if (!paused && !inCutscene) {
				if (!freezeCamera) updateVSliceTransitions(Conductor.songPosition);
				for (sprite in stageOpacity.keys()) updateStageOpacity(sprite, Conductor.songPosition);
			}
			// Chart events at this timestamp select the bopping mode BEFORE the pulse.
			updateCameraBeatPulse();
		}

		#if debug
		if(!endingSong && !startingSong) {
			if (FlxG.keys.justPressed.ONE) {
				KillNotes();
				FlxG.sound.music.onComplete();
			}
			if(FlxG.keys.justPressed.TWO) { //Go 10 seconds into the future :O
				setSongTime(Conductor.songPosition + 10000);
				clearNotesBefore(Conductor.songPosition);
			}
		}
		#end

		// Taken from Psych Engine 0.4.2
		if (ClientPrefs.data.iconBounceType == 'Old')
		{
			iconP1.setGraphicSize(Std.int(FlxMath.lerp(150 * iconP1.baseSize, iconP1.width, CoolUtil.boundTo(1 - (elapsed * 30), 0, 1))));
			iconP2.setGraphicSize(Std.int(FlxMath.lerp(150 * iconP2.baseSize, iconP2.width, CoolUtil.boundTo(1 - (elapsed * 30), 0, 1))));
			iconGF.setGraphicSize(Std.int(FlxMath.lerp(150, iconGF.width, CoolUtil.boundTo(1 - (elapsed * 30), 0, 1))));

			iconP1.updateHitbox();
			iconP2.updateHitbox();
			iconGF.updateHitbox();
		}

		setOnScripts('botPlay', cpuControlled);
		callOnScripts('onUpdatePost', [elapsed]);
	}

	// Health icon updaters
	public dynamic function updateIconsScale(elapsed:Float)
	{
		if (ClientPrefs.data.iconBounceType == 'NF')
		{
			// Taken from NovaFlare Engine
			var mult:Float = FlxMath.lerp(iconP1.baseSize, iconP1.scale.x, FlxMath.bound((1 - (elapsed * 9 * playbackRate)) / 1.1, 0, 1));
			iconP1.scale.set(mult, mult);
			iconP1.updateHitbox();

			var mult:Float = FlxMath.lerp(iconP2.baseSize, iconP2.scale.x, FlxMath.bound((1 - (elapsed * 9 * playbackRate)) / 1.1, 0, 1));
			iconP2.scale.set(mult, mult);
			iconP2.updateHitbox();

			var mult:Float = FlxMath.lerp(1, iconGF.scale.x, FlxMath.bound((1 - (elapsed * 9 * playbackRate)) / 1.1, 0, 1));
			iconGF.scale.set(mult, mult);
			iconGF.updateHitbox();
		}

		if (ClientPrefs.data.iconBounceType == 'Default' || ClientPrefs.data.iconBounceType == 'D&B')
		{
			if (iconP1 != null)
			{
				var mult:Float = FlxMath.lerp(iconP1.baseSize, iconP1.scale.x, Math.exp(-elapsed * 9 * playbackRate));
				iconP1.scale.set(mult, mult);
				iconP1.updateHitbox();
			}

			if (iconP2 != null)
			{
				var mult:Float = FlxMath.lerp(iconP2.baseSize, iconP2.scale.x, Math.exp(-elapsed * 9 * playbackRate));
				iconP2.scale.set(mult, mult);
				iconP2.updateHitbox();
			}

			if (iconGF != null && iconGF.visible) {
				var mult:Float = FlxMath.lerp(1, iconGF.scale.x, Math.exp(-elapsed * 9 * playbackRate));
				iconGF.scale.set(mult, mult);
				iconGF.updateHitbox();
			}
		}
	}

	public dynamic function updateIconsPosition()
	{
		var iconOffset:Int = 26;
		var isGFSinging:Bool = (SONG.notes[curSection] != null && SONG.notes[curSection].gfSection);

		if (iconP1 != null) iconP1.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
		if (iconP2 != null) iconP2.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - iconOffset * 2;

		if (iconGF != null && iconGF.visible) {
			if (gfIconSwapOnSing && isGFSinging) {
				if (gfIconSide == 'bf') {
					iconGF.x = healthBar.barCenter + (150 * iconGF.scale.x - 150) / 2 - iconOffset;
					iconP1.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - iconOffset + 75;
				} else if (gfIconSide == 'dad') {
					iconGF.x = healthBar.barCenter - (150 * iconGF.scale.x) / 2 - iconOffset * 2;
					iconP2.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - iconOffset * 2 - 75;
				}
			} else {
				if (gfIconSide == 'bf') {
					iconGF.x = healthBar.barCenter + (150 * iconGF.scale.x - 150) / 2 - iconOffset + 75;
				} else if (gfIconSide == 'dad') {
					iconGF.x = healthBar.barCenter - (150 * iconGF.scale.x) / 2 - iconOffset * 2 - 75;
				}
			}
		}
	}

	var iconsAnimations:Bool = true;
	function set_health(value:Float):Float // You can alter how icon animations work here
	{
		value = FlxMath.roundDecimal(value, 5); //Fix Float imprecision
		if(!iconsAnimations || healthBar == null || !healthBar.enabled || healthBar.valueFunction == null)
		{
			health = value;
			return health;
		}

		// update health bar
		health = value;
		var newPercent:Null<Float> = FlxMath.remapToRange(FlxMath.bound(healthBar.valueFunction(), healthBar.bounds.min, healthBar.bounds.max), healthBar.bounds.min, healthBar.bounds.max, 0, 100);
		healthBar.percent = (newPercent != null ? newPercent : 0);

		updateIconAnimations();
		return health;
	}

	public function gradientTimebar(?dadColor:FlxColor = null, ?bfColor:FlxColor = null) {
		if (timeBar == null)
			return;

		if (dadColor == null && dad != null)
			dadColor = FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]);

		if (bfColor == null && boyfriend != null)
			bfColor = FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]);

		if (bfColor != null && dadColor != null) {
			if (timeBar.leftBar != null)
			{
				timeBar.leftBar.pixels.fillRect(new Rectangle(0, 0, timeBar.leftBar.width, timeBar.leftBar.height), 0);

				FlxGradient.overlayGradientOnFlxSprite(
					timeBar.leftBar,
					Std.int(timeBar.leftBar.width),
					Std.int(timeBar.leftBar.height),
					[bfColor, dadColor],
					0, 0, 1, 180, true
				);

				timeBar.leftBar.dirty = true;
			}
		}
	}

	public function reloadGradientColors() {
		dadHealthColor = (dad != null) ? dad.healthColorArray : [255, 0, 0];
		boyfriendHealthColor = (boyfriend != null) ? boyfriend.healthColorArray : [0, 255, 0];
		if (gf != null)
			gfHealthColor = gf.healthColorArray;

		setOnScripts('dadHealthColor', dadHealthColor);
		setOnScripts('boyfriendHealthColor', boyfriendHealthColor);
		if (gf != null)
		setOnScripts('gfHealthColor', gfHealthColor);

		if (ClientPrefs.data.shadedTimeBar)
			gradientTimebar();
		else if (timeBar != null && timeBar.leftBar != null)
			timeBar.leftBar.color = FlxColor.WHITE;

		refreshBreakTimerVisualStyle();
	}

	public function gradientObject(object:FlxSprite, colors:Array<FlxColor>, ?rotate:Int = 90) {
		if (object == null) return;

		object.pixels.fillRect(new Rectangle(0, 0, object.width, object.height), 0);

		FlxGradient.overlayGradientOnFlxSprite(object, Std.int(object.width), Std.int(object.height), colors, 0, 0, 1, rotate, true);
		object.dirty = true;
	}

	/**
	 * Actualiza las animaciones de los iconos basándose en el porcentaje actual de salud.
	 * Útil para forzar la actualización cuando se cambian personajes.
	 */
	public function updateIconAnimations():Void
	{
		if (!iconsAnimations || healthBar == null || !healthBar.enabled) return;

		var healthPercent:Float = healthBar.percent / 100;

		// Actualizar íconos animados con el nuevo sistema
		if(iconP1 != null && iconP1.isAnimated) {
			iconP1.updateIconState(playOpponent ? healthPercent : 1 - healthPercent);
		}
		if(iconP2 != null && iconP2.isAnimated) {
			iconP2.updateIconState(playOpponent ? 1 - healthPercent : healthPercent);
		}
		if(iconGF != null && iconGF.visible && iconGF.isAnimated) {
			iconGF.updateIconState(playOpponent ? healthPercent : 1 - healthPercent);
		}

		// Sistema de frames para íconos estáticos (comportamiento original)
		if(iconP1 != null && !iconP1.isAnimated) {
			// Opponent Mode: Invertir lógica de íconos cuando la barra va de izquierda a derecha
			if (playOpponent) {
				iconP1.animation.curAnim.curFrame = (healthBar.percent > 80) ? 1 : 0; // Dad pierde cuando la barra está llena
				if (iconP2 != null) iconP2.animation.curAnim.curFrame = (healthBar.percent < 20) ? 1 : 0; // Boyfriend pierde cuando la barra está vacía
			} else {
				iconP1.animation.curAnim.curFrame = (healthBar.percent < 20) ? 1 : 0; //If health is under 20%, change player icon to frame 1 (losing icon), otherwise, frame 0 (normal)
				if (iconP2 != null) iconP2.animation.curAnim.curFrame = (healthBar.percent > 80) ? 1 : 0; //If health is over 80%, change opponent icon to frame 1 (losing icon), otherwise, frame 0 (normal)
			}
		}

		if(iconGF != null && iconGF.visible && !iconGF.isAnimated) {
			if (playOpponent) {
				iconGF.animation.curAnim.curFrame = (healthBar.percent > 80) ? 1 : 0;
				if (iconP2 != null) iconGF.animation.curAnim.curFrame = (healthBar.percent < 20) ? 1 : 0;
			} else {
				iconGF.animation.curAnim.curFrame = (healthBar.percent < 20) ? 1 : 0;
				if (iconP2 != null) iconGF.animation.curAnim.curFrame = (healthBar.percent > 80) ? 1 : 0;
			}
		}
	}

	function requestGameplayPause():Void {
		if (paused || !canPause || transitioning || isDead || subState != null) return;
		var intro = diner != null && diner.playingIntro();
		#if VIDEOS_ALLOWED
		intro = intro || (inCutscene && videoCutscene != null);
		#end
		if (!startedCountdown && !intro) return;
		if (callOnScripts('onPause',null,true) == LuaUtils.Function_Stop) return;
		openPauseMenu();
	}

	function openPauseMenu()
	{
		if(stagePreviewMode){openChartEditor();return;}
		paused = true;
		var nextPause = backend.ScriptableSubstate.tryCreate('PauseSubState', new PauseSubState());
		#if HSCRIPT_ALLOWED
		// A cancelled pause must leave the transport, camera and timers running.
		if (!backend.codename.CodenameScripting.allowSubstate(this,nextPause,true)) {
			paused = false;
			nextPause.destroy();
			return;
		}
		acceptedPause = nextPause;
		#end
		emitSongEvent('PAUSE');
		if (inCutscene) emitSongEvent('CUTSCENE_PAUSE');
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		persistentDraw = true;

		if(FlxG.sound.music != null) {
			FlxG.sound.music.pause();
		backend.codename.CodenameRuntime.pauseAudio();
			backend.SongAudioPlayback.pause(vocalTracks());
		}

		// Pausar todos los videos de Lua
		#if LUA_ALLOWED
		psychlua.LuaVideo.pauseAll();
		#end

		if(!cpuControlled)
		{
			for (note in playerStrums)
				if(note.animation.curAnim != null && note.animation.curAnim.name != 'static')
				{
					note.playAnim('static');
					note.resetAnim = 0;
				}
		}
		openSubState(nextPause);

		#if DISCORD_ALLOWED
		if(autoUpdateRPC) DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	public function openChartEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		chartingMode = true;
		paused = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		backend.SongAudioPlayback.pause(vocalTracks());

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Chart Editor", null, null, true);
		DiscordClient.resetClientID();
		#end

		var restore=stagePreviewMode&&ChartingState.restoreStagePreview();
		MusicBeatState.switchState(backend.ScriptableState.tryCreate('ChartingState', new ChartingState(!restore)));
	}

	function openCharacterEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		paused = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		backend.SongAudioPlayback.pause(vocalTracks());

		#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
		MusicBeatState.switchState(backend.ScriptableState.tryCreate('CharacterEditorState', new CharacterEditorState(SONG.player2)));
	}

	public var isDead:Bool = false; //Don't mess with this on Lua!!!
	public var gameOverTimer:FlxTimer;
	function shouldRelaxOverflowHealth():Bool
	{
		var canRelax:Bool = ClientPrefs.data.smoothHPBug && generatedMusic && (breakTimerHud == null || !breakTimerHud.hasUpcomingNote());

		if (canRelax)
		{
			for (note in notes)
			{
				if (note != null && note.mustPress && !note.wasGoodHit && note.strumTime >= Conductor.songPosition - 5)
				{
					canRelax = false;
					break;
				}
			}
		}

		if (canRelax)
		{
			for (pending in unspawnNotes)
			{
				if (pending != null && pending.mustPress && pending.strumTime >= Conductor.songPosition - 5)
				{
					canRelax = false;
					break;
				}
			}
		}

		return canRelax;
	}

	function doDeathCheck(?skipHealthCheck:Bool = false) {
		if (((skipHealthCheck && instakillOnMiss) || health <= 0) && !practiceMode && !isDead && gameOverTimer == null)
		{
			var ret:Dynamic = callOnScripts('onGameOver', null, true);
			if(ret != LuaUtils.Function_Stop)
			{
				emitSongEvent('GAME_OVER');
				FlxG.animationTimeScale = 1;
				boyfriend.stunned = true;
				deathCounter++;

				paused = true;
				canResync = false;
				canPause = false;
				#if VIDEOS_ALLOWED
				if(videoCutscene != null)
				{
					videoCutscene.destroy();
					videoCutscene = null;
				}
				#end

				persistentUpdate = false;
				persistentDraw = false;
				FlxTimer.globalManager.clear();
				FlxTween.globalManager.clear();
				FlxG.camera.setFilters([]);

				#if LUA_ALLOWED
				modchartTweens.clear();
				#end

				if(GameOverSubstate.deathDelay > 0)
				{
					gameOverTimer = new FlxTimer().start(GameOverSubstate.deathDelay, function(_)
					{
						backend.SongAudioPlayback.stop(vocalTracks());
						FlxG.sound.music.stop();
						openSubState(backend.ScriptableSubstate.tryCreate('GameOverSubstate', new GameOverSubstate(boyfriend)));
						gameOverTimer = null;
					});
				}
				else
				{
					backend.SongAudioPlayback.stop(vocalTracks());
					FlxG.sound.music.stop();
					openSubState(backend.ScriptableSubstate.tryCreate('GameOverSubstate', new GameOverSubstate(boyfriend)));
				}

				// MusicBeatState.switchState(backend.ScriptableState.tryCreate('GameOverState', new GameOverState(boyfriend.getScreenPosition().x, boyfriend.getScreenPosition().y)));

				#if DISCORD_ALLOWED
				// Game Over doesn't get his its variable because it's only used here
				if(autoUpdateRPC) DiscordClient.changePresence("Game Over - " + detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
				#end
				isDead = true;
				clearCameraPulses();
				return true;
			}
		}
		return false;
	}

	function updateNoteRenderDistance(note:Note, visualPosition:Float):Void {
		note.outsideRenderDistance = noteRenderDistance.hides(note.mustPress, note.gfLane, note.strumTime - visualPosition);
	}

	var dispatchingEvents:Bool = false;

	public function checkEventNote():Void
	{
		// A callback may check the queue again, clear it, or change the song time.
		// Consume just this event before handing control to script or stage code.
		if (dispatchingEvents) return;
		dispatchingEvents = true;
		try
		{
			while (eventNotes.length > 0 && eventNotes[0].strumTime <= Conductor.songPosition)
			{
				var next = eventNotes.shift();
				var custom = next.event == 'V-Slice Custom Event';
				var replay = Conductor.songPosition-next.strumTime > 250;
				if (custom) customTimeline.advance(next.strumTime,replay);
				triggerEvent(next.event, next.value1 ?? '', next.value2 ?? '', next.strumTime);
				if (custom) customTimeline.advance(next.strumTime,replay);
			}
			customTimeline.advance(Conductor.songPosition);
		}
		catch (error:Dynamic)
		{
			dispatchingEvents = false;
			throw error;
		}
		dispatchingEvents = false;
	}

	// Accessible from the Codename HScript owner and from game.executeEvent.
	@:keep public function executeEvent(event:Dynamic):Void
	{
		if (backend.codename.CodenameCompat.active && event != null && Std.isOfType(event.params,Array))
			backend.codename.CodenameCompat.executeEvent(this,event);
	}

	public function triggerEvent(eventName:String, value1:String, value2:String, strumTime:Float) {
		if(backend.codename.CodenameCompat.active && eventName=='Codename Event') {backend.codename.CodenameCompat.handleEvent(this,value1);return;}
		var flValue1:Null<Float> = Std.parseFloat(value1);
		var flValue2:Null<Float> = Std.parseFloat(value2);
		if(!Math.isFinite(flValue1)) flValue1 = null;
		if(!Math.isFinite(flValue2)) flValue2 = null;

		switch(eventName) {
			case 'Render Distance':
				noteRenderDistance.apply(value1, value2);
				if (notes != null) {
					var songPosition = Conductor.songPosition;
					var playerVisual = playerVelocity?.visualTime(songPosition) ?? songPosition;
					var opponentVisual = opponentVelocity?.visualTime(songPosition) ?? songPosition;
					notes.forEachAlive(note -> updateNoteRenderDistance(note,
						note.gfLane ? songPosition : note.mustPress ? playerVisual : opponentVisual));
				}

			case 'Hey!':
				var value:Int = 2;
				switch(value1.toLowerCase().trim()) {
					case 'bf' | 'boyfriend' | '0':
						value = 0;
					case 'gf' | 'girlfriend' | '1':
						value = 1;
				}

				if(flValue2 == null || flValue2 <= 0) flValue2 = 0.6;

				if(value != 0) {
					if(dad.curCharacter.startsWith('gf')) { //Tutorial GF is actually Dad! The GF is an imposter!! ding ding ding ding ding ding ding, dindinding, end my suffering
						dad.playAnim('cheer', true);
						dad.specialAnim = true;
						dad.heyTimer = flValue2;
					} else if (gf != null) {
						gf.playAnim('cheer', true);
						gf.specialAnim = true;
						gf.heyTimer = flValue2;
					}
				}
				if(value != 1) {
					boyfriend.playAnim('hey', true);
					boyfriend.specialAnim = true;
					boyfriend.heyTimer = flValue2;
				}

			case 'Create Extra Strumline', 'Remove Extra Strumline', 'Strumline Visibility':
				var lineID=Std.parseInt(value1);if(lineID==null) lineID=2;
				for(line in backend.codename.CodenameRuntime.lines) if(line.data.name==value1) lineID=line.ID;
				var line=backend.codename.CodenameRuntime.getLine(lineID);
				if(line!=null) line.visible=eventName=='Create Extra Strumline' || (eventName=='Strumline Visibility' && value2!='false' && value2!='0');
			case 'Camera Base Zoom':
				if (flValue1 != null && flValue1 > 0) {
					updateVSliceTransitions(strumTime);
					vsliceZoom = null;
					if (cameraTwn != null) { cameraTwn.cancel(); cameraTwn = null; }
					var baseZoom = Math.max(0.05, Math.min(4, flValue1));
					setCameraBaseZoom(baseZoom);
				}
			case 'Beat Zoom':
				if (nativeBeatZoom != null) {
					nativeBeatZoom.enabled=BeatZoom.eventEnabled(value1,nativeBeatZoom.enabled);
					limitPulseHistory(strumTime);
					if (flValue2 != null) nativeBeatZoom.interval=Std.int(Math.max(1,Math.min(64,flValue2)));
				}
			case 'Set GF Speed':
				if(flValue1 == null || flValue1 < 1) flValue1 = 1;
				gfSpeed = Math.round(flValue1);

			case 'Add Camera Zoom':
				if(flValue1 == null) flValue1 = 0.015;
				if(flValue2 == null) flValue2 = 0.03;
				addTimedCameraPulse(flValue1,flValue2,strumTime);

			case 'V-Slice Play Animation':
				var args = value2.split(',');
				var target:Character = switch(args[0]) {
					case 'BF': boyfriend;
					case 'Dad': dad;
					case 'GF': gf;
					default: null;
				};
				if (target != null && target.hasAnimation(value1)) {
					var force = args.length > 1 && args[1] == 'true';
					target.playAnim(value1, force);
					target.specialAnim = force;
				}

			case 'V-Slice Prop Animation':
				try {
					var command:Dynamic = Json.parse(value2);
					if (VSliceEventPayload.object(command) && Std.isOfType(command.anim,String))
						playStageClip(variables.get(value1),command.anim,command.force==true);
				} catch (_:Dynamic) {}

			case 'Play Stage Animation':
				var prop = value1 == null ? null : variables.get(value1.trim());
				playStageClip(prop, value2);

			case 'Set Sprite Shader':
				#if (!flash && sys)
				setChartSpriteShader(value1, value2);
				#end

			case 'Set Stage Color':
				var tint = serein.converter.StageCueBindings.color(value2);
				var sprite = chartSprite(value1);
				if (tint != null && sprite != null) sprite.color = CoolUtil.colorFromString(tint);

			case 'Flash Stage Camera':
				var tint = serein.converter.StageCueBindings.color(value1);
				if (ClientPrefs.data.flashing && camGame != null && tint != null && flValue2 != null
					&& flValue2 > 0 && flValue2 <= 5) camGame.flash(CoolUtil.colorFromString(tint), flValue2);

			case 'Set Stage Opacity':
				var sprite = chartSprite(value1);
				if (sprite != null) try {
					var cue:Dynamic = Json.parse(value2);
					if (serein.converter.VSliceEventPayload.object(cue)) {
						var alpha = serein.converter.VSliceEventPayload.number(cue.alpha, -1);
						var seconds = serein.converter.VSliceEventPayload.number(cue.seconds, 0);
						if (alpha != null && alpha >= 0 && alpha <= 1 && seconds != null && seconds >= 0 && seconds <= 60) {
							updateStageOpacity(sprite, strumTime);
							stageOpacity.set(sprite, {start:strumTime, duration:seconds * 1000, ease:cue.ease, from:sprite.alpha, to:alpha});
							updateStageOpacity(sprite, strumTime);
						}
					}
				} catch (_:Dynamic) {}

			case 'Play Animation':
				//trace('Anim to play: ' + value1);
				var char:Character = dad;
				switch(value2.toLowerCase().trim()) {
					case 'bf' | 'boyfriend':
						char = boyfriend;
					case 'gf' | 'girlfriend':
						char = gf;
					default:
						if(flValue2 == null) flValue2 = 0;
						switch(Math.round(flValue2)) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.playAnim(value1, true);
					char.specialAnim = true;
				}

			case 'Camera Follow Pos':
				vsliceFocus = null; vsliceSnap = false;
				if(camFollow != null)
				{
					isCameraOnForcedPos = false;
					if(flValue1 != null || flValue2 != null)
					{
						isCameraOnForcedPos = true;
						if(flValue1 == null) flValue1 = 0;
						if(flValue2 == null) flValue2 = 0;
						camFollow.x = flValue1;
						camFollow.y = flValue2;
					}
					else if (!freezeCamera && !inCutscene) moveCameraSection();
				}

			case 'Alt Idle Animation':
				var char:Character = dad;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						char = gf;
					case 'boyfriend' | 'bf':
						char = boyfriend;
					default:
						var val:Int = Std.parseInt(value1);
						if(Math.isNaN(val)) val = 0;

						switch(val) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.idleSuffix = value2;
					char.recalculateDanceIdle();
				}

			case 'Screen Shake':
				var valuesArray:Array<String> = [value1, value2];
				var targetsArray:Array<FlxCamera> = [camGame, camHUD];
				for (i in 0...targetsArray.length) {
					var split:Array<String> = valuesArray[i].split(',');
					var duration:Float = 0;
					var intensity:Float = 0;
					if(split[0] != null) duration = Std.parseFloat(split[0].trim());
					if(split[1] != null) intensity = Std.parseFloat(split[1].trim());
					if(Math.isNaN(duration)) duration = 0;
					if(Math.isNaN(intensity)) intensity = 0;

					if(duration > 0 && intensity != 0) {
						targetsArray[i].shake(intensity, duration);
					}
				}


			case 'Change Character' if (value2 != null && value2.trim() != ''):
				var charType:Int = 0;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						var val1:Int = Std.parseInt(value1);
						if(Math.isNaN(val1)) val1 = 0;
						charType = val1;
				}

				var previousTarget = activeCameraActor();
				switch(charType) {
					case 0:
						if(boyfriend.curCharacter != value2) {
							if(!boyfriendMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var lastAlpha:Float = boyfriend.alpha;
							boyfriend.alpha = 0.00001;
							boyfriend = boyfriendMap.get(value2);
							boyfriend.alpha = lastAlpha;
							iconP1.changeIcon(boyfriend.healthIcon);
							updateIconAnimations();

							reloadHealthBarColors();
							reloadGradientColors();
						}
						setOnScripts('boyfriendName', boyfriend.curCharacter);

					case 1:
						if(dad.curCharacter != value2) {
							if(!dadMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var wasGf:Bool = dad.curCharacter.startsWith('gf-') || dad.curCharacter == 'gf';
							var lastAlpha:Float = dad.alpha;
							dad.alpha = 0.00001;
							dad = dadMap.get(value2);
							if(!dad.curCharacter.startsWith('gf-') && dad.curCharacter != 'gf') {
								if(wasGf && gf != null) {
									gf.visible = true;
								}
							} else if(gf != null) {
								gf.visible = false;
							}
							dad.alpha = lastAlpha;
							iconP2.changeIcon(dad.healthIcon);
							updateIconAnimations();

							reloadHealthBarColors();
							reloadGradientColors();
						}
						setOnScripts('dadName', dad.curCharacter);

					case 2:
						if(gf != null) {
							if(gf.curCharacter != value2) {
								if(!gfMap.exists(value2)) {
									addCharacterToList(value2, charType);
								}

								var lastAlpha:Float = gf.alpha;
								var wasVisible = gf.visible;
								gf.alpha = 0.00001;
								gf = gfMap.get(value2);
								gf.visible = wasVisible;
								gf.alpha = lastAlpha;

								reloadGradientColors();
							}
							setOnScripts('gfName', gf.curCharacter);
						}
				}
				reloadHealthBarColors();
				reloadGradientColors();
				// Move only the active anchor. Never interrupt a cutscene, tween or script override.
				if (!isCameraOnForcedPos && !freezeCamera && !inCutscene && !backend.codename.CodenameCompat.active
					&& previousTarget != null && previousTarget != activeCameraActor())
					followActor(cameraRole);

			case 'Change Scroll Speed':
				vsliceScroll = null;
				clearSideSpeeds();
				if (songSpeedType != "constant")
				{
					if(flValue1 == null) flValue1 = 1;
					if(flValue2 == null) flValue2 = 0;

					var newValue:Float = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed') * flValue1;
					if(flValue2 <= 0)
						songSpeed = newValue;
					else
						songSpeedTween = FlxTween.tween(this, {songSpeed: newValue}, flValue2 / playbackRate, {ease: FlxEase.linear, onComplete:
							function (twn:FlxTween)
							{
								songSpeedTween = null;
							}
						});
				}

			case 'Set Property':
				try
				{
					var trueValue:Dynamic = value2.trim();
					if (trueValue == 'true' || trueValue == 'false') trueValue = trueValue == 'true';
					else if (flValue2 != null) trueValue = flValue2;
					else trueValue = value2;

					var split:Array<String> = value1.split('.');
					if(split.length > 1) {
						LuaUtils.setVarInArray(LuaUtils.getPropertyLoop(split), split[split.length-1], trueValue);
					} else {
						LuaUtils.setVarInArray(this, value1, trueValue);
					}
				}
				catch(e:Dynamic)
				{
					var len:Int = e.message.indexOf('\n') + 1;
					if(len <= 0) len = e.message.length;
					#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
					addTextToDebug('ERROR ("Set Property" Event) - ' + e.message.substr(0, len), FlxColor.RED);
					#else
					FlxG.log.warn('ERROR ("Set Property" Event) - ' + e.message.substr(0, len));
					#end
				}

			case 'Play Sound' if (value1 != null && value1.trim() != ''):
				if(flValue2 == null) flValue2 = 1;
				FlxG.sound.play(Paths.sound(value1), flValue2);

			case 'Change BPM':
				if(flValue1 != null && backend.SongTiming.validBpm(flValue1)) {
					var newBPM:Float = flValue1;
					Conductor.bpm = newBPM;
					setOnScripts('curBpm', Conductor.bpm);
					setOnScripts('crochet', Conductor.crochet);
					setOnScripts('stepCrochet', Conductor.stepCrochet);
					trace('BPM changed to: ' + newBPM + ' at time: ' + strumTime);
				}

			case 'V-Slice Focus Camera', 'Target Camera':
				var payload = eventName == 'Target Camera' ? serein.converter.LegacyChartEvent.focus(value1, value2)
					: serein.converter.VSliceEventPayload.parse(value1, 'focus');
				if (payload != null && camFollow != null) {
					var target:Character = switch(payload.char) {case 0:boyfriend;case 1:dad;case 2:gf;default:null;};
					if (payload.char == -1 || target != null) {
						var x:Float = payload.x, y:Float = payload.y;
						if(target != null) {
							var anchor = CameraTarget.point(target, payload.char, roleOffset(payload.char));
							x += anchor.x;
							y += anchor.y;
							anchor.put();
						}
						updateVSliceTransitions(strumTime);
						chartCameraFocus = null; isCameraOnForcedPos = true;
						vsliceFocus = null;
						vsliceSnap = payload.ease != 'CLASSIC';
						if(payload.ease == 'CLASSIC') camFollow.setPosition(x,y);
						else {
							vsliceFocus = {start:strumTime,duration:vsliceDuration(payload,strumTime),ease:payload.ease,fromX:camFollow.x,fromY:camFollow.y,toX:x,toY:y};
							updateVSliceTransitions(strumTime);
						}
					}
				}
			case 'V-Slice Zoom Camera', 'Zoom Camera':
				var payload = eventName == 'Zoom Camera' ? serein.converter.LegacyChartEvent.zoom(value1, value2)
					: serein.converter.VSliceEventPayload.parse(value1, 'zoom');
				if(payload != null) {
					updateVSliceTransitions(strumTime);
					vsliceAuthoredZoom=true;
					if(cameraTwn!=null){cameraTwn.cancel();cameraTwn=null;}
					var wide = Math.max(1,FlxG.width * 9.0 / (FlxG.height * 16.0));
					var tall = Math.max(1,FlxG.height * 16.0 / (FlxG.width * 9.0));
					var factor = 1 + (wide-1) * (payload.widescreenScaleX ?? 0) + (tall-1) * (payload.widescreenScaleY ?? 0);
					var zoom:Float = payload.zoom * (payload.mode == 'stage' ? vsliceStageZoom : 1) * Math.max(0.01,factor);
					vsliceZoom = {start:strumTime,duration:vsliceDuration(payload,strumTime),ease:payload.ease,from:defaultCamZoom,to:zoom};
					updateVSliceTransitions(strumTime);
				}
			case 'V-Slice Scroll Speed', 'Vslice Scroll Speed':
				var legacy = eventName == 'Vslice Scroll Speed';
				var payload = legacy ? serein.converter.LegacyChartEvent.scroll(flValue1, flValue2)
					: serein.converter.VSliceEventPayload.parse(value1, 'scroll');
				if(payload != null && songSpeedType != 'constant') {
					updateVSliceTransitions(strumTime);
					if(songSpeedTween != null){songSpeedTween.cancel();songSpeedTween=null;}
					var speed:Float = payload.scroll * (payload.absolute ? 1 : SONG.speed) * ClientPrefs.getGameplaySetting('scrollspeed');
					var duration = legacy ? payload.duration * 1000 : vsliceDuration(payload, strumTime);
					var start:Null<Float> = payload.useStart == true
						? payload.startScroll * (payload.absolute ? 1 : SONG.speed) * ClientPrefs.getGameplaySetting('scrollspeed') : null;
					if (payload.strumline == 'both') {
						var playerFrom = lineSpeed(0), opponentFrom = lineSpeed(1);
						clearSideSpeeds();
						vsliceScroll = {start:strumTime,duration:duration,ease:payload.ease,from:start ?? songSpeed,to:speed};
						// Converge smoothly even after a previous one-sided change.
						if (start == null) for (i => from in [playerFrom,opponentFrom]) if (from != songSpeed)
							sideTweens[i] = {start:strumTime,duration:duration,ease:payload.ease,from:from,to:speed,join:true};
					} else {
						var i = payload.strumline == 'player' ? 0 : 1;
						sideTweens[i] = {start:strumTime,duration:duration,ease:payload.ease,from:start ?? lineSpeed(i),to:speed,join:false};
					}
					updateVSliceTransitions(strumTime);
				}
			case 'V-Slice Bop Camera Once':
				var punch = VSliceEventPayload.parse(value1,'once');
				if (punch != null)
					addTimedCameraPulse(defaultCamZoom * 0.015 * cameraBopIntensity * punch.camGame,
						0.03 * cameraBopIntensity * punch.camHUD,strumTime);
			case 'V-Slice Camera Bop':
				var payload = serein.converter.VSliceEventPayload.parse(value1,'bop');
				if(payload != null) {
					vsliceBop = true;
					vsliceBopOffset = payload.offset;
					cameraBopFrequency = payload.rate;
					cameraBopIntensity = payload.intensity;
					cameraBopEnabled = cameraBopFrequency > 0 && cameraBopIntensity > 0;
					cameraBopFromChart = true;
					limitPulseHistory(strumTime);
				}
			case 'V-Slice Set Health Icon':
				var payload = serein.converter.VSliceEventPayload.parse(value1,'healthIcon');
				if(payload!=null){
					var icon:HealthIcon=payload.char==0?iconP1:iconP2;
					if (icon!=null) icon.configureEvent(payload);
				}
			case 'SetHealthIcon':
				var payload = serein.converter.LegacyChartEvent.healthIcon(value1, value2);
				if (payload != null) {
					var icon:HealthIcon = payload.char == 0 ? iconP1 : iconP2;
					if (icon != null) icon.changeIcon(payload.id);
				}
			case 'V-Slice Target Bop Speed':
				var payload = serein.converter.VSliceEventPayload.parse(value1,'dance');
				if(payload != null) {
					var target:Character = switch(payload.target) {case 'BF':boyfriend;case 'Dad':dad;case 'GF':gf;default:null;};
					if(target != null) target.danceEveryNumBeats = payload.rate;
					else {
						var prop = chartSprite(payload.target);
						if (prop != null) for (dancer in stageDancers) if (dancer.sprite == prop) dancer.every = payload.rate;
					}
				}
			case 'Camera Focus', 'V-Slice Camera Focus':
				var target = backend.ChartCameraFocus.normalize(value1);
				if (target != null)
				{
					chartCameraFocus = target;
					if (eventName == 'V-Slice Camera Focus') {isCameraOnForcedPos = false; vsliceFocus = null; vsliceSnap = false;}
					if (camFollow != null && !isCameraOnForcedPos) moveCameraSection();
				}

			case "Set Camera Bopping":
				// Value 1: frecuencia (en beats), Value 2: intensidad (1 = default)
				var freq:Float = 1;
				var intensity:Float = 1;
				if (value1 != null && value1.trim() != "") freq = Std.parseFloat(value1);
				if (value2 != null && value2.trim() != "") intensity = Std.parseFloat(value2);

				// Guarda los valores en variables de la clase para usarlas en el update/beatHit
				vsliceBop=false;
				cameraBopFrequency = Math.isFinite(freq) ? Math.max(0, Math.floor(freq)) : 1;
				cameraBopIntensity = Math.isFinite(intensity) ? Math.max(0, intensity) : 1;
				cameraBopEnabled = cameraBopFrequency > 0 && cameraBopIntensity > 0;
				cameraBopFromChart = true;
					limitPulseHistory(strumTime);

			#if SEREIN_3D
			case 'Load 3D Scene': load3DScene(value1);
			case 'Unload 3D Scene': unload3DScene();
			case 'Set 3D Property':
				if (scene3D != null && value1 != null && flValue2 != null)
				{
					var separator = value1.lastIndexOf('.');
					if (separator > 0) scene3D.setProperty(value1.substr(0, separator), value1.substr(separator + 1), flValue2);
				}
			case 'Set 3D Visibility':
				if (scene3D != null) scene3D.setVisible(value1, value2 != 'false' && value2 != '0');
			case 'Play 3D Animation':
				if (scene3D != null) scene3D.playAnimation(value1, value2);
			#end

			case 'Lyric Event':
				if (lyricText != null)
				{
					if (lyricTween != null) { lyricTween.cancel(); lyricTween = null; }
					var lyricStr:String = value1.trim();
					if (lyricStr.length > 0)
					{
						var lyricColor:FlxColor = FlxColor.WHITE;
						var colorStr:String = value2.trim().toLowerCase();
						if (colorStr.length > 0)
						{
							try { lyricColor = FlxColor.fromString(colorStr); }
							catch (e:Dynamic) { lyricColor = FlxColor.WHITE; }
						}
						lyricText.text = lyricStr;
						lyricText.color = lyricColor;
						lyricText.alpha = 0;
						lyricTween = FlxTween.tween(lyricText, {alpha: 1}, 0.25, {
							ease: FlxEase.cubeOut,
							onComplete: function(t:FlxTween) { lyricTween = null; }
						});
					}
					else
					{
						lyricTween = FlxTween.tween(lyricText, {alpha: 0}, 0.4, {
							ease: FlxEase.cubeIn,
							onComplete: function(t:FlxTween) { lyricText.text = ""; lyricTween = null; }
						});
					}
				}

			case 'Add Secondary Icon':
				gfIconSide = value1.toLowerCase().trim();
				gfIconSwapOnSing = (value2.toLowerCase().trim() == 'true');

				if (iconGF != null) {
					iconGF.visible = !ClientPrefs.data.hideHud && (gfIconSide == 'dad' || gfIconSide == 'bf');

					if (gfIconSide == 'dad') {
						iconGF.flipX = false;
					} else if (gfIconSide == 'bf') {
						iconGF.flipX = true;
					}
				}
		}

		stagesFunc(function(stage:BaseStage) stage.eventCalled(eventName, value1, value2, flValue1, flValue2, strumTime));
		callOnScripts('onEvent', [eventName, value1, value2, strumTime]);
		if (eventName == 'V-Slice Custom Event') {
			var authoredName:Null<String> = null;
			var payload:Dynamic = null;
			try {
				payload = Json.parse(value2);
				authoredName = serein.converter.VSliceEventPayload.customName(payload);
			} catch (_:Dynamic) {}
			if (authoredName != null && authoredName == value1) {
				var timing = VSliceEventPayload.custom(payload);
				if (timing != null && customTimeline != null)
					customTimeline.start(payload,strumTime,vsliceDuration(timing,strumTime),timing.ease);
				if (stageCues != null) for (action in stageCues.resolve(authoredName, payload))
					triggerEvent(action.event, action.target, action.value, strumTime);
				stagesFunc(function(stage:BaseStage) stage.eventCalled(authoredName, value2, '', null, null, strumTime));
				callOnScripts('onVSliceEvent', [authoredName, value2, strumTime]);
			}
		}
	}

	static function playStageClip(prop:Dynamic, clipName:String, force:Bool = true):Void
	{
		#if flxanimate
		if (Std.isOfType(prop, psychlua.ModchartAnimateSprite))
		{
			var atlas:psychlua.ModchartAnimateSprite = cast prop;
			if (clipName != null && atlas.anim.getByName(clipName) != null) atlas.playAnim(clipName, force);
		}
		else
		#end
		if (Std.isOfType(prop, psychlua.ModchartSprite))
		{
			var sprite:psychlua.ModchartSprite = cast prop;
			if (clipName != null && sprite.animation.getByName(clipName) != null) sprite.playAnim(clipName, force);
		}
	}

	public var nativeLayout(default,null):Bool = false;
	var stageCues:serein.converter.StageCueBindings;
	var stageOpacity:Map<FlxSprite, {start:Float, duration:Float, ease:String, from:Float, to:Float}> = [];

	function updateStageOpacity(sprite:FlxSprite, now:Float):Void {
		var tween = stageOpacity.get(sprite);
		if (tween == null) return;
		var alpha = tween.from + (tween.to - tween.from) * vsliceProgress(tween, now);
		sprite.alpha = Math.max(0, Math.min(1, alpha));
		if (now >= tween.start + tween.duration) stageOpacity.remove(sprite);
	}

	function chartSprite(target:String):FlxSprite {
		var candidate:Dynamic = switch (target) {
			case 'boyfriend', 'bf': boyfriend;
			case 'dad', 'opponent': dad;
			case 'gf', 'girlfriend': gf;
			default: variables.get(target);
		};
		return Std.isOfType(candidate, FlxSprite) ? cast candidate : null;
	}

	#if (!flash && sys)
	var chartSpriteShaders:Map<FlxSprite, {original:flixel.system.FlxAssets.FlxShader, applied:ErrorHandledRuntimeShader}> = [];

	function setChartSpriteShader(target:String, payload:String):Void {
		var sprite = chartSprite(target);
		if (sprite == null) return;
		var previous = chartSpriteShaders.get(sprite);
		var ownsShader = previous != null && sprite.shader == previous.applied;
		if (payload == '') {
			if (ownsShader) sprite.shader = previous.original;
			chartSpriteShaders.remove(sprite);
			return;
		}
		if (!ClientPrefs.data.shaders) return;
		var cue = serein.converter.VSliceEventPayload.spriteShader(payload);
		if (cue == null) return;
		var shader = ownsShader && previous.applied.shaderName == cue.shader ? previous.applied : createRuntimeShader(cue.shader);
		if (shader == null) return;
		for (key => value in cue.uniforms) {
			var parameter:openfl.display.ShaderParameter<Float> = Reflect.field(shader.data, key);
			if (parameter != null && parameter.type == openfl.display.ShaderParameterType.FLOAT) shader.setFloat(key, value);
		}
		if (!ownsShader || shader != previous.applied) {
			var original = ownsShader ? previous.original : sprite.shader;
			shader.onError = function(_) {
				if (sprite.shader == shader) sprite.shader = original;
			};
			chartSpriteShaders.set(sprite, {original: original, applied: shader});
			sprite.shader = shader;
		}
	}
	#end

	function prepareScrollVelocity():Void {
		if (songSpeedType == 'constant') return;
		var player:Array<ScrollVelocityKeyframe> = [];
		var opponent:Array<ScrollVelocityKeyframe> = [];
		for (event in eventNotes) {
			if (event.event != 'V-Slice Scroll Velocity') continue;
			var payload = serein.converter.VSliceEventPayload.parse(event.value1, 'velocity');
			if (payload == null || !Math.isFinite(event.strumTime)) continue;
			var duration = vsliceDuration(payload, event.strumTime);
			if (!Math.isFinite(duration) || duration < 0) continue;
			var keyframe:ScrollVelocityKeyframe = {time: event.strumTime, duration: duration, velocity: payload.velocity,
				startVelocity: payload.startVelocity, ease: payload.ease};
			if (payload.strumline != 'opponent') player.push(keyframe);
			if (payload.strumline != 'player') opponent.push(keyframe);
		}
		if (player.length > 0) playerVelocity = new ScrollVelocityTimeline(player, vsliceEasedFraction);
		if (opponent.length > 0) opponentVelocity = new ScrollVelocityTimeline(opponent, vsliceEasedFraction);
	}

	function vsliceDuration(payload:Dynamic, time:Float):Float {
		if(payload.ease == 'INSTANT' || payload.ease == 'CLASSIC') return 0;
		var start = time - ClientPrefs.data.noteOffset;
		var finish = Conductor.beatToSeconds((Conductor.getStep(start) + payload.duration) / 4);
		return Math.isFinite(finish) ? Math.max(0,finish-start) : 0;
	}
	public static function vsliceProgress(tween:Dynamic, now:Float):Float {
		return vsliceEasedFraction(tween.ease, serein.converter.VSliceEventPayload.fraction(now,tween.start,tween.duration));
	}
	static function vsliceEasedFraction(ease:String, f:Float):Float {
		if(f == 0 || f == 1) return f;
		return switch(ease) {
			case 'sineIn': FlxEase.sineIn(f);
			case 'sineOut': FlxEase.sineOut(f);
			case 'sineInOut': FlxEase.sineInOut(f);
			case 'quadIn': FlxEase.quadIn(f);
			case 'quadOut': FlxEase.quadOut(f);
			case 'quadInOut': FlxEase.quadInOut(f);
			case 'cubeIn': FlxEase.cubeIn(f);
			case 'cubeOut': FlxEase.cubeOut(f);
			case 'cubeInOut': FlxEase.cubeInOut(f);
			case 'quartIn': FlxEase.quartIn(f);
			case 'quartOut': FlxEase.quartOut(f);
			case 'quartInOut': FlxEase.quartInOut(f);
			case 'quintIn': FlxEase.quintIn(f);
			case 'quintOut': FlxEase.quintOut(f);
			case 'quintInOut': FlxEase.quintInOut(f);
			case 'expoIn': FlxEase.expoIn(f);
			case 'expoOut': FlxEase.expoOut(f);
			case 'expoInOut': FlxEase.expoInOut(f);
			case 'smoothStepIn': FlxEase.smoothStepIn(f);
			case 'smoothStepOut': FlxEase.smoothStepOut(f);
			case 'smoothStepInOut': FlxEase.smoothStepInOut(f);
			case 'smootherStepIn': FlxEase.smootherStepIn(f);
			case 'smootherStepOut': FlxEase.smootherStepOut(f);
			case 'smootherStepInOut': FlxEase.smootherStepInOut(f);
			case 'elasticIn': FlxEase.elasticIn(f);
			case 'elasticOut': FlxEase.elasticOut(f);
			case 'elasticInOut': FlxEase.elasticInOut(f);
			case 'backIn': FlxEase.backIn(f);
			case 'backOut': FlxEase.backOut(f);
			case 'backInOut': FlxEase.backInOut(f);
			case 'bounceIn': FlxEase.bounceIn(f);
			case 'bounceOut': FlxEase.bounceOut(f);
			case 'bounceInOut': FlxEase.bounceInOut(f);
			case 'circIn': FlxEase.circIn(f);
			case 'circOut': FlxEase.circOut(f);
			case 'circInOut': FlxEase.circInOut(f);
			default: f;
		}
	}
	// Use a single transient layer for legacy, native and chart camera pulses.
	// External camera writes (including Lua/HScript tweens) remain authoritative.
	function cameraPulseActive():Bool {
		return !paused && !startingSong && !endingSong && !inCutscene && !freezeCamera && !isDead;
	}

	function cameraPulseDecay():Float {
		// Native preferences must not change a chart's authored bopping response.
		return !cameraBopFromChart && nativeBeatZoom != null && nativeBeatZoom.enabled
			? Math.max(0.1, BeatZoom.finite(nativeBeatZoom.decay,12))
			: Math.max(0.1, 3.125 * BeatZoom.finite(camZoomingDecay,1));
	}

	public function addCameraPulse(game:Float,hud:Float,additive:Bool=false):Void {
		if (!ClientPrefs.data.camZooms || !cameraPulseActive()) return;
		if (camGame != null)
			camGame.zoom = gameBeatPulse.apply(camGame.zoom,
				game * Math.max(0,Math.min(1,BeatZoom.finite(ClientPrefs.data.cameraPulseStrength,1))),additive);
		if (camHUD != null)
			camHUD.zoom = hudBeatPulse.apply(camHUD.zoom,
				hud * Math.max(0,Math.min(1,BeatZoom.finite(ClientPrefs.data.hudPulseStrength,1))),additive);
	}

	// An event replayed by a seek should not create a full-strength stale impact.
	function addTimedCameraPulse(game:Float,hud:Float,strumTime:Float):Void {
		var age = Math.max(0, (Conductor.songPosition - BeatZoom.finite(strumTime,Conductor.songPosition)) / 1000);
		var attenuation = Math.exp(-age * cameraPulseDecay());
		if (attenuation > 0.00001) addCameraPulse(game * attenuation,hud * attenuation,true);
	}

	function clearCameraPulses():Void {
		if (camGame != null) camGame.zoom = gameBeatPulse.clear(camGame.zoom);
		if (camHUD != null) camHUD.zoom = hudBeatPulse.clear(camHUD.zoom);
	}

	function setCameraBaseZoom(target:Float):Void {
		target = Math.max(0.05,BeatZoom.finite(target,defaultCamZoom));
		if (camGame != null) camGame.zoom = gameBeatPulse.shift(camGame.zoom,target-defaultCamZoom);
		defaultCamZoom = target;
		observedCameraBase = target;
	}

	function advanceCameraPulses(elapsed:Float):Void {
		if (paused) return;
		var legacyReturn = camZooming && !cameraBopFromChart && (nativeBeatZoom == null || !nativeBeatZoom.enabled)
			&& cameraTwn == null && vsliceZoom == null && !vsliceAuthoredZoom && !backend.codename.CodenameCompat.active;
		// Lua/HScript may change the public baseline without using the chart event.
		// In modern modes, apply that change only if the script hasn't already set
		// the visible camera independently. The accessibility toggle affects pulses,
		// not authored framing.
		var requestedBase = Math.max(0.05,BeatZoom.finite(defaultCamZoom,observedCameraBase));
		defaultCamZoom = requestedBase;
		if (requestedBase != observedCameraBase) {
			if ((!legacyReturn || !ClientPrefs.data.camZooms || ClientPrefs.data.cameraPulseStrength <= 0) && camGame != null)
				camGame.zoom = gameBeatPulse.shiftIfUnchanged(camGame.zoom,requestedBase-observedCameraBase);
			observedCameraBase = requestedBase;
		}
		if (!ClientPrefs.data.camZooms || !cameraPulseActive()) {
			clearCameraPulses();
			return;
		}
		var seconds = Math.max(0,BeatZoom.finite(elapsed,0)) * Math.max(0,BeatZoom.finite(playbackRate,1));
		var decay = cameraPulseDecay();
		if (camGame != null)
			camGame.zoom = ClientPrefs.data.cameraPulseStrength <= 0 ? gameBeatPulse.clear(camGame.zoom)
				: gameBeatPulse.advance(camGame.zoom,seconds,decay);
		if (camHUD != null)
			camHUD.zoom = ClientPrefs.data.hudPulseStrength <= 0 ? hudBeatPulse.clear(camHUD.zoom)
				: hudBeatPulse.advance(camHUD.zoom,seconds,decay);
		// Preserve the Psych API's opt-in direct camera return for legacy mods.
		// Native/explicit chart modes never decay a script's camera framing.
		if (legacyReturn) {
			if (camGame != null && ClientPrefs.data.cameraPulseStrength > 0)
				camGame.zoom = gameBeatPulse.followBase(camGame.zoom,defaultCamZoom,seconds,decay);
			if (camHUD != null && ClientPrefs.data.hudPulseStrength > 0)
				camHUD.zoom = hudBeatPulse.followBase(camHUD.zoom,1,seconds,decay);
		}
	}

	function limitPulseHistory(strumTime:Float):Void {
		// Include a boundary exactly at this event, never one before the mode changed.
		var step = Conductor.getStep(strumTime - ClientPrefs.data.noteOffset);
		if (Math.isFinite(step)) {
			var before = step - 0.000001;
			if (lastPulseStep == null || lastPulseStep < before) lastPulseStep = before;
		}
	}

	function updateCameraBeatPulse():Void {
		var songTime = Conductor.songPosition - ClientPrefs.data.noteOffset;
		var step:Float = Conductor.getStep(songTime);
		if (!Math.isFinite(step)) return;
		var previous:Float = lastPulseStep == null ? Math.min(-0.000001,step) : lastPulseStep;
		lastPulseStep = step;
		if (step < previous) {
			clearCameraPulses();
			return;
		}
		if (!ClientPrefs.data.camZooms || !cameraPulseActive() || step < 0) return;
		var period:Float;
		var phase:Float = 0;
		var game:Float;
		var hud:Float;
		if (cameraBopFromChart || cameraBopEnabled) {
			if (!cameraBopEnabled) return;
			period = cameraBopFrequency * 4;
			phase = vsliceBop ? vsliceBopOffset * 4 : 0;
			game = (vsliceBop ? defaultCamZoom : 1) * 0.015 * cameraBopIntensity;
			hud = 0.03 * cameraBopIntensity;
		} else if (nativeBeatZoom != null && nativeBeatZoom.enabled) {
			period = Math.max(1,BeatZoom.finite(nativeBeatZoom.interval,4)) * 4;
			game = nativeBeatZoom.game * camZoomingMult;
			hud = nativeBeatZoom.hud * camZoomingMult;
		} else {
			if (!camZooming) return;
			period = Math.max(1,camZoomingInterval) * 4;
			game = 0.015 * camZoomingMult;
			hud = 0.03 * camZoomingMult;
		}
		var boundary = BeatZoom.latestBoundary(previous,step,period,phase);
		if (boundary == null) return;
		// Age a late pulse from its actual mapped beat. This handles BPM changes,
		// dropped frames and fractional chart rates without replaying a burst.
		var age = Math.max(0,(songTime - Conductor.beatToSeconds(boundary / 4)) / 1000);
		var attenuation = Math.exp(-age * cameraPulseDecay());
		if (attenuation > 0.00001) addCameraPulse(game*attenuation,hud*attenuation);
	}

	function updateVSliceTransitions(now:Float):Void {
		if(vsliceFocus != null && camFollow != null) {
			var t = vsliceFocus, f = vsliceProgress(t,now);
			camFollow.setPosition(t.fromX + (t.toX-t.fromX)*f,t.fromY + (t.toY-t.fromY)*f);
			if(now >= t.start+t.duration) vsliceFocus = null;
			FlxG.camera.snapToTarget();
		}
		if(vsliceZoom != null) {
			var t = vsliceZoom, f = vsliceProgress(t,now);
			var z:Float = t.from+(t.to-t.from)*f;
			setCameraBaseZoom(z);
			if(now >= t.start+t.duration) vsliceZoom = null;
		}
		if(vsliceScroll != null) {
			var t = vsliceScroll, f = vsliceProgress(t,now);
			songSpeed = Math.max(0.001,t.from+(t.to-t.from)*f);
			if(now >= t.start+t.duration) vsliceScroll = null;
		}
		for (i in 0...2) {
			var tween = sideTweens[i];
			if (tween == null) continue;
			sideSpeeds[i] = Math.max(0.001,tween.from + (tween.to-tween.from)*vsliceProgress(tween,now));
			if (now >= tween.start+tween.duration) {
				if (tween.join) sideSpeeds[i] = null;
				sideTweens[i] = null;
			}
		}
	}

	public function moveCameraSection(?sec:Null<Int>):Void {
		if (chartCameraFocus != null)
		{
			if (chartCameraFocus == 'girlfriend')
			{
				if (gf == null || !gf.visible)
				{
					moveCamera(true);
					callOnScripts('onMoveCamera', ['dad']);
					return;
				}
				moveCameraToGirlfriend();
				callOnScripts('onMoveCamera', ['gf']);
			}
			else
			{
				var isDad = chartCameraFocus != 'player';
				if (playOpponent) isDad = !isDad;
				moveCamera(isDad);
				callOnScripts('onMoveCamera', [isDad ? 'dad' : 'boyfriend']);
			}
			return;
		}
		if(sec == null) sec = curSection;
		if(sec < 0) sec = 0;

		if(SONG.notes[sec] == null) return;

		if (gf != null && gf.visible && SONG.notes[sec].gfSection)
		{
			moveCameraToGirlfriend();
			callOnScripts('onMoveCamera', ['gf']);
			return;
		}

		// Opponent Mode: Invert camera logic
		var isDad:Bool = (SONG.notes[sec].mustHitSection != true);
		if (playOpponent) isDad = !isDad; // In opponent mode, flip camera focus

		moveCamera(isDad);
		if (isDad)
			callOnScripts('onMoveCamera', ['dad']);
		else
			callOnScripts('onMoveCamera', ['boyfriend']);
	}

	var cameraRole:Int = -1;

	function activeCameraActor():Character
	{
		return switch (cameraRole)
		{
			case CameraTarget.PLAYER: boyfriend;
			case CameraTarget.OPPONENT: dad;
			case CameraTarget.GIRLFRIEND: gf != null && gf.visible ? gf : dad;
			default: null;
		};
	}

	function roleOffset(role:Int):Array<Float>
	{
		return switch (role)
		{
			case CameraTarget.PLAYER: boyfriendCameraOffset;
			case CameraTarget.OPPONENT: opponentCameraOffset;
			default: girlfriendCameraOffset;
		};
	}

	function followActor(role:Int):Void
	{
		cameraRole = role;
		var actor = activeCameraActor();
		if (camFollow == null || actor == null) return;
		var actual = actor == dad ? CameraTarget.OPPONENT : role;
		var point = CameraTarget.point(actor, actual, roleOffset(actual));
		camFollow.setPosition(point.x, point.y);
		point.put();
	}

	public function moveCameraToGirlfriend()
	{
		followActor(CameraTarget.GIRLFRIEND);
		tweenCamIn();
	}

	var cameraTwn:FlxTween;
	public function moveCamera(isDad:Bool)
	{
		if(backend.codename.CodenameCompat.active) {backend.codename.CodenameCompat.followCamera(this);return;}
		followActor(isDad ? CameraTarget.OPPONENT : CameraTarget.PLAYER);
		if (isDad) tweenCamIn();
		else tweenTutorialBase(1);
	}

	public function applyTimebarGradient(?color1:Dynamic = null, ?color2:Dynamic = null):Void {
		var bfColor:Null<FlxColor> = null;
		var dadColor:Null<FlxColor> = null;

		if (color1 != null) {
			if (Std.isOfType(color1, String)) {
				bfColor = FlxColor.fromString(color1);
			} else if (Std.isOfType(color1, Array)) {
				var arr:Array<Int> = color1;
				if (arr.length >= 3) bfColor = FlxColor.fromRGB(arr[0], arr[1], arr[2]);
			}
		}

		if (color2 != null) {
			if (Std.isOfType(color2, String)) {
				dadColor = FlxColor.fromString(color2);
			} else if (Std.isOfType(color2, Array)) {
				var arr:Array<Int> = color2;
				if (arr.length >= 3) dadColor = FlxColor.fromRGB(arr[0], arr[1], arr[2]);
			}
		}

		if (ClientPrefs.data.shadedTimeBar)
			gradientTimebar(dadColor, bfColor);
	}

	public function tweenCamIn() {
		tweenTutorialBase(1.3);
	}

	function tweenTutorialBase(target:Float):Void {
		if (vsliceAuthoredZoom || songName != 'tutorial' || cameraTwn != null || defaultCamZoom == target) return;
		var duration = Math.max(0.001, Conductor.stepCrochet * 4 / 1000 / Math.max(0.01, playbackRate));
		cameraTwn = FlxTween.num(defaultCamZoom, target, duration, {
			ease: FlxEase.elasticInOut,
			onComplete: function(twn:FlxTween) {
				setCameraBaseZoom(target);
				cameraTwn = null;
			}
		}, setCameraBaseZoom);
	}

	public function finishSong(?ignoreNoteOffset:Bool = false):Void
	{
		if (diner != null && (diner.waitingForCards() || endingSong || transitioning || finishTimer != null)) return;
		updateTime = false;
		FlxG.sound.music.volume = 0;

		backend.SongAudioPlayback.setVolume(vocalTracks(), 0);
		backend.SongAudioPlayback.pause(vocalTracks());
		backend.codename.CodenameRuntime.pauseAudio();

		if(ClientPrefs.data.noteOffset <= 0 || ignoreNoteOffset) {
			endCallback();
		} else {
			finishTimer = new FlxTimer().start(ClientPrefs.data.noteOffset / 1000, function(tmr:FlxTimer) {
				endCallback();
			});
		}
	}


	public var transitioning = false;
	public function endSong()
	{
		if(stagePreviewMode){openChartEditor();return false;}
		if(endingSong && (videoFailurePending #if VIDEOS_ALLOWED || (videoCutscene != null && !videoCutscene.waiting) #end)) return false;
		#if mobile
		if (mobileControls != null && mobileControls.instance != null) mobileControls.instance.visible = false;
		if (touchPad != null) touchPad.visible = false;
		#end
		//Should kill you if you tried to cheat
		if(!startingSong && !endingSong)
		{
			notes.forEachAlive(function(daNote:Note)
			{
				if(!dinerUnscored(daNote) && daNote.strumTime < songLength - Conductor.safeZoneOffset)
					health -= 0.05 * healthLoss;
			});

			for (daNote in unspawnNotes)
			{
				if(daNote != null && !dinerUnscored(daNote) && daNote.strumTime < songLength - Conductor.safeZoneOffset)
					health -= 0.05 * healthLoss;
			}

			if(doDeathCheck()) {
				return false;
			}
		}

		if (timeBar != null) timeBar.visible = false;
		timeTxt.visible = false;
		canPause = false;
		endingSong = true;
		camZooming = false;
		clearCameraPulses();
		inCutscene = false;
		updateTime = false;
		if (trySereinVideoEnding()) return false;

		deathCounter = 0;
		seenCutscene = false;

		#if ACHIEVEMENTS_ALLOWED
		var weekNoMiss:String = WeekData.getWeekFileName() + '_nomiss';
		checkForAchievement([weekNoMiss, 'ur_bad', 'ur_good', 'hype', 'two_keys', 'toastie' #if BASE_GAME_FILES, 'debugger' #end]);
		#end

		var ret:Dynamic = callOnScripts('onEndSong', null, true);
		if(ret != LuaUtils.Function_Stop && !transitioning)
		{
			if (!sentSongEnd) { sentSongEnd = true; emitSongEvent('SONG_END'); }
			#if !switch
			var percent:Float = ratingPercent;
			if(Math.isNaN(percent)) percent = 0;
			var oldBest = Highscore.getScore(backend.NativeSong.scoreName(),storyDifficulty,playOpponent);
			if(!chartingMode && !practiceMode && !cpuControlled) Highscore.saveScore(backend.NativeSong.scoreName(), songScore, storyDifficulty, percent, playOpponent, accuracyName());
			#end
			playbackRate = 1;

			if (!chartingMode && !isStoryMode)
			{
				if (ClientPrefs.data.resultsStateAtEnd && !cpuControlled)
				{
					FlxG.sound.playMusic(Paths.music('freakyMenu'), 0.7, true);

					MusicBeatState.switchState(backend.ScriptableState.tryCreate('ResultsState', new ResultsState({
						score: songScore,
						prevHighScore: #if !switch oldBest #else 0 #end,
						accuracy: ratingPercent,
						flawlesss: ratingsData[0].hits,
						sicks: ratingsData[1].hits,
						goods: ratingsData[2].hits,
						bads: ratingsData[3].hits,
						shits: ratingsData[4].hits,
						misses: songMisses,
						maxCombo: maxCombo,
						totalNotes: totalNotes,
						songName: SONG.song,
						difficulty: Difficulty.getString(),
						isMod: Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0,
						modFolder: Mods.currentModDirectory,
						isPractice: practiceMode,
						ratingName: ratingName,
						ratingFC: ratingFC
					})));
					transitioning = true;
					return true;
				}
				else
				{
					trace('WENT BACK TO FREEPLAY??');
					Mods.loadTopMod();
					#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

					canResync = false;
					MusicBeatState.switchState(FreeplayStateSelector.createAfterSong());
					FlxG.sound.playMusic(Paths.music('freakyMenu'));
					changedDifficulty = false;
					transitioning = true;
					return true;
				}
			}

			if (chartingMode)
			{
				openChartEditor();
				return false;
			}

			if (isStoryMode)
			{
				campaignScore += songScore;
				campaignMisses += songMisses;

				campaignFlawlesss += ratingsData[0].hits;
				campaignSicks += ratingsData[1].hits;
				campaignGoods += ratingsData[2].hits;
				campaignBads += ratingsData[3].hits;
				campaignShits += ratingsData[4].hits;
				if (maxCombo > campaignMaxCombo) campaignMaxCombo = maxCombo;
				campaignTotalNotes += totalNotes;
				campaignSongsPlayed.push(SONG.song);

				campaignAccuracySum += ratingPercent;
				campaignSongsCount++;

				storyPlaylist.remove(storyPlaylist[0]);

				if (storyPlaylist.length <= 0)
				{
					Mods.loadTopMod();
					#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
					canResync = false;

					if (ClientPrefs.data.resultsStateAtEnd)
					{
						FlxG.sound.playMusic(Paths.music('freakyMenu'));

						var weekAccuracy:Float = 0;
						if (campaignSongsCount > 0) {
							weekAccuracy = campaignAccuracySum / campaignSongsCount;
						}

						var allSongsName:String = campaignSongsPlayed.join(" + ");

						var weekRatingName:String = '';
						var weekRatingFC:String = '';

						var ratingStuff:Array<Dynamic> = PlayState.getRatingStuff();
						for (i in 0...ratingStuff.length)
						{
							if (weekAccuracy < ratingStuff[i][1])
							{
								weekRatingName = ratingStuff[i][0];
								break;
							}
						}
						if (weekRatingName == '') weekRatingName = ratingStuff[ratingStuff.length - 1][0];

						if (campaignMisses == 0)
						{
							if (campaignBads == 0 && campaignShits == 0) {
								if (campaignGoods == 0) {
									if (campaignSicks == 0)
										weekRatingFC = Language.getPhrase('rating_efc', 'EFC');
									else
										weekRatingFC = Language.getPhrase('rating_sfc', 'SFC');
								}
								else weekRatingFC = Language.getPhrase('rating_gfc', 'GFC');
							}
							else weekRatingFC = Language.getPhrase('rating_fc', 'FC');
						}
						else
						{
							if (campaignMisses < 2) weekRatingFC = Language.getPhrase('rating_smc', 'SMC');
							else if (campaignMisses < 5) weekRatingFC = Language.getPhrase('rating_lmc', 'LMC');
							else if (campaignMisses < 10) weekRatingFC = Language.getPhrase('rating_mmc', 'MMC');
							else weekRatingFC = Language.getPhrase('rating_clear', 'Clear');
						}

						if(!ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay')) {
							StoryMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);
							Highscore.saveWeekScore(WeekData.getWeekFileName(), campaignScore, storyDifficulty);

							FlxG.save.data.weekCompleted = StoryMenuState.weekCompleted;
							FlxG.save.flush();
						}
						changedDifficulty = false;

						MusicBeatState.switchState(backend.ScriptableState.tryCreate('ResultsState', new ResultsState({
							score: campaignScore,
							prevHighScore: Highscore.getWeekScore(WeekData.getWeekFileName(), storyDifficulty),
							accuracy: weekAccuracy,
							flawlesss: campaignFlawlesss,
							sicks: campaignSicks,
							goods: campaignGoods,
							bads: campaignBads,
							shits: campaignShits,
							misses: campaignMisses,
							maxCombo: campaignMaxCombo,
							totalNotes: campaignTotalNotes,
							songName: allSongsName,
							difficulty: Difficulty.getString(),
							isMod: Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0,
							modFolder: Mods.currentModDirectory,
							isPractice: practiceMode,
							ratingName: weekRatingName,
							ratingFC: weekRatingFC,
							isWeek: true
						})));
					}
					else
					{
						FlxG.sound.playMusic(Paths.music('freakyMenu'));

						if(!ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay')) {
							StoryMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);
							Highscore.saveWeekScore(WeekData.getWeekFileName(), campaignScore, storyDifficulty);

							FlxG.save.data.weekCompleted = StoryMenuState.weekCompleted;
							FlxG.save.flush();
						}
						changedDifficulty = false;

						MusicBeatState.switchState(backend.ScriptableState.tryCreate('StoryMenuState', new StoryMenuState()));
					}
					transitioning = true;
					return true;
				}
				else
				{
					var difficulty:String = Difficulty.getFilePath();

					trace('LOADING NEXT SONG');
					trace(Paths.formatToSongPath(PlayState.storyPlaylist[0]) + difficulty);

					FlxTransitionableState.skipNextTransIn = true;
					FlxTransitionableState.skipNextTransOut = true;
					prevCamFollow = camFollow;

					try {
						if (backend.NativeSong.active(SONG))
							backend.NativeStory.load(WeekData.getCurrentWeek(),storyPlaylist[0],storyDifficulty);
						else if (Song.loadFromJson(storyPlaylist[0] + difficulty, storyPlaylist[0]) == null)
							throw 'Missing or unreadable chart for ' + storyPlaylist[0] + ' (' + Difficulty.getString(storyDifficulty, false) + ').';
					} catch (error:Dynamic) {
						prevCamFollow = null;
						FlxTransitionableState.skipNextTransIn = FlxTransitionableState.skipNextTransOut = false;
						transitioning = true;
						MusicBeatState.switchState(new states.ErrorState('COULD NOT OPEN NEXT TRACK\n' + Std.string(error),
							() -> MusicBeatState.switchState(new StoryMenuState()),
							() -> MusicBeatState.switchState(new StoryMenuState())));
						return true;
					}
					FlxG.sound.music.stop();

					canResync = false;

					new FlxTimer().start(0.1, function(tmr:FlxTimer)
					{
						LoadingState.prepareToSong();
						LoadingState.loadAndSwitchState(new PlayState(), false, false);
					});
					transitioning = true;
					return true;
				}
			}

			Mods.loadTopMod();
			#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
			canResync = false;
			MusicBeatState.switchState(FreeplayStateSelector.createAfterSong());
			FlxG.sound.playMusic(Paths.music('freakyMenu'));
			changedDifficulty = false;
			transitioning = true;
		}
		return true;
	}

	public function KillNotes() {
		while(notes.length > 0) {
			var daNote:Note = notes.members[0];
			daNote.active = false;
			daNote.visible = false;
			invalidateNote(daNote);
		}
		unspawnNotes = [];
		eventNotes = [];
	}

	public var totalPlayed:Int = 0;
	public var totalNotesHit:Float = 0.0;

	public var wife3Scores:Array<Float> = [];
	var wife3ScoreTotal:Float = 0.0;
	var lastExtendedRatingScriptSync:Float = -9999;
	public var wife3_maxms:Float = 180.0;

	public var notesHitSimple:Int = 0;

	public var osuMania_n300:Int = 0;
	public var osuMania_n200:Int = 0;
	public var osuMania_n100:Int = 0;
	public var osuMania_n50:Int = 0;
	public var osuMania_nMiss:Int = 0;

	public var djmax_maxPerfect:Int = 0;
	public var djmax_perfect:Int = 0;
	public var djmax_great:Int = 0;
	public var djmax_good:Int = 0;
	public var djmax_bad:Int = 0;
	public var djmax_miss:Int = 0;
	public var djmax_combo:Int = 0;
	public var djmax_maxCombo:Int = 0;

	public var itg_FantasticPlus:Int = 0;
	public var itg_Fantastic:Int = 0;
	public var itg_Excellent:Int = 0;
	public var itg_Great:Int = 0;
	public var itg_Decent:Int = 0;
	public var itg_WayOff:Int = 0;
	public var itg_Miss:Int = 0;
	public var itg_DP:Float = 0.0;

	public var showCombo:Bool = false;
	public var showComboNum:Bool = true;
	public var showRating:Bool = true;	// Stores Ratings and Combo Sprites in a group
	public var comboGroup:FlxSpriteGroup;
	var ratingPopupPool:Array<FlxSprite> = [];
	var comboPopupPool:Array<FlxSprite> = [];
	var numberPopupPool:Array<FlxSprite> = [];
	var breakPopupPool:Array<FlxSprite> = [];
	static inline final COMBO_POPUP_SCALE:Float = 0.6;
	static inline final COMBO_NUMBER_SCALE:Float = 0.45;
	static inline final BREAK_POPUP_SCALE:Float = 0.55;
	// Stores HUD Objects in a Group
	public var uiGroup:FlxSpriteGroup;
	// Stores Note Objects in a Group
	public var noteGroup:FlxTypedGroup<FlxBasic>;

	private function cachePopUpScore()
	{
		var uiFolder:String = "";
		if (stageUI != "normal")
			uiFolder = uiPrefix + "UI/";

		for (rating in ratingsData)
			Paths.image(uiFolder + rating.image + uiPostfix);
		for (i in 0...10)
			Paths.image(uiFolder + 'num' + i + uiPostfix);

		// Cache miss popup once. comboBroken now reuses miss for consistency and less clutter.
		Paths.image(uiFolder + 'miss' + uiPostfix);
	}

	inline function shouldUseGameplayRuntimeBridge():Bool
	{
		return Main.fpsVar != null && Main.fpsVar.debugLevel >= 3;
	}

	inline function shouldTraceGameplayPerformance():Bool
	{
		return Main.fpsVar != null && Main.fpsVar.debugLevel >= 2;
	}

	function updateGameplayPerformanceTracker(elapsed:Float):Void
	{
		if (!shouldTraceGameplayPerformance() || !generatedMusic || !startedCountdown || paused || inCutscene)
			return;

		var frameMS:Float = elapsed * 1000;
		var instantFPS:Float = elapsed > 0 ? 1 / elapsed : ClientPrefs.data.framerate;
		gameplayPerfTimer += elapsed;
		gameplayPerfFrames++;
		if (instantFPS < gameplayPerfMinFPS) gameplayPerfMinFPS = instantFPS;
		if (frameMS > gameplayPerfWorstFrameMS) gameplayPerfWorstFrameMS = frameMS;
		if (frameMS >= PERF_TRACE_FRAME_MS) gameplayPerfLowFrames++;

		if (gameplayPerfTimer >= PERF_TRACE_INTERVAL)
		{
			var avgFPS:Float = gameplayPerfFrames / gameplayPerfTimer;
			var counterFPS:Int = Main.fpsVar != null ? Main.fpsVar.currentFPS : Std.int(Math.round(avgFPS));
			#if android
			trace('[InputPerf] targetFPS=' + ClientPrefs.data.framerate + ' actualFPS=' + counterFPS + ' avgFPS=' + avgFPS + ' worstFrameMS=' + gameplayPerfWorstFrameMS + ' droppedOverflowTotal=' + taps.droppedOverflow + ' droppedExpiredTotal=' + taps.droppedExpired);
			#end
			gameplayPerfTimer = 0;
			gameplayPerfFrames = 0;
			gameplayPerfLowFrames = 0;
			gameplayPerfMinFPS = 999;
			gameplayPerfWorstFrameMS = 0;
			gameplayPerfSlowHits = 0;
		}
	}

	function initJudgementCounter():Void
	{
		if (!ClientPrefs.data.judgementCounter || judgementCounter != null)
			return;

		judgementCounter = new JudCounter(10, (FlxG.height / 2) - 100);
		judgementCounter.setCameras([camHUD]);
		add(judgementCounter);
	}

	function initBreakTimerHud():Void
	{
		if (!ClientPrefs.data.breakTimer || breakTimerHud != null)
			return;

		breakTimerHud = new BreakTimerHud(camHUD);
		breakTimerHud.addTo(this);
		cacheBreakTimerNotes();
	}

	function initStepmaniaHudIfNeeded():Void
	{
		if (!isStepManiaChart || stepmaniaHud != null)
			return;

		scoreTxt.visible = false;
		stepmaniaHud = new StepmaniaHud(uiGroup, this, camHUD, getGameplaySafeWidth(), getGameplaySafeHeight(), ClientPrefs.data.hideHud);
	}

	function initGameplayRuntimeBridgeIfNeeded():Void
	{
		if (gameplayRuntimeBridge == null && shouldUseGameplayRuntimeBridge())
			gameplayRuntimeBridge = new GameplayRuntimeBridge(Main.fpsVar);
	}

	inline function shouldUseGlobalHitsounds():Bool
	{
		return ClientPrefs.data.hitSounds != "None" && ClientPrefs.data.hitsoundVolume > 0;
	}

	function clearComboGroupSprites():Void
	{
		if (comboGroup == null || comboGroup.members == null || comboGroup.members.length < 1)
			return;

		while (comboGroup.members.length > 0)
		{
			var spr = comboGroup.members[0];
			if (spr == null)
			{
				comboGroup.members.shift();
				continue;
			}
			comboGroup.remove(spr, true);
			spr.destroy();
		}
	}

	inline function isCandidateNoteBetter(candidate:Note, current:Note):Bool
	{
		return current == null || sortHitNotes(candidate, current) < 0;
	}

	function findBestHitNoteForKey(key:Int,queued:Bool=false):Note
	{
		var bestNote:Note = null;
		var secondBest:Note = null;

		for (n in notes.members)
		{
			if (n == null || n.isSustainNote || n.noteData != key || strumsBlocked[n.noteData] || !n.mustPress || backend.codename.CodenameRuntime.inputPlayer(n.codenameLine)==2 || n.wasGoodHit || n.blockHit)
				continue;
			if (queued || isSlice()) {
				var delta = n.strumTime - Conductor.songPosition;
				if (delta < -Conductor.safeZoneOffset*n.lateHitMult || delta > Conductor.safeZoneOffset*n.earlyHitMult) continue;
			} else if (!n.canBeHit || n.tooLate) continue;

			if (isCandidateNoteBetter(n, bestNote))
			{
				secondBest = bestNote;
				bestNote = n;
			}
			else if (isCandidateNoteBetter(n, secondBest))
				secondBest = n;
		}

		if (bestNote != null && secondBest != null && secondBest.noteData == bestNote.noteData && secondBest.codenameLine == bestNote.codenameLine)
		{
			if (Math.abs(secondBest.strumTime - bestNote.strumTime) < 1.0)
				invalidateNote(secondBest);
		}

		return bestNote;
	}

	inline function shouldRenderHitPopups():Bool
	{
		if (!ClientPrefs.data.popUpRating)
			return false;
		if (isStepManiaChart)
			return true;
		if (ClientPrefs.data.hideHud)
			return false;
		return showRating || showCombo || showComboNum;
	}

	inline function shouldSpawnHoldSplashFor(note:Note):Bool
	{
		if (note == null || curStage == 'notitg' || ClientPrefs.data.hideSustainSplash || ClientPrefs.data.lowQuality)
			return false;

		#if mobile
		if (note.hitByOpponent)
			return false;
		if (note.noteType != null && note.noteType.length > 0)
			return false;
		#end

		return true;
	}

	function destroyGameplayRuntimeBridge():Void
	{
		gameplayRuntimeBridge = null;
	}

	private inline function releasePopupSprite(sprite:FlxSprite):Void
	{
		if (sprite == null) return;
		sprite.kill();
		sprite.visible = false;
		sprite.active = false;
		sprite.exists = false;
		sprite.alpha = 0;
	}

	private function calculateWife3Score(timingError:Float):Float
	{
		var normalizedError:Float = Math.abs(timingError) / wife3_maxms;
		var wife3Score:Float = 2.0 * (1.0 - Math.pow(normalizedError, 2));

		return Math.max(0, Math.min(2.0, wife3Score));
	}

	private function popUpScore(note:Note = null):Void
	{
		var noteDiff:Float = Math.abs(note.strumTime - Conductor.songPosition + ClientPrefs.data.ratingOffset);
		setNoteVocalVolume(note, 1);

		var score:Int = if (ClientPrefs.data.systemScoreMultiplier == 'Codename') 300 else 350;

		//tryna do MS based judgment due to popular demand
		var difference = noteDiff / playbackRate;
		var daRating:Rating = Conductor.judgeNote(ratingsData, difference);
		if (isSlice()) {
			difference = Math.min(160,Std.int(difference));
			daRating = ratingsData[GameplayRules.tier(difference)];
			ghostDelay = 0.375;
		} else if (psychScoring()) {
			daRating = ratingsData[difference <= ratingsData[1].hitWindow ? 1 : difference <= ratingsData[2].hitWindow ? 2 : difference <= ratingsData[3].hitWindow ? 3 : 4];
		}
		lastJudName = daRating.name;


		// totalNotesHit += daRating.ratingMod;

		// === SISTEMA DE ACCURACY ACTIVO ===
		switch (accuracyName())
		{
			case 'Wife3':
				var noteDiff_ms:Float = Math.abs(noteDiff / playbackRate);
				var wifeScore:Float = calculateWife3Score(noteDiff_ms);
				wife3Scores.push(wifeScore);
				wife3ScoreTotal += wifeScore;
			case 'Psych':
				totalNotesHit += daRating.ratingMod;
			case 'Simple':
				if (daRating.name == 'flawless' || daRating.name == 'sick' || daRating.name == 'good')
					notesHitSimple++;
			case 'osu!mania':
				switch(daRating.name) {
					case 'flawless' | 'sick': osuMania_n300++;
					case 'good': osuMania_n200++;
					case 'bad': osuMania_n100++;
					case 'shit': osuMania_n50++;
				}
			case 'DJMAX':
				switch(daRating.name) {
					case 'flawless': djmax_maxPerfect++;
					case 'sick': djmax_perfect++;
					case 'good': djmax_great++;
					case 'bad': djmax_good++;
					case 'shit': djmax_bad++;
				}
			case 'ITG':
				switch(daRating.name) {
					case 'flawless':
						itg_FantasticPlus++;
						itg_DP += 10;
					case 'sick':
						itg_Fantastic++;
						itg_DP += 10;
					case 'good':
						itg_Excellent++;
						itg_DP += 9;
					case 'bad':
						itg_Great++;
						itg_DP += 5;
					case 'shit':
						itg_Decent++;
						itg_DP += 2;
				}
		}

		note.ratingMod = daRating.ratingMod;
		if(!note.ratingDisabled) daRating.hits++;
		note.rating = daRating.name;
		score = isSlice() ? GameplayRules.points(difference) : daRating.score;
		if(daRating.noteSplash && !note.noteSplashData.disabled)
			spawnNoteSplashOnNote(note);

		if (judgementCounter != null) {
			// Determinar el índice del rating basado en el nombre
			var ratingIndex = -1;
			for (i in 0...ratingsData.length) {
				if (ratingsData[i] == daRating) {
					ratingIndex = i;
					break;
				}
			}

			if (ratingIndex >= 0) {
				judgementCounter.doBump(ratingIndex);
			}
		}

		// Change window border color on note hit (Windows 11 only) - Using Slushi Engine method
		#if windows
		if (ClientPrefs.data.changeWindowBorderColorWithNoteHit && !cpuControlled) {
			// Get note color from RGB shader or default arrow colors
			var noteColor:FlxColor = FlxColor.WHITE;
			var noteData:Int = note.noteData % 4;

			// Try to get color from RGB shader first
			if (note.rgbShader != null && note.rgbShader.enabled) {
				noteColor = note.rgbShader.r;
			} else {
				// Fallback to default arrow colors
				var colorArray:Array<FlxColor> = Note.getNoteColorPalette(noteData, isPixelStage);
				if (colorArray != null && colorArray.length > 0) {
					noteColor = colorArray[0]; // Use main color
				}
			}

			// Cancel any existing tween
			if (windowBorderColorTween != null) {
				windowBorderColorTween.cancel();
				windowBorderColorTween = null;
			}

			// Convert note color to RGB array
			var noteRGB:Array<Int> = [noteColor.red, noteColor.green, noteColor.blue];

			// Tween to note color using Slushi Engine interpolation method
			windowBorderColorTween = FlxTween.num(0, 1, 0.1, {
				ease: FlxEase.cubeOut,
				onComplete: function(twn:FlxTween) {
					// After reaching note color, tween back to default
					windowBorderColorTween = FlxTween.num(0, 1, 0.2, {
						ease: FlxEase.cubeInOut,
						onComplete: function(twn:FlxTween) {
							windowBorderColorTween = null;
						}
					});

					windowBorderColorTween.onUpdate = function(twn:FlxTween) {
						var interpolatedColor:Array<Int> = [];
						for (i in 0...3) {
							var newValue:Int = noteRGB[i] + Std.int((defaultBorderColor[i] - noteRGB[i]) * windowBorderColorTween.value);
							newValue = Std.int(Math.max(0, Math.min(255, newValue)));
							interpolatedColor.push(newValue);
						}
						WindowsAPI.setWindowBorderColor(interpolatedColor[0], interpolatedColor[1], interpolatedColor[2]);
					};
				}
			});

			windowBorderColorTween.onUpdate = function(twn:FlxTween) {
				var interpolatedColor:Array<Int> = [];
				for (i in 0...3) {
					var newValue:Int = defaultBorderColor[i] + Std.int((noteRGB[i] - defaultBorderColor[i]) * windowBorderColorTween.value);
					newValue = Std.int(Math.max(0, Math.min(255, newValue)));
					interpolatedColor.push(newValue);
				}
				WindowsAPI.setWindowBorderColor(interpolatedColor[0], interpolatedColor[1], interpolatedColor[2]);
			};
		}
		#end

		if(!cpuControlled) {
			songScore += score;
			if(!note.ratingDisabled)
			{
				songHits++;
				totalPlayed++;
				RecalculateRating(false);

				// Perfect Mode: Miss on anything below Sick!
				if (perfectMode && !practiceMode && daRating.name != 'flawless' && daRating.name != 'sick')
				{
					doDeathCheck(true);
				}
			}

			// Verificar si Bad o Shit rompen el combo
			if ((isSlice() || (ClientPrefs.data.badShitBreakCombo && !psychScoring())) && (daRating.name == 'bad' || daRating.name == 'shit'))
			{
				combo = 0;
				comboBreaks++; // Incrementar contador de combo breaks
				showComboBreak(); // Mostrar sprite de combo broken
			}

			if (judgementCounter != null) {
				judgementCounter.doComboBump();

				// Si es un nuevo máximo combo
				if (combo > maxCombo) {
					judgementCounter.doMaxComboBump();
				}
			}
		}

		if (!shouldRenderHitPopups())
			return;

		if (!ClientPrefs.data.comboStacking)
			clearComboGroupSprites();

		var placement:Float = getGameplaySafeX() + getGameplaySafeWidth() * 0.35;
		var uiFolder:String = "";
		var antialias:Bool = ClientPrefs.data.antialiasing;
		if (stageUI != "normal")
		{
			uiFolder = uiPrefix + "UI/";
			antialias = !isPixelStage;
		}

		if (ClientPrefs.data.popUpRating)
		{
			var showStepmaniaJudgementOnly:Bool = isStepManiaChart;
			var showRatingSprite:Bool = !showStepmaniaJudgementOnly && !ClientPrefs.data.hideHud && showRating;
			var showComboSprite:Bool = !ClientPrefs.data.hideHud && showCombo;
			var showComboDigits:Bool = !ClientPrefs.data.hideHud && showComboNum;
			if (showStepmaniaJudgementOnly)
				showStepManiaJudgement(daRating.name);
			if (!showStepmaniaJudgementOnly && !showRatingSprite && !showComboSprite && !showComboDigits)
				return;

			var useNfPopupStyle:Bool = ClientPrefs.data.nfRatingStyle;
			if (useNfPopupStyle)
				clearComboGroupSprites();

			var rating:FlxSprite = new FlxSprite();
			rating.loadGraphic(Paths.image(uiFolder + daRating.image + uiPostfix));
			rating.screenCenter();
			rating.x = placement - 40;
			rating.y -= 60;
			if (!useNfPopupStyle)
			{
				rating.acceleration.y = 550 * playbackRate * playbackRate;
				rating.velocity.y -= FlxG.random.int(140, 175) * playbackRate;
				rating.velocity.x -= FlxG.random.int(0, 10) * playbackRate;
			}

			// Configurar tamaño del rating
			if (!isPixelStage)
			{
				rating.setGraphicSize(Std.int(rating.width * 0.7));
				rating.antialiasing = antialias;
			}
			else
			{
				rating.setGraphicSize(Std.int(rating.width * daPixelZoom * 0.85));
				rating.antialiasing = false;
			}
			rating.updateHitbox();

			if (showStepmaniaJudgementOnly) {
				rating.visible = false;
			} else {
				rating.visible = showRatingSprite;
			}

			rating.x += ClientPrefs.data.comboOffset[0];
			rating.y -= ClientPrefs.data.comboOffset[1];
			if (useNfPopupStyle)
			{
				rating.scale.scale(1.16);
				rating.updateHitbox();
			}

			var comboSpr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(uiFolder + 'combo' + uiPostfix));
			comboSpr.screenCenter();
			comboSpr.x = placement;
			if (!useNfPopupStyle)
			{
				comboSpr.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
				comboSpr.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
			}

			// Configurar tamaño del combo
			if (!isPixelStage)
			{
				comboSpr.setGraphicSize(Std.int(comboSpr.width * COMBO_POPUP_SCALE));
				comboSpr.antialiasing = antialias;
			}
			else
			{
				comboSpr.setGraphicSize(Std.int(comboSpr.width * daPixelZoom * 0.72));
				comboSpr.antialiasing = false;
			}
			comboSpr.updateHitbox();

			comboSpr.visible = showComboSprite;
			comboSpr.x += ClientPrefs.data.comboOffset[2];
			comboSpr.y += 60;
			if (!useNfPopupStyle)
				comboSpr.velocity.x += FlxG.random.int(1, 10) * playbackRate;
			comboGroup.add(rating);

			var daLoop:Int = 0;
			var xThing:Float = 0;
			if (showComboSprite)
				comboGroup.add(comboSpr);

			if (ClientPrefs.data.dynamicComboDigits)
			{
				comboStr = Std.string(combo);
				digitCount = comboStr.length;
			}
			else
			{
				comboStr = Std.string(combo).lpad('0', 3);
				digitCount = 3;
			}

				var startX:Float = placement + ClientPrefs.data.comboOffset[2];
				startX += (3 - digitCount) * 21.5;

				for (i in 0...digitCount)
				{
					if (!showComboDigits)
						break;

					var digit:Int = Std.parseInt(comboStr.charAt(i));
					var numScore:FlxSprite = new FlxSprite().loadGraphic(Paths.image(uiFolder + 'num' + digit + uiPostfix));
					numScore.screenCenter();
					numScore.x = startX + (43 * i) - 90 + (ClientPrefs.data.dynamicComboDigits ? 0 : 0);
					numScore.y += 80 - ClientPrefs.data.comboOffset[3];

					if (!PlayState.isPixelStage)
						numScore.setGraphicSize(Std.int(numScore.width * COMBO_NUMBER_SCALE));
					else
						numScore.setGraphicSize(Std.int(numScore.width * daPixelZoom * 0.9));
					numScore.updateHitbox();

					if (!useNfPopupStyle)
					{
						numScore.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
						numScore.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
						numScore.velocity.x = FlxG.random.float(-5, 5) * playbackRate;
					}
					numScore.visible = showComboDigits;
					numScore.antialiasing = antialias;

					if (showComboDigits)
					{
						comboGroup.add(numScore);
					}
					if (numScore.x > xThing)
						xThing = numScore.x;

					if (useNfPopupStyle)
					{
						numScore.scale.scale(1.12);
						FlxTween.tween(numScore.scale, {x: numScore.scale.x / 1.12, y: numScore.scale.y / 1.12}, 0.12 / playbackRate, {ease: FlxEase.quadOut});
						new FlxTimer().start(Conductor.crochet * 0.0016 / playbackRate, function(_)
						{
							comboGroup.remove(numScore, true);
							numScore.destroy();
						});
					}
					else
					{
						FlxTween.tween(numScore, {alpha: 0}, 0.2 / playbackRate, {
							onComplete: function(tween:FlxTween)
							{
								comboGroup.remove(numScore, true);
								numScore.destroy();
							},
							startDelay: Conductor.crochet * 0.002 / playbackRate
						});
					}

					daLoop++;
				}
			if (!useNfPopupStyle)
				comboSpr.x = xThing + 50;

			if (useNfPopupStyle)
			{
				FlxTween.tween(rating.scale, {x: rating.scale.x / 1.16, y: rating.scale.y / 1.16}, 0.12 / playbackRate, {ease: FlxEase.quadOut});
				if (showComboSprite)
				{
					comboSpr.scale.scale(1.1);
					FlxTween.tween(comboSpr.scale, {x: comboSpr.scale.x / 1.1, y: comboSpr.scale.y / 1.1}, 0.12 / playbackRate, {ease: FlxEase.quadOut});
				}
				new FlxTimer().start(Conductor.crochet * 0.0016 / playbackRate, function(_)
				{
					comboGroup.remove(comboSpr, true);
					comboGroup.remove(rating, true);
					comboSpr.destroy();
					rating.destroy();
				});
			}
			else
			{
				FlxTween.tween(rating, {alpha: 0}, 0.2 / playbackRate, {
					startDelay: Conductor.crochet * 0.001 / playbackRate
				});

				FlxTween.tween(comboSpr, {alpha: 0}, 0.2 / playbackRate, {
					onComplete: function(tween:FlxTween)
					{
						comboGroup.remove(comboSpr, true);
						comboGroup.remove(rating, true);
						comboSpr.destroy();
						rating.destroy();
					},
					startDelay: Conductor.crochet * 0.002 / playbackRate
				});
			}
		}
	}

	private function showComboBreak():Void
	{
		if (!ClientPrefs.data.popUpRating) return;

		// Si es chart StepMania, usar el sistema SM para el miss
		if (isStepManiaChart) {
			showStepManiaJudgement('miss');
			return;
		}

		var uiFolder:String = "";
		var antialias:Bool = ClientPrefs.data.antialiasing;
		if (stageUI != "normal")
		{
			uiFolder = uiPrefix + "UI/";
			antialias = !isPixelStage;
		}

		var placement:Float = getGameplaySafeX() + getGameplaySafeWidth() * 0.35;
		var breakSprite:FlxSprite = new FlxSprite();
		// Determinar qué imagen usar
		breakSprite.loadGraphic(Paths.image(uiFolder + 'miss' + uiPostfix));

		breakSprite.screenCenter();
		breakSprite.x = placement - 40;
		breakSprite.y -= 60;
		breakSprite.acceleration.y = 550 * playbackRate * playbackRate;
		breakSprite.velocity.y -= FlxG.random.int(140, 175) * playbackRate;
		breakSprite.velocity.x -= FlxG.random.int(0, 10) * playbackRate;
		breakSprite.visible = !ClientPrefs.data.hideHud;
		breakSprite.x += ClientPrefs.data.comboOffset[0];
		breakSprite.y -= ClientPrefs.data.comboOffset[1];
		breakSprite.antialiasing = antialias;

		if (!PlayState.isPixelStage)
		{
			breakSprite.setGraphicSize(Std.int(breakSprite.width * BREAK_POPUP_SCALE));
		}
		else
		{
			breakSprite.setGraphicSize(Std.int(breakSprite.width * daPixelZoom * 0.72));
		}

		breakSprite.updateHitbox();

		if (!PlayState.isPixelStage)
		{
			breakSprite.scale.set(0.3, 0.3);
			FlxTween.tween(breakSprite.scale, {x: BREAK_POPUP_SCALE, y: BREAK_POPUP_SCALE}, 0.08, {
				ease: FlxEase.circOut
			});
		}
		else
		{
			breakSprite.scale.set(1, 1);
			FlxTween.tween(breakSprite.scale, {x: 3.8, y: 3.8}, 0.08, {
				ease: FlxEase.circOut
			});
		}

		comboGroup.add(breakSprite);

		FlxTween.tween(breakSprite, {alpha: 0}, 0.2 / playbackRate, {
			onComplete: function(tween:FlxTween)
			{
				breakSprite.destroy();
			},
			startDelay: Conductor.crochet * 0.002 / playbackRate
		});
	}

	public var strumsBlocked:Array<Bool> = [];
	private function onKeyPress(event:KeyboardEvent):Void
	{

		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);

		if (!controls.controllerMode)
		{
			#if debug
			//Prevents crash specifically on debug without needing to try catch shit
			@:privateAccess if (!FlxG.keys._keyListMap.exists(eventKey)) return;
			#end

			if(FlxG.keys.checkStatus(eventKey, JUST_PRESSED)) keyPressed(key);
		}
	}

	private function keyPressed(key:Int,ageMs:Float=0)
	{
		// Opponent Mode: Check the correct character's stunned state
		var controlledChar:Character = playOpponent ? dad : boyfriend;
		if(cpuControlled || paused || inCutscene || !startedCountdown || playerStrums == null || key < 0 || key >= playerStrums.length || strumsBlocked[key] == true || !generatedMusic || endingSong || controlledChar == null || controlledChar.stunned) return;

		// Play hitsound on key press if enabled (Keys mode)
		if (ClientPrefs.data.hitsoundType == 'Keys' && shouldUseGlobalHitsounds())
		{
			FlxG.sound.play(Paths.sound('hitsounds/' + ClientPrefs.data.hitSounds), ClientPrefs.data.hitsoundVolume).pitch = playbackRate;
		}

		// Key Viewer
		if(keyViewer != null) {
			keyViewer.keyPressed(key);
		}

		var ret:Dynamic = callOnScripts('onKeyPressPre', [key]);
		if(ret == LuaUtils.Function_Stop) return;

		// more accurate hit time for the ratings?
		var lastTime:Float = Conductor.songPosition;
		if (Conductor.songPosition >= 0 && FlxG.sound.music != null) {
			var audioPosition = FlxG.sound.music.time + Conductor.offset;
			if (Math.isFinite(audioPosition)) Conductor.songPosition = audioPosition;
		}

		if (!Math.isFinite(ageMs) || ageMs < 0) ageMs = 0;
		if (ageMs > 0 && Math.isFinite(playbackRate) && playbackRate > 0)
			Conductor.songPosition -= ageMs * playbackRate;
		presses++;
		var funnyNote:Note = findBestHitNoteForKey(key,ageMs > 0);
		if (funnyNote != null) {
			// Register note hit for TPS/NPS calculation
			lastDelta = Conductor.songPosition - funnyNote.strumTime;
			recentHits.add(Timer.stamp());
			goodNoteHit(funnyNote);
			if (backend.codename.CodenameCompat.active) for(other in notes.members.copy()) if(other!=null && other!=funnyNote && !other.isSustainNote && other.mustPress && !other.wasGoodHit && other.canBeHit && !other.blockHit && other.noteData==key && other.codenameLine!=funnyNote.codenameLine && Math.abs(other.strumTime-funnyNote.strumTime)<1 && backend.codename.CodenameRuntime.inputPlayer(other.codenameLine)==1) goodNoteHit(other);
		}
		else
		{
			if (allowedGhost()) {
				ghostPresses++;
				callOnScripts('onGhostTap', [key]);
			} else {
				emptyPresses++;
				noteMissPress(key);
			}
		}

		// Needed for the  "Just the Two of Us" achievement.
		//									- Shadow Mario
		if(!keysPressed.contains(key)) keysPressed.push(key);

		//more accurate hit time for the ratings? part 2 (Now that the calculations are done, go back to the time it was before for not causing a note stutter)
		Conductor.songPosition = lastTime;

		var spr:StrumNote = playerStrums.members[key];
		if(strumsBlocked[key] != true && spr != null && (spr.animation.curAnim == null || spr.animation.curAnim.name != 'confirm'))
		{
			spr.playAnim('pressed');
			spr.resetAnim = 0;
		}
		callOnScripts('onKeyPress', [key]);
	}

	public static function sortHitNotes(a:Note, b:Note):Int
	{
		if (a.lowPriority && !b.lowPriority)
			return 1;
		else if (!a.lowPriority && b.lowPriority)
			return -1;

		return FlxSort.byValues(FlxSort.ASCENDING, a.strumTime, b.strumTime);
	}

	private function onKeyRelease(event:KeyboardEvent):Void
	{
		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);
		if(!controls.controllerMode && key > -1) keyReleased(key);
	}

	private function keyReleased(key:Int)
	{
		if(cpuControlled || !startedCountdown || paused || playerStrums == null || key < 0 || key >= playerStrums.length) return;

		// Key Viewer
		if(keyViewer != null) {
			keyViewer.keyReleased(key);
		}

		var ret:Dynamic = callOnScripts('onKeyReleasePre', [key]);
		if(ret == LuaUtils.Function_Stop) return;

		var spr:StrumNote = playerStrums.members[key];
		if(spr != null)
		{
			spr.playAnim('static');
			spr.resetAnim = 0;
		}

		// Marcar tecla como no presionada
		if(key >= 0 && key < keysHeld.length)
			keysHeld[key] = false;

		callOnScripts('onKeyRelease', [key]);
	}

	public static function getKeyFromEvent(arr:Array<String>, key:FlxKey):Int
	{
		if(key != NONE)
		{
			for (i in 0...arr.length)
			{
				var note:Array<FlxKey> = Controls.instance != null ? Controls.instance.getKeyboardBind(arr[i]) : null;
				if (note != null)
					for (noteKey in note)
						if(key == noteKey)
							return i;
			}
		}
		return -1;
	}

	private function hasExtraMobileButtonID(button:TouchButton):Bool
	{
		for (id in button.IDs)
			if (id.toString().startsWith("EXTRA"))
				return true;
		return false;
	}

	#if android
	var taps = new mobile.input.QuickTapQueue();

	function clearTouchQueues():Void {
		taps.clear();
		extraInput.clear();
	}

	function acceptsTaps():Bool {
		return FlxG.state == this && subState == null && !paused && !cpuControlled && startedCountdown
			&& !endingSong && !inCutscene && !isDead && !transitioning && Std.isOfType(mobileControls, mobile.objects.Hitbox)
			&& mobileControls.instance != null
			&& mobileControls.instance.visible && mobileControls.instance.active;
	}

	function rememberTouch(event:openfl.events.TouchEvent):Void {
		if (!acceptsTaps()) { clearTouchQueues(); return; }
		var touch = FlxG.touches.getByID(event.touchPointID);
		var box:mobile.objects.Hitbox = cast mobileControls;
		// An off-lane begin also invalidates a stale entry for a recycled touch ID.
		var now = Timer.stamp();
		var lane = touch == null ? -1 : box.laneAt(touch);
		taps.begin(event.touchPointID, lane, now);
		extraInput.queue.begin(event.touchPointID, touch == null || lane >= 0 ? -1 : box.extraAt(touch), now);
	}

	function finishTouch(event:openfl.events.TouchEvent):Void {
		if (!acceptsTaps()) { clearTouchQueues(); return; }
		taps.end(event.touchPointID);
		extraInput.queue.end(event.touchPointID);
	}

	function replayTap(lane:Int,age:Float):Void {
		if (!acceptsTaps() || lane < 0 || lane >= keysArray.length) return;
		recoveredNotes++;
		lastReplayMs = age;
		callOnScripts('onButtonPressPre',[lane]);
		if (!acceptsTaps()) return;
		keyPressed(lane,age);
		if (!acceptsTaps()) return;
		callOnScripts('onButtonPress',[lane]);
		if (!acceptsTaps()) return;
		// A second finger can tap the same lane during a sustained hold.
		var mobileLane:MobileInputID = lane; // NOTE_LEFT through NOTE_RIGHT are 0...4.
		if (!controls.pressed(keysArray[lane]) && !mobileControls.instance.buttonPressed(mobileLane)) {
			callOnScripts('onButtonReleasePre',[lane]);
			if (!acceptsTaps()) return;
			keyReleased(lane);
			if (acceptsTaps()) callOnScripts('onButtonRelease',[lane]);
		}
	}
	#end

	private function onButtonPress(button:TouchButton):Void
	{
		if (hasExtraMobileButtonID(button))
			return;

		var buttonCode:Int = (button.IDs[0].toString().startsWith('NOTE')) ? button.IDs[0] : button.IDs[1];
		callOnScripts('onButtonPressPre', [buttonCode]);
		if (button.justPressed || button.repeatTouchPresses) keyPressed(buttonCode);
		callOnScripts('onButtonPress', [buttonCode]);
	}

	private function onButtonRelease(button:TouchButton):Void
	{
		if (hasExtraMobileButtonID(button))
			return;

		var buttonCode:Int = (button.IDs[0].toString().startsWith('NOTE')) ? button.IDs[0] : button.IDs[1];
		callOnScripts('onButtonReleasePre', [buttonCode]);
		if(buttonCode > -1) keyReleased(buttonCode);
		callOnScripts('onButtonRelease', [buttonCode]);
	}

	// Hold notes
	private function keysCheck():Void
	{
		backend.codename.CodenameRuntime.updateInputs(this);
		var anyPressed:Bool = false;
		var anyHeld:Bool = false;
		var anyReleased:Bool = false;
		for (i in 0...keysArray.length)
		{
			var key:String = keysArray[i];

			// Fix para Android: Verificar tanto controles de teclado como móviles
			var isHeld:Bool = controls.pressed(key);
			var isPressed:Bool = controls.justPressed(key);
			var isReleased:Bool = controls.justReleased(key);

			// En Android, también verificar el estado de los botones móviles
			#if mobile
			if (mobileControls != null && mobileControls.instance != null)
			{
				var mobileButtonID:MobileInputID = switch(i) {
					case 0: MobileInputID.NOTE_LEFT;
					case 1: MobileInputID.NOTE_DOWN;
					case 2: MobileInputID.NOTE_UP;
					case 3: MobileInputID.NOTE_RIGHT;
					default: MobileInputID.NONE;
				};

				if (mobileButtonID != MobileInputID.NONE)
				{
					// Si el botón móvil está presionado, marcar como held
					if (mobileControls.instance.buttonPressed(mobileButtonID))
						isHeld = true;
					if (mobileControls.instance.buttonJustPressed(mobileButtonID))
						isPressed = true;
					if (mobileControls.instance.buttonJustReleased(mobileButtonID))
						isReleased = true;
				}
			}
			#end

			inputHoldStates[i] = isHeld;
			inputPressStates[i] = isPressed;
			inputReleaseStates[i] = isReleased;
			if (isHeld) anyHeld = true;
			if (isPressed) anyPressed = true;
			if (isReleased) anyReleased = true;

			// Actualizar estado de teclas presionadas
			if(i < keysHeld.length)
				keysHeld[i] = isHeld;
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if(controls.controllerMode && anyPressed)
			for (i in 0...inputPressStates.length)
				if(inputPressStates[i] && strumsBlocked[i] != true
					#if mobile
					&& controls.gamepadNoteJustPressed(keysArray[i])
					#end
				)
					keyPressed(i);

		// Opponent Mode: Check the correct character's stunned state
		var controlledChar:Character = playOpponent ? dad : boyfriend;
		if (startedCountdown && !inCutscene && controlledChar != null && !controlledChar.stunned && generatedMusic)
		{
			if (notes.length > 0) {
				for (n in notes) { // I can't do a filter here, that's kinda awesome
					var canHit:Bool = (n != null && !strumsBlocked[n.noteData] && n.canBeHit
						&& n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit);

					if (guitarHeroSustains || isSlice())
						canHit = canHit && n.parent != null && n.parent.wasGoodHit;

					if (canHit && n.isSustainNote) {
						var released:Bool = !backend.codename.CodenameRuntime.held(n,inputHoldStates[n.noteData]);

						if (!released)
							goodNoteHit(n);
					}
				}
			}

			// Only dance when no keys are held
			if (!anyHeld || endingSong)
				playerDance();

			#if ACHIEVEMENTS_ALLOWED
			else checkForAchievement(['oversinging']);
			#end
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if((controls.controllerMode || strumsBlocked.contains(true)) && anyReleased)
			for (i in 0...inputReleaseStates.length)
				if(inputReleaseStates[i] || strumsBlocked[i] == true)
					keyReleased(i);
	}

	inline function dinerUnscored(note:Note):Bool
		return diner != null && note != null && note.noteType == 'non_scoreable';

	function noteMiss(daNote:Note):Void
	{
		if (dinerUnscored(daNote)) return;
		notes.forEachAlive(function(note:Note) {
			if (daNote != note && daNote.mustPress && daNote.codenameLine == note.codenameLine && daNote.gfLane == note.gfLane && daNote.mustPress == note.mustPress && daNote.noteData == note.noteData && daNote.isSustainNote == note.isSustainNote && Math.abs(daNote.strumTime - note.strumTime) < 1) {
				invalidateNote(note);
			}
		});

		// A mod can remove the sustain head or the last segment before a miss.
		var head = daNote.isSustainNote && daNote.parent != null ? daNote.parent : daNote;
		var end:Note = head.tail != null && head.tail.length > 0 ? head.tail[head.tail.length - 1] : null;
		var shouldApplyMiss = true;
		if (daNote.isSustainNote && daNote.parent != null) {
			shouldApplyMiss = !head.holdMissed;
			if (shouldApplyMiss) {
				head.holdMissed = true;
				missedHoldEndTime = end != null && Math.isFinite(end.strumTime) ? end.strumTime : daNote.strumTime;
				missedHoldParent = head;
			}
		}
		if (end != null && end.extraData != null && end.extraData['holdSplash'] != null)
			end.extraData['holdSplash'].visible = false;

		if (shouldApplyMiss && !(isSlice() && daNote.isSustainNote)) {
			emitSongEvent('NOTE_MISS',0,daNote);
			noteMissCommon(daNote.noteData, daNote, true);
		}

		var noteIndex:Int = notes.members.indexOf(daNote);
		stagesFunc(function(stage:BaseStage) stage.noteMiss(daNote));
		var result:Dynamic = callOnLuas('noteMiss', [noteIndex, daNote.noteData, daNote.noteType, daNote.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
			callOnHScript('noteMiss', [daNote]);
	}

	function noteMissPress(direction:Int = 1):Void //You pressed a key when there was no notes to press for this key
	{
		if(allowedGhost()) return;

		if (isSlice()) {
			health -= 0.08 * healthLoss;
			songScore -= 10;
			setNoteVocalVolume(null,0);
			updateScore(true);
		} else noteMissCommon(direction);
		FlxG.sound.play(Paths.soundRandom('missnote', 1, 3), FlxG.random.float(0.1, 0.2));
		stagesFunc(function(stage:BaseStage) stage.noteMissPress(direction));
		callOnScripts('noteMissPress', [direction]);
	}

	function noteMissCommon(direction:Int, note:Note = null, playAnim:Bool = true)
	{
		// score and data
		var subtract:Float = pressMissDamage;
		if(note != null) subtract = note.missHealth;

		// GUITAR HERO SUSTAIN CHECK LOL!!!!
		if (note != null && guitarHeroSustains && note.parent == null) {
			if(note.tail != null && note.tail.length > 0) {
				note.alpha = 0.35;
				for(childNote in note.tail) {
					if (childNote == null) continue;
					childNote.alpha = note.alpha;
					childNote.missed = true;
					childNote.canBeHit = false;
					childNote.ignoreNote = true;
					childNote.tooLate = true;
				}
				note.missed = true;
				note.canBeHit = false;

				//subtract += 0.385; // you take more damage if playing with this gameplay changer enabled.
				// i mean its fair :p -Crow
				subtract *= note.tail.length + 1;
				// i think it would be fair if damage multiplied based on how long the sustain is -[REDACTED]
			}

			if (note.missed)
				return;
		}
		if (note != null && guitarHeroSustains && note.parent != null && note.isSustainNote) {
			if (note.missed)
				return;

			var parentNote:Note = note.parent;
			if (parentNote.wasGoodHit && parentNote.tail != null && parentNote.tail.length > 0) {
				for (child in parentNote.tail) if (child != null && child != note) {
					child.missed = true;
					child.canBeHit = false;
					child.ignoreNote = true;
					child.tooLate = true;
				}
			}
		}

		if(instakillOnMiss)
		{
			backend.SongAudioPlayback.setVolume(vocalTracks(), 0);
			doDeathCheck(true);
		}

		var lastCombo:Int = combo;
		combo = 0;
		comboBreaks++; // Incrementar contador de combo breaks
		showComboBreak(); // Mostrar sprite de miss/combo broken

		health -= (isSlice() ? 0.08 : subtract) * healthLoss;
		songScore -= isSlice() ? 100 : 10;
		if(!endingSong) songMisses++;
		totalPlayed++;

		// Registrar miss solo en el sistema de accuracy activo
		switch (accuracyName())
		{
			case 'Wife3':
				wife3Scores.push(-8.0);
				wife3ScoreTotal -= 8.0;
			case 'Psych':
				totalNotesHit += 0;
			case 'Simple':
				// No requiere contador adicional en miss.
			case 'osu!mania':
				osuMania_nMiss++;
			case 'DJMAX':
				djmax_miss++;
				djmax_combo = 0;
			case 'ITG':
				itg_Miss++;
				itg_DP -= 12;
		}

		RecalculateRating(true);
		if (judgementCounter != null) {
			judgementCounter.doMissBump();
		}

		if (playAnim)
		{
			var char:Character = playOpponent ? dad : boyfriend;
			if ((note != null && note.gfNote) || (SONG.notes[curSection] != null && SONG.notes[curSection].gfSection)) {
				char = gf;
			}

			if (diner != null && note != null && char != gf && !note.noMissAnimation
				&& diner.sing(note,!playOpponent,singAnimations[Std.int(Math.abs(direction)) % singAnimations.length] + 'miss',true))
				char = null;

			if(char != null && (note == null || !note.noMissAnimation) && char.hasMissAnimations)
			{
				var postfix:String = '';
				if(note != null) postfix = note.animSuffix;

				var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, direction)))] + 'miss' + postfix;
				char.playAnim(animToPlay, true);

				if(char != gf && lastCombo > 5 && gf != null && gf.hasAnimation('sad'))
				{
					gf.playAnim('sad');
					gf.specialAnim = true;
				}
			}
		}
		setNoteVocalVolume(note, 0);
	}

	function opponentNoteHit(note:Note):Void
	{
		// Opponent Mode: Update the correct character's holdTimer
		var opponentChar:Character = playOpponent ? boyfriend : dad;
		var needsNoteIndex:Bool = false;
		#if LUA_ALLOWED
		needsNoteIndex = needsNoteIndex || (luaArray != null && luaArray.length > 0);
		#end
		#if HSCRIPT_ALLOWED
		needsNoteIndex = needsNoteIndex || (hscriptArray != null && hscriptArray.length > 0);
		#end
		var noteIndex:Int = needsNoteIndex ? notes.members.indexOf(note) : -1;

		var result:Dynamic = callOnLuas('opponentNoteHitPre', [noteIndex, Math.abs(note.noteData), note.noteType, note.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) result = callOnHScript('opponentNoteHitPre', [note]);

		if(result == LuaUtils.Function_Stop) return;
		if(backend.codename.CodenameRuntime.hit(this,note)) note.noAnimation=true;

		if (songName != 'tutorial')
			camZooming = true;

		// Opponent Mode: Invert characters (boyfriend is controlled by AI)
		var characterToAnimate:Character = playOpponent ? boyfriend : dad;

		var cheerPlayed = backend.PSliceNoteAnimations.tryCheer(note, note.gfNote ? gf : characterToAnimate);
		if(!cheerPlayed && note.codenameLine<0 && note.noteType == 'Hey!' && characterToAnimate.hasAnimation('hey'))
		{
			characterToAnimate.playAnim('hey', true);
			characterToAnimate.specialAnim = true;
			characterToAnimate.heyTimer = 0.6;
		}
		else if(!cheerPlayed && !note.noAnimation)
		{
			var char:Character = playOpponent ? boyfriend : dad;
			var animToPlay = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length - 1, note.noteData)))] + note.animSuffix;
			if (note.gfNote) char = gf;
			if (diner != null && diner.sing(note,playOpponent,animToPlay)) char = null;

			if (char != null)
			{
				var canPlay = true;

				if (note.isSustainNote)
				{
					var holdAnim = animToPlay + '-hold';
					if (char.animation.exists(holdAnim))
						animToPlay = holdAnim;

					if (char.getAnimationName() == animToPlay)
						canPlay = false;
				}

				if (canPlay)
					char.playAnim(animToPlay, true);

				char.holdTimer = 0;
			}
		}

		setNoteVocalVolume(note, 1);
		if(note.codenameLine<0) strumPlayAnim(true, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
		note.hitByOpponent = true;

		if (opponentDrain && !practiceMode && !stagePreviewMode && !paused && !isDead
			&& !startingSong && !endingSong && !inCutscene && note.exists && !note.mustPress
			&& !note.ignoreNote && !note.hitCausesMiss && !note.isSustainNote && !note.gfNote && !note.gfLane && !dinerUnscored(note))
		{
			var next = healthDrain.apply(health, OPPONENT_DRAIN_FLOOR, note.hitHealth, healthLoss,
				opponentDrainStrength, note.strumTime, opponentDrainSingleChord);
			if (next < health) health = next;
		}

		emitSongEvent('NOTE_HIT',0,note,true);
		stagesFunc(function(stage:BaseStage) stage.opponentNoteHit(note));
		var result:Dynamic = callOnLuas('opponentNoteHit', [noteIndex, Math.abs(note.noteData), note.noteType, note.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('opponentNoteHit', [note]);

		spawnHoldSplashOnNote(note);

		// Marcar como buena para permitir el clip/aplanado de sustains
		note.wasGoodHit = true;

		// No invalida cabezas de sustain inmediatamente para que se achaten visualmente como las del jugador
		if (!note.isSustainNote)
			invalidateNote(note);
	}

	var notesInHitPre:Map<Note, Bool> = new Map<Note, Bool>();

	public function goodNoteHit(note:Note):Void
	{
		// Opponent Mode: Update the correct character's holdTimer
		var playerChar:Character = playOpponent ? dad : boyfriend;

		if(note == null || note.wasGoodHit || notesInHitPre.exists(note)) return;
		if(cpuControlled && note.ignoreNote) return;

		var isSus:Bool = note.isSustainNote; //GET OUT OF MY HEAD, GET OUT OF MY HEAD, GET OUT OF MY HEAD
		var leData:Int = Math.round(Math.abs(note.noteData));
		var leType:String = note.noteType;
		var noteIndex:Int = notes.members.indexOf(note);
		var profileHit:Bool = shouldTraceGameplayPerformance();
		var hitStart:Float = profileHit ? Timer.stamp() : 0;
		var hitLast:Float = hitStart;
		var preScriptsMS:Float = 0;
		var hitSoundMS:Float = 0;
		var charAnimMS:Float = 0;
		var strumAnimMS:Float = 0;
		var popupScoreMS:Float = 0;
		var commonBodyMS:Float = 0;
		var postScriptsMS:Float = 0;
		var invalidateMS:Float = 0;

		var result:Dynamic = null;
		notesInHitPre.set(note, true);
		try {
			result = callOnLuas('goodNoteHitPre', [noteIndex, leData, leType, isSus]);
			if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) result = callOnHScript('goodNoteHitPre', [note]);
			if(result != LuaUtils.Function_Stop && backend.codename.CodenameRuntime.hit(this,note)) note.noAnimation=true;
		} catch (e:Dynamic) {
			notesInHitPre.remove(note);
			throw e;
		}
		notesInHitPre.remove(note);
		if (profileHit)
		{
			var now:Float = Timer.stamp();
			preScriptsMS = (now - hitLast) * 1000;
			hitLast = now;
		}

		if(result == LuaUtils.Function_Stop) return;
		note.wasGoodHit = true;

		// Play hitsound if enabled (Notes mode) - only for normal notes, not sustains
		if (!note.isSustainNote && ClientPrefs.data.hitsoundType == 'Notes' && shouldUseGlobalHitsounds())
			FlxG.sound.play(Paths.sound('hitsounds/' + ClientPrefs.data.hitSounds), ClientPrefs.data.hitsoundVolume);
		if (profileHit)
		{
			var now:Float = Timer.stamp();
			hitSoundMS = (now - hitLast) * 1000;
			hitLast = now;
		}

		if(!note.hitCausesMiss) //Common notes
		{
			var commonStart:Float = profileHit ? Timer.stamp() : 0;
			if (!note.noAnimation)
			{
				var animToPlay = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length - 1, note.noteData)))] + note.animSuffix;
				var char:Character = playOpponent ? dad : boyfriend;
				var animCheck:String = 'hey';
				if (note.gfNote)
				{
					char = gf;
					animCheck = 'cheer';
				}

				if (diner != null && diner.sing(note,!playOpponent,animToPlay)) char = null;
				if (char != null && !backend.PSliceNoteAnimations.tryCheer(note, char))
				{
					var canPlay = true;

					if (note.isSustainNote)
					{
						var holdAnim = animToPlay + '-hold';
						if (char.animation.exists(holdAnim))
							animToPlay = holdAnim;

						if (char.getAnimationName() == animToPlay)
							canPlay = false;
					}

					if (canPlay)
						char.playAnim(animToPlay, true);

					char.holdTimer = 0;

					if (note.noteType == 'Hey!' && char.hasAnimation(animCheck))
					{
						char.playAnim(animCheck, true);
						char.specialAnim = true;
						char.heyTimer = 0.6;
					}
				}
			}
			if (profileHit)
			{
				var now:Float = Timer.stamp();
				charAnimMS = (now - hitLast) * 1000;
				hitLast = now;
			}

			if(!cpuControlled)
			{
				var spr = backend.codename.CodenameRuntime.receptor(this,note);
				if(spr != null) spr.playAnim('confirm', true);
			}
			else
			{
				if(note.codenameLine<0) strumPlayAnim(false, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);

				// Registrar tecla en KeyViewer cuando está en botplay (solo notas no-sustain)
				if(keyViewer != null && !note.isSustainNote) {
					var keyIndex:Int = note.noteData % 4;
					keyViewer.keyPressed(keyIndex);
					// Programar release automático después de un corto tiempo usando un timer reutilizable
					if(botplayKeyReleaseTimers[keyIndex] != null)
					{
						botplayKeyReleaseTimers[keyIndex].cancel();
						botplayKeyReleaseTimers[keyIndex] = null;
					}
					botplayKeyReleaseTimers[keyIndex] = new FlxTimer().start(0.1, function(tmr:FlxTimer) {
						if(keyViewer != null) keyViewer.keyReleased(keyIndex);
						botplayKeyReleaseTimers[keyIndex] = null;
					});
				}
			}
			if (profileHit)
			{
				var now:Float = Timer.stamp();
				strumAnimMS = (now - hitLast) * 1000;
				hitLast = now;
			}
			setNoteVocalVolume(note, 1);

			var scoreable = !dinerUnscored(note);
			if (scoreable && !note.isSustainNote)
			{
				combo++;
				if(!isSlice() && combo > maxCombo) maxCombo = combo;
				if(combo > 10000000) combo = 10000000;

				// DJMAX combo tracking
				djmax_combo++;
				if(djmax_combo > djmax_maxCombo) djmax_maxCombo = djmax_combo;

				popUpScore(note);
				if (isSlice()) {
					if (combo > maxCombo) maxCombo = combo;
					if (!cpuControlled && note.sustainLength > 0)
						previewHolds.start(note.noteData,Math.max(note.strumTime,Conductor.songPosition),note.strumTime+note.sustainLength);
				}
				if (profileHit)
				{
					var now:Float = Timer.stamp();
					popupScoreMS = (now - hitLast) * 1000;
					hitLast = now;
				}
			}
			var gainHealth:Bool = true; // prevent health gain, *if* sustains are treated as a singular note
			if (guitarHeroSustains && note.isSustainNote) gainHealth = false;
			if (isSlice()) {
				if (scoreable && !note.isSustainNote && !cpuControlled) {
					var delta = GameplayRules.health(['flawless','sick','good','bad','shit'].indexOf(note.rating));
					health += delta * (delta < 0 ? healthLoss : healthGain);
				}
			} else if (scoreable && gainHealth) health += note.hitHealth * healthGain;
			if (profileHit)
			{
				hitLast = Timer.stamp();
				commonBodyMS = (hitLast - commonStart) * 1000;
			}

		}
		else //Notes that count as a miss if you hit them (Hurt notes for example)
		{
			if(!note.noMissAnimation)
			{
				switch(note.noteType)
				{
					case 'Hurt Note':
						if(boyfriend.hasAnimation('hurt'))
						{
							boyfriend.playAnim('hurt', true);
							boyfriend.specialAnim = true;
						}
				}
			}

			noteMiss(note);
			if(!note.noteSplashData.disabled && !note.isSustainNote) spawnNoteSplashOnNote(note);
			if (profileHit)
			{
				var now:Float = Timer.stamp();
				commonBodyMS = (now - hitLast) * 1000;
				hitLast = now;
			}
		}

		if (!note.hitCausesMiss) emitSongEvent('NOTE_HIT',0,note);
		stagesFunc(function(stage:BaseStage) stage.goodNoteHit(note));
		var result:Dynamic = callOnLuas('goodNoteHit', [noteIndex, note.noteData, note.noteType, note.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('goodNoteHit', [note]);
		spawnHoldSplashOnNote(note);
		if (profileHit)
		{
			var now:Float = Timer.stamp();
			postScriptsMS = (now - hitLast) * 1000;
			hitLast = now;
		}

		// Guardar nota en el replay (solo si no estamos en modo replay)
		if(!note.isSustainNote) invalidateNote(note);
		if (profileHit)
		{
			var now:Float = Timer.stamp();
			invalidateMS = (now - hitLast) * 1000;
			var totalMS:Float = (now - hitStart) * 1000;
			if (totalMS >= PERF_TRACE_HIT_MS)
			{
				gameplayPerfSlowHits++;
				trace('[HIT PERF] total=' + FlxStringUtil.formatMoney(totalMS, false, true) + 'ms pre=' + FlxStringUtil.formatMoney(preScriptsMS, false, true) + ' hitSound=' + FlxStringUtil.formatMoney(hitSoundMS, false, true) + ' char=' + FlxStringUtil.formatMoney(charAnimMS, false, true) + ' strum=' + FlxStringUtil.formatMoney(strumAnimMS, false, true) + ' popup=' + FlxStringUtil.formatMoney(popupScoreMS, false, true) + ' common=' + FlxStringUtil.formatMoney(commonBodyMS, false, true) + ' post=' + FlxStringUtil.formatMoney(postScriptsMS, false, true) + ' invalidate=' + FlxStringUtil.formatMoney(invalidateMS, false, true) + ' note=' + leData + ' type="' + leType + '" sus=' + isSus + ' fps=' + (Main.fpsVar != null ? Main.fpsVar.currentFPS : 0) + ' combo=' + combo);
			}
		}
	}

	public function invalidateNote(note:Note):Void {
		//if(!ClientPrefs.data.lowQuality || !cpuControlled) note.kill();
		notes.remove(note, true);
		note.destroy();
	}

	public function spawnHoldSplashOnNote(note:Note) {
		if (!shouldSpawnHoldSplashFor(note)) return;

		if (note != null) {
			var strum:StrumNote = (note.mustPress ? playerStrums : opponentStrums).members[note.noteData];
			if(strum != null && note.tail.length > 1)
				spawnHoldSplash(note);
		}
	}

	public function spawnHoldSplash(note:Note) {
		if (!shouldSpawnHoldSplashFor(note)) return;

		var end:Note = note.isSustainNote ? note.parent.tail[note.parent.tail.length - 1] : note.tail[note.tail.length - 1];
		var splash:SustainSplash = grpHoldSplashes.recycle(SustainSplash);
		splash.setupSusSplash((note.mustPress ? playerStrums : opponentStrums).members[note.noteData], note, playbackRate);
		grpHoldSplashes.add(end.noteHoldSplash = splash);
	}

	public function spawnNoteSplashOnNote(note:Note) {
		// No mostrar splashes en niveles de StepMania NotITG
		if(curStage == 'notitg') return;
		#if mobile
		if(ClientPrefs.data.lowQuality || ClientPrefs.data.splashAlpha <= 0) return;
		#end

		if(note != null) {
			var strum:StrumNote = playerStrums.members[note.noteData];
			if(strum != null)
				spawnNoteSplash(strum.x, strum.y, note.noteData, note, strum);
		}
	}

	public function spawnNoteSplash(x:Float = 0, y:Float = 0, ?data:Int = 0, ?note:Note, ?strum:StrumNote) {
		// No mostrar splashes en niveles de StepMania NotITG
		if(curStage == 'notitg') return;

		var splash:NoteSplash = grpNoteSplashes.recycle(NoteSplash);
		splash.babyArrow = strum;
		splash.spawnSplashNote(x, y, data, note);
		grpNoteSplashes.add(splash);
	}

	override function destroy() {
		emitSongEvent('DESTROY');
		#if (HSCRIPT_ALLOWED && MODS_ALLOWED)
		if (songClass != null) { songClass.destroy(); songClass = null; }
		#end
		if (customTimeline != null) customTimeline.clear();
		vsliceEvents.destroy();
		#if android
		FlxG.stage.removeEventListener(openfl.events.TouchEvent.TOUCH_BEGIN, rememberTouch);
		FlxG.stage.removeEventListener(openfl.events.TouchEvent.TOUCH_END, finishTouch);
		clearTouchQueues();
		#end
		#if SEREIN_3D unload3DScene(); #end
		#if HSCRIPT_ALLOWED backend.codename.CodenameScripting.endGameplay(); #end
		// Limpiar todos los videos de Lua
		#if LUA_ALLOWED
		psychlua.LuaVideo.clearAll();
		#end

		// Restaurar el estado original de la ventana al salir de PlayState
		if (windowResizedByScript) {
			#if windows
			// Restaurar manualmente la ventana a 1280x720 centrada
			var window = openfl.Lib.application.window;
			FlxG.resizeWindow(1280, 720);
			window.y = Math.floor((openfl.system.Capabilities.screenResolutionY / 2) - (720 / 2));
			window.x = Math.floor((openfl.system.Capabilities.screenResolutionX / 2) - (1280 / 2));

			FlxG.scaleMode = new flixel.system.scaleModes.RatioScaleMode();
			#end
		}

		if (psychlua.CustomSubstate.instance != null)
		{
			closeSubState();
			resetSubState();
		}

		if (endCountdownText != null) {
			remove(endCountdownText);
			endCountdownText.destroy();
			endCountdownText = null;
		}
		if (breakTimerHud != null) {
			breakTimerHud.destroyFrom(this);
			breakTimerHud = null;
		}
		if (stepmaniaHud != null) {
			stepmaniaHud.destroyFrom(this, uiGroup);
			stepmaniaHud = null;
		}
		destroyGameplayRuntimeBridge();
		#if MODCHARTS_NOTITG_ALLOWED
		if (modchartInitCallback != null)
		{
			FlxG.signals.postUpdate.remove(modchartInitCallback);
			modchartInitCallback = null;
		}
		destroyModchartDebugOverlay();
		#end
		for (i in 0...botplayKeyReleaseTimers.length)
		{
			if (botplayKeyReleaseTimers[i] != null)
			{
				botplayKeyReleaseTimers[i].cancel();
				botplayKeyReleaseTimers[i] = null;
			}
		}

		#if LUA_ALLOWED
		var luaScripts = luaArray != null ? luaArray.copy() : [];
		for (lua in luaScripts)
		{
			if (lua != null)
			{
				if (!lua.closed)
					lua.call('onDestroy', []);
				lua.stop();
			}
		}
		luaArray = [];
		FunkinLua.customFunctions.clear();
		#end

		#if HSCRIPT_ALLOWED
		// Destroy all HScript arrays
		var hscriptScripts = hscriptArray != null ? hscriptArray.copy() : [];
		for (script in hscriptScripts)
			if(script != null)
			{
				if(script.exists('onDestroy')) script.call('onDestroy');
				script.destroy();
			}
		hscriptArray = [];
		#end
		stagesFunc(function(stage:BaseStage) stage.destroy());

		#if VIDEOS_ALLOWED
		if(videoCutscene != null)
		{
			videoCutscene.destroy();
			videoCutscene = null;
		}
		#end

		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		FlxG.camera.setFilters([]);

		#if FLX_PITCH if (FlxG.sound.music != null) FlxG.sound.music.pitch = 1; #end
		FlxG.animationTimeScale = 1;

		Note.globalRgbShaders = [];
		backend.NoteTypesConfig.clearNoteTypesData();

		NoteSplash.configs.clear();
		NoteSplash.clearCache();

		// Limpiar Manager de modchart
		#if MODCHARTS_NOTITG_ALLOWED
		if (modchart.Manager.instance != null) {
			var manager = modchart.Manager.instance;
			remove(manager, true);
			manager.destroy();
			modchart.Manager.instance = null;
		}
		#end

		if (Main.fpsVar != null) {
			Main.fpsVar.modAuthor = "";
			// Resetear estadísticas de scripts
			Main.fpsVar.luaScriptsLoaded = 0;
			Main.fpsVar.luaScriptsFailed = 0;
			Main.fpsVar.hscriptsLoaded = 0;
			Main.fpsVar.hscriptsFailed = 0;
		}

	// Limpiar botón de pausa
	pauseButton = null; // The native touchPad owns and destroys its pause button.

		for (track in backend.SongAudioPlayback.unique(vocalTracks()))
		{
			track.stop();
			FlxG.sound.list.remove(track);
			track.destroy();
		}
		vocals = opponentVocals = girlfriendVocals = null;
		extraPlayer.resize(0); extraOpponent.resize(0);

	serein.scripting.ScriptDiagnostics.session.profiling = false;
	serein.scripting.ScriptDiagnostics.session.clear();
	instance = null;
	syncSuspended = true;
	FlxG.signals.preUpdate.remove(checkForResync);
	Conductor.clearBPMChanges();

	super.destroy();
	songStreams.dispose();

		backend.codename.CodenameRuntime.clear();
		#if HSCRIPT_ALLOWED backend.codename.CodenameCompat.scriptLines=null; #end
	}	var lastStepHit:Int = -1;
	override function stepHit()
	{
		super.stepHit();

		if(curStep == lastStepHit) {
			return;
		}

	lastStepHit = curStep;
	setOnScripts('curStep', curStep);
	callOnScripts('onStepHit');
	emitSongEvent('SONG_STEP_HIT');
}	var lastBeatHit:Int = -1;

	override function beatHit()
	{
		if(lastBeatHit >= curBeat) {
			//trace('BEAT HIT: ' + curBeat + ', LAST HIT: ' + lastBeatHit);
			return;
		}

		if (generatedMusic)
			notes.sort(FlxSort.byY, ClientPrefs.data.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING);

		if (ClientPrefs.data.iconBounceType == 'Default')
		{
			if (iconP1.allowBop) iconP1.scale.set(1.2 * iconP1.baseSize, 1.2 * iconP1.baseSize);
			if (iconP2.allowBop) iconP2.scale.set(1.2 * iconP2.baseSize, 1.2 * iconP2.baseSize);
			iconGF.scale.set(1.2, 1.2);

			iconP1.updateHitbox();
			iconP2.updateHitbox();
			iconGF.updateHitbox();
		}

		if (ClientPrefs.data.iconBounceType == 'NF')
		{
			// Taken from NovaFlare Engine
			if (iconP1.allowBop) iconP1.scale.set(1.3 * iconP1.baseSize, 1.3 * iconP1.baseSize);
			if (iconP2.allowBop) iconP2.scale.set(1.3 * iconP2.baseSize, 1.3 * iconP2.baseSize);
			iconGF.scale.set(1.3, 1.3);

			iconP1.updateHitbox();
			iconP2.updateHitbox();
			iconGF.updateHitbox();
		}

		// Taken from Psych Engine 0.4.2
		if (ClientPrefs.data.iconBounceType == 'Old')
		{
			if (iconP1.allowBop) iconP1.setGraphicSize(Std.int(iconP1.width + 30));
			if (iconP2.allowBop) iconP2.setGraphicSize(Std.int(iconP2.width + 30));
			iconGF.setGraphicSize(Std.int(iconGF.width + 30));

			iconP1.updateHitbox();
			iconP2.updateHitbox();
			iconGF.updateHitbox();
		}

		if (ClientPrefs.data.iconBounceType == 'D&B')
		{
			animateIcons(); // Taken from older of Plus Engine
		}

		characterBopper(curBeat);

		doTimeBump();
		doVerBump();

		// Animar flechas NotITG en el beat
		animateNotITGArrows();

		super.beatHit();

		for (dancer in stageDancers) {
			if (!dancer.sprite.exists || !dancer.sprite.visible || !dancer.sprite.active) continue;
			var clip = serein.timing.DanceBeat.clip(curBeat, dancer.every, dancer.alternate, dancer.first);
			if (clip != null) playStageClip(dancer.sprite, clip);
		}
		lastBeatHit = curBeat;

		setOnScripts('curBeat', curBeat);
		callOnScripts('onBeatHit');
		emitSongEvent('SONG_BEAT_HIT');
			backend.codename.CodenameRuntime.beat(curBeat);
	}

	public function characterBopper(beat:Int):Void
	{
		if (gf != null && beat % Math.round(gfSpeed * gf.danceEveryNumBeats) == 0 && !gf.getAnimationName().startsWith('sing') && !gf.stunned)
			gf.dance();
		if (boyfriend != null && beat % boyfriend.danceEveryNumBeats == 0 && !boyfriend.getAnimationName().startsWith('sing') && !boyfriend.stunned)
			boyfriend.dance();
		if (dad != null && beat % dad.danceEveryNumBeats == 0 && !dad.getAnimationName().startsWith('sing') && !dad.stunned)
			dad.dance();
	}

	public function animateNotITGArrows():Void
	{
		// Animar las flechas NotITG en el beat
		strumLineNotes.forEachAlive(function(strum:StrumNote) {
			if(strum.animateOnBeat && strum.animation.curAnim != null && strum.animation.curAnim.name == 'static')
			{
				// Reproducir la animación estática de nuevo para crear el efecto de "flash"
				strum.playAnim('static', true);
			}
		});
	}

	public function animateIcons():Void
	{
		if (ClientPrefs.data.iconBounceType == 'D&B')
		{
			iconTurnValue = -iconTurnValue;

			if (iconP1 != null && iconP1.allowBop) {
				FlxTween.cancelTweensOf(iconP1);
				FlxTween.cancelTweensOf(iconP1.scale);

				iconP1.angle = iconTurnValue;
				iconP1.scale.set(1.2 * iconP1.baseSize, 0.3 * iconP1.baseSize);
				iconP1.updateHitbox();

				FlxTween.tween(iconP1, {angle: 0}, Conductor.crochet / 1000, {
					ease: FlxEase.circOut,
					type: ONESHOT
				});
				FlxTween.tween(iconP1.scale, {x: iconP1.baseSize, y: iconP1.baseSize}, Conductor.crochet / 1000, {
					ease: FlxEase.circOut,
					type: ONESHOT,
					onComplete: function(twn:FlxTween) {
						iconP1.updateHitbox();
					}
				});
			}

			if (iconP2 != null && iconP2.allowBop) {
				FlxTween.cancelTweensOf(iconP2);
				FlxTween.cancelTweensOf(iconP2.scale);

				iconP2.angle = iconTurnValue;
				iconP2.scale.set(1.2 * iconP2.baseSize, 0.3 * iconP2.baseSize);
				iconP2.updateHitbox();

				FlxTween.tween(iconP2, {angle: 0}, Conductor.crochet / 1000, {
					ease: FlxEase.circOut,
					type: ONESHOT
				});
				FlxTween.tween(iconP2.scale, {x: iconP2.baseSize, y: iconP2.baseSize}, Conductor.crochet / 1000, {
					ease: FlxEase.circOut,
					type: ONESHOT,
					onComplete: function(twn:FlxTween) {
						iconP2.updateHitbox();
					}
				});
			}

			if (iconGF != null) {
				FlxTween.cancelTweensOf(iconGF);
				FlxTween.cancelTweensOf(iconGF.scale);

				iconGF.angle = iconTurnValue;
				iconGF.scale.set(1.2, 0.3);
				iconGF.updateHitbox();

				FlxTween.tween(iconGF, {angle: 0}, Conductor.crochet / 1000, {
					ease: FlxEase.circOut,
					type: ONESHOT
				});
				FlxTween.tween(iconGF.scale, {x: 1, y: 1}, Conductor.crochet / 1000, {
					ease: FlxEase.circOut,
					type: ONESHOT,
					onComplete: function(twn:FlxTween) {
						iconGF.updateHitbox();
					}
				});
			}
		}
	}

	public function playerDance():Void
	{
		if (missedHoldParent != null)
		{
			if (Conductor.songPosition < missedHoldEndTime) {
				return;
			} else {
				missedHoldParent = null;
				missedHoldEndTime = -1;
				var playerChar:Character = playOpponent ? dad : boyfriend;
				if (playerChar != null && !playerChar.stunned) {
					playerChar.dance();
				}
			}
		}

		// Opponent Mode: The player controls dad, so dad should dance when not singing
		var playerChar:Character = playOpponent ? dad : boyfriend;
		if(playerChar == null || playerChar.isAnimationNull()) return;

		var anim:String = playerChar.getAnimationName();
		if(playerChar.holdTimer > Conductor.stepCrochet * (0.0011 #if FLX_PITCH / (FlxG.sound.music != null ? FlxG.sound.music.pitch : 1) #end) * playerChar.singDuration && anim.startsWith('sing') && !anim.endsWith('miss'))
			playerChar.dance();
	}

	public function opponentDance():Void
	{
		if (missedHoldParent != null)
		{
			if (Conductor.songPosition < missedHoldEndTime) {
				return;
			} else {
				missedHoldParent = null;
				missedHoldEndTime = -1;
				var opponentChar:Character = playOpponent ? dad : boyfriend;
				if (opponentChar != null && !opponentChar.stunned) {
					opponentChar.dance();
				}
			}
		}

		// Opponent Mode: The opponent is boyfriend (AI), in normal mode it's dad (AI)
		var opponentChar:Character = playOpponent ? boyfriend : dad;
		if(opponentChar == null || opponentChar.isAnimationNull()) return;

		var anim:String = opponentChar.getAnimationName();
		if(opponentChar.holdTimer > Conductor.stepCrochet * (0.0011 #if FLX_PITCH / (FlxG.sound.music != null ? FlxG.sound.music.pitch : 1) #end) * opponentChar.singDuration && anim.startsWith('sing') && !anim.endsWith('miss'))
			opponentChar.dance();
	}

	override function sectionHit()
	{
		if (SONG.notes[curSection] != null)
		{
			if (generatedMusic && !endingSong && !isCameraOnForcedPos)
				moveCameraSection();

			if (SONG.notes[curSection].changeBPM)
			{
				Conductor.bpm = SONG.notes[curSection].bpm;
				setOnScripts('curBpm', Conductor.bpm);
				setOnScripts('crochet', Conductor.crochet);
				setOnScripts('stepCrochet', Conductor.stepCrochet);
			}
			setOnScripts('mustHitSection', SONG.notes[curSection].mustHitSection);
			setOnScripts('altAnim', SONG.notes[curSection].altAnim);
			setOnScripts('gfSection', SONG.notes[curSection].gfSection);
		}
		super.sectionHit();

		setOnScripts('curSection', curSection);
		callOnScripts('onSectionHit');
	}

	#if LUA_ALLOWED
	public function startLuasNamed(luaFile:String)
	{
		if(backend.codename.CodenameCompat.active || !backend.ScriptRuntimeProfile.allowLua()) return false;
		#if MODS_ALLOWED
		var luaToLoad:String = Paths.modFolders(luaFile);
		if(!AssetLoader.exists(luaToLoad, TEXT))
			luaToLoad = Paths.getSharedPath(luaFile);

		if(AssetLoader.exists(luaToLoad, TEXT))
		#elseif sys
		var luaToLoad:String = Paths.getSharedPath(luaFile);
		if(AssetLoader.exists(luaToLoad, TEXT))
		#end
		{
			for (script in luaArray)
				if(script != null && !script.closed && script.scriptName == luaToLoad) return false;

			var loaded = new FunkinLua(luaToLoad);
			return loaded.loadSucceeded;
		}
		return false;
	}
	#end

	#if HSCRIPT_ALLOWED
	public function startHScriptsNamed(scriptFile:String)
	{
		if(backend.codename.CodenameCompat.active || !backend.ScriptRuntimeProfile.allowHaxe()) return false;
		if (scriptFile == null || StringTools.trim(scriptFile) == '') return false;
		var alternatives = backend.PsychScriptFiles.alternatives(scriptFile);
		var scriptToLoad:String = null;
		#if MODS_ALLOWED
		// Prefer a candidate in the active mod to a lower-priority .hx.
		scriptToLoad = Paths.modFolders(scriptFile, null, alternatives);
		#end
		if (scriptToLoad == null || !AssetLoader.exists(scriptToLoad, TEXT))
		{
			scriptToLoad = null;
			for (candidate in [scriptFile].concat(alternatives))
			{
				var shared = Paths.getSharedPath(candidate);
				if (AssetLoader.exists(shared, TEXT))
				{
					scriptToLoad = shared;
					break;
				}
			}
		}
		if (scriptToLoad == null || !AssetLoader.exists(scriptToLoad, TEXT)) return false;
		if (Iris.instances.exists(scriptToLoad)) return false;
		for (script in hscriptArray) if (script != null && script.filePath == scriptToLoad) return false;

		initHScript(scriptToLoad);
		// A parse failure or disabled optional runtime is not a successful load.
		for (script in hscriptArray) if (script != null && script.filePath == scriptToLoad) return true;
		return false;
	}

	public function initHScript(file:String)
	{
		if (!backend.ScriptRuntimeProfile.allowHaxe()) return;
		#if HSCRIPT_ALLOWED
		if(backend.codename.CodenameCompat.active && backend.codename.CodenameModAssets.owns(file)) {backend.codename.CodenameScripting.importGameplay(file);return;}
		#end
		if (file == null || !backend.LegacyCompat.shouldLoadScript(file)) return;
		for (script in hscriptArray) if (script != null && script.filePath == file) return;
		var newScript:HScript = null;
		try
		{
			newScript = psychlua.SereinScriptRuntime.create(file);
			if (newScript != null)
			{
				if (newScript.exists('onCreate')) newScript.call('onCreate');
				trace('Script loaded (' + psychlua.SereinScriptRuntime.engineFor(file) + '): ' + file);
				hscriptArray.push(newScript);
			}
		}
		catch(e:IrisError)
		{
			serein.scripting.ScriptDiagnostics.session.report(psychlua.SereinScriptRuntime.engineFor(file),file,'load',e);
			var pos:HScriptInfos = cast {fileName: file, showLine: false};
			Iris.error(Printer.errorToString(e, false), pos);
			if(newScript != null)
				newScript.destroy();
		}
		catch(e:Dynamic)
		{
			serein.scripting.ScriptDiagnostics.session.report(psychlua.SereinScriptRuntime.engineFor(file),file,'load',e);
			trace('Script load failed (' + psychlua.SereinScriptRuntime.engineFor(file) + '): ' + file + ': ' + Std.string(e));
			if(newScript != null)
				newScript.destroy();
		}
	}
	#end

	// Método para actualizar estadísticas de scripts en el FPSCounter
	function updateScriptStats()
	{
		if (Main.fpsVar == null) return;

		#if LUA_ALLOWED
		// Contar scripts Lua cargados
		if (luaArray != null) {
			Main.fpsVar.luaScriptsLoaded = luaArray.length;
		}

		// Contar scripts Lua fallidos
		Main.fpsVar.luaScriptsFailed = FunkinLua.lua_Errors;
		#end

		#if HSCRIPT_ALLOWED
		// Contar scripts HScript cargados
		if (hscriptArray != null) {
			Main.fpsVar.hscriptsLoaded = hscriptArray.length;
		}

		// Contar scripts HScript fallidos (Iris mantiene registro de errores)
		var hscriptErrors = 0;
		for (key in Iris.instances.keys()) {
			var instance = Iris.instances.get(key);
			if (instance == null) hscriptErrors++;
		}
		Main.fpsVar.hscriptsFailed = hscriptErrors;
		#end
	}

	public function callOnScripts(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var result:Dynamic = callOnLuas(funcToCall, args, ignoreStops, exclusions, excludeValues);
		if(result == null || excludeValues.contains(result)) result = callOnHScript(funcToCall, args, ignoreStops, exclusions, excludeValues);
		return result;
	}

	public function callOnLuas(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		#if LUA_ALLOWED
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];
		if(luaArray == null || luaArray.length < 1)
			return returnVal;

		var arr:Array<FunkinLua> = [];
		for (script in luaArray.copy())
		{
			if(script == null)
				continue;
			if(script.closed)
			{
				arr.push(script);
				continue;
			}

			if(exclusions.contains(script.scriptName))
				continue;

			var myValue:Dynamic = script.call(funcToCall, args);
			if((myValue == LuaUtils.Function_StopLua || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
			{
				returnVal = myValue;
				break;
			}

			if(myValue != null && !excludeValues.contains(myValue))
				returnVal = myValue;

			if(script.closed) arr.push(script);
		}

		if(arr.length > 0)
			for (script in arr)
				if(luaArray != null) luaArray.remove(script);
		#end
		return returnVal;
	}

	public function callOnHScript(funcToCall:String, args:Array<Dynamic> = null, ?ignoreStops:Bool = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		#if HSCRIPT_ALLOWED
		if(backend.codename.CodenameCompat.active) return backend.codename.CodenameScripting.dispatch(funcToCall,args,exclusions);
		#end
		var returnVal:Dynamic = LuaUtils.Function_Continue;

		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = new Array();
		if(excludeValues == null) excludeValues = new Array();
		excludeValues.push(LuaUtils.Function_Continue);
		if(hscriptArray == null || hscriptArray.length < 1)
			return returnVal;

		var len:Int = hscriptArray.length;
		if (len < 1)
			return returnVal;

		for(script in hscriptArray.copy())
		{
			@:privateAccess
			if(script == null || !script.exists(funcToCall) || exclusions.contains(script.origin))
				continue;

			var callValue = script.call(funcToCall, args);
			if(callValue != null)
			{
				var myValue:Dynamic = callValue.returnValue;

				if((myValue == LuaUtils.Function_StopHScript || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
				{
					returnVal = myValue;
					break;
				}

				if(myValue != null && !excludeValues.contains(myValue))
					returnVal = myValue;
			}
		}
		#end

		return returnVal;
	}

	public function setOnScripts(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		if(exclusions == null) exclusions = [];
		setOnLuas(variable, arg, exclusions);
		setOnHScript(variable, arg, exclusions);
	}

	public function setOnLuas(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if LUA_ALLOWED
		if(exclusions == null) exclusions = [];
		if(luaArray == null)
			return;
		for (script in luaArray) {
			if(script == null || script.closed)
				continue;
			if(exclusions.contains(script.scriptName))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	public function setOnHScript(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if HSCRIPT_ALLOWED
		if(backend.codename.CodenameCompat.active) backend.codename.CodenameScripting.setGameplay(variable,arg);
		#end
		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = [];
		if(hscriptArray == null)
			return;
		for (script in hscriptArray) {
			if(script == null)
				continue;
			if(exclusions.contains(script.origin))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	function strumPlayAnim(isDad:Bool, id:Int, time:Float) {
		var spr:StrumNote = null;
		if(isDad) {
			spr = opponentStrums.members[id];
		} else {
			spr = playerStrums.members[id];
		}

		if(spr != null) {
			spr.playAnim('confirm', true);
			spr.resetAnim = time;
		}
	}

	public var ratingName:String = '?';
	public var ratingPercent:Float;
	public var ratingFC:String;
	public function RecalculateRating(badHit:Bool = false, scoreBop:Bool = true) {
		setOnScripts('score', songScore);
		setOnScripts('misses', songMisses);
		setOnScripts('hits', songHits);
		setOnScripts('combo', combo);

		var ret:Dynamic = callOnScripts('onRecalculateRating', null, true);
		if(ret != LuaUtils.Function_Stop)
		{
			ratingName = '?';
			ratingPercent = 0.0; // Inicializar en 0

			// Seleccionar sistema de accuracy según la preferencia del usuario
			var selectedSystem:String = accuracyName();

			if(selectedSystem == 'Wife3')
			{
				// === WIFE3 ACCURACY SYSTEM (STEPMANIA) ===
				if(wife3Scores.length > 0)
				{
					var maxPossiblePoints:Float = wife3Scores.length * 2.0;

					// Calcular porcentaje base
					var rawPercent:Float = wife3ScoreTotal / maxPossiblePoints;

					// CLAMPEAR entre 0% y 100% (estándar Wife3)
					ratingPercent = Math.max(0.0, Math.min(1.0, rawPercent));
				}
			}
			else if(selectedSystem == 'Psych')
			{
				// === PSYCH ACCURACY SYSTEM (ORIGINAL) ===
				if(totalPlayed != 0)
				{
					// Rating Percent basado en totalNotesHit (suma de ratingMod) / totalPlayed
					ratingPercent = Math.min(1, Math.max(0, totalNotesHit / totalPlayed));
				}
			}
			else if(selectedSystem == 'Simple')
			{
				// === SIMPLE ACCURACY SYSTEM ===
				if(totalPlayed != 0)
				{
					// Porcentaje simple: notas golpeadas bien / total de notas
					ratingPercent = Math.min(1, Math.max(0, notesHitSimple / totalPlayed));
				}
			}
			else if(selectedSystem == 'osu!mania')
			{
				// === OSU!MANIA ACCURACY SYSTEM ===
				var totalHits:Int = osuMania_n300 + osuMania_n200 + osuMania_n100 + osuMania_n50 + osuMania_nMiss;
				if(totalHits > 0)
				{
					// Fórmula osu!mania: (300×n300 + 200×n200 + 100×n100 + 50×n50) / (300×totalNotes)
					var weightedScore:Float = (300.0 * osuMania_n300) + (200.0 * osuMania_n200) +
					                          (100.0 * osuMania_n100) + (50.0 * osuMania_n50);
					var maxPossibleScore:Float = 300.0 * totalHits;
					ratingPercent = weightedScore / maxPossibleScore;
					ratingPercent = Math.min(1, Math.max(0, ratingPercent));
				}
			}
			else if(selectedSystem == 'DJMAX')
			{
				// === DJMAX RESPECT ACCURACY SYSTEM ===
				var totalNotes:Int = djmax_maxPerfect + djmax_perfect + djmax_great +
				                     djmax_good + djmax_bad + djmax_miss;
				if(totalNotes > 0)
				{
					// Score base por nota
					var baseScorePerNote:Float = 1000000.0 / totalNotes;

					// Calcular score total
					var totalScore:Float = 0.0;
					totalScore += djmax_maxPerfect * baseScorePerNote * 1.0;  // 100%
					totalScore += djmax_perfect * baseScorePerNote * 0.95;    // 95%
					totalScore += djmax_great * baseScorePerNote * 0.80;      // 80%
					totalScore += djmax_good * baseScorePerNote * 0.40;       // 40%
					totalScore += djmax_bad * baseScorePerNote * 0.10;        // 10%
					// djmax_miss no suma nada

					// Bonus por combo (hasta 10% adicional)
					var comboBonus:Float = 0.0;
					if(totalNotes > 0) {
						var comboRatio:Float = djmax_maxCombo / totalNotes;
						comboBonus = comboRatio * 0.10 * 1000000.0;
					}

					ratingPercent = (totalScore + comboBonus) / 1100000.0; // 1M base + 100k combo
					ratingPercent = Math.min(1, Math.max(0, ratingPercent));
				}
			}
			else if(selectedSystem == 'ITG')
			{
				// === ITG (DANCE POINTS) SYSTEM ===
				var totalNotes:Int = itg_FantasticPlus + itg_Fantastic + itg_Excellent +
				                     itg_Great + itg_Decent + itg_WayOff + itg_Miss;
				if(totalNotes > 0)
				{
					// Calcular max DP posible (todos Fantastic+)
					var maxDP:Float = totalNotes * 10.0;

					// DP actual (ya se va calculando en popUpScore y noteMissCommon)
					// Asegurar que no sea negativo
					var currentDP:Float = Math.max(0, itg_DP);

					// Porcentaje
					ratingPercent = currentDP / maxDP;
					ratingPercent = Math.min(1, Math.max(0, ratingPercent));
				}
			}

			// Rating Name
			var translatedRatingStuff = getRatingStuff();
			if(ratingPercent >= 0 && totalPlayed > 0)
			{
				ratingName = translatedRatingStuff[translatedRatingStuff.length-1][0]; //Uses last string
				if(ratingPercent < 1)
					for (i in 0...translatedRatingStuff.length-1)
						if(ratingPercent < translatedRatingStuff[i][1])
						{
							ratingName = translatedRatingStuff[i][0];
							break;
						}
			}
			if (isSlice()) {
				var sick = ratingsData[1].hits;
				var good = ratingsData[2].hits;
				totalNotesHit = sick + good - songMisses;
				ratingPercent = GameplayRules.completion(sick,good,songMisses,totalPlayed);
				ratingName = GameplayRules.rank(sick,good,songMisses,totalPlayed);
			}
			fullComboFunction();
		}
		setOnScripts('rating', ratingPercent);
		setOnScripts('ratingName', ratingName);
		setOnScripts('ratingFC', ratingFC);
		setOnScripts('totalPlayed', totalPlayed);
		setOnScripts('totalNotesHit', totalNotesHit);
		var syncExtendedRatingStats:Bool = badHit || (Timer.stamp() - lastExtendedRatingScriptSync) >= 0.1;
		if (!syncExtendedRatingStats)
		{
			updateScore(badHit, scoreBop);
			return;
		}
		lastExtendedRatingScriptSync = Timer.stamp();
		setOnScripts('accuracySystem', accuracyName());
		setOnScripts('gameplayProfile', gameplayProfile);

		switch (accuracyName())
		{
			case 'Wife3':
				var wife3Percent:Float = 0.0;
				if (wife3Scores.length > 0)
					wife3Percent = Math.max(0.0, Math.min(1.0, wife3ScoreTotal / (wife3Scores.length * 2.0)));
				setOnScripts('ratingWife3', wife3Percent);
				setOnScripts('wife3Scores', wife3Scores);

			case 'Psych':
				setOnScripts('ratingPsych', totalPlayed > 0 ? Math.min(1, Math.max(0, totalNotesHit / totalPlayed)) : 0);
				setOnScripts('ratingPsychTotal', totalPlayed);

			case 'Simple':
				setOnScripts('ratingSimple', totalPlayed > 0 ? Math.min(1, Math.max(0, notesHitSimple / totalPlayed)) : 0);
				setOnScripts('ratingSimpleTotal', totalPlayed);

			case 'osu!mania':
				var totalHitsOsu:Int = osuMania_n300 + osuMania_n200 + osuMania_n100 + osuMania_n50 + osuMania_nMiss;
				var osuPercent:Float = 0.0;
				if (totalHitsOsu > 0)
				{
					var weightedScore:Float = (300.0 * osuMania_n300) + (200.0 * osuMania_n200) + (100.0 * osuMania_n100) + (50.0 * osuMania_n50);
					osuPercent = Math.min(1, Math.max(0, weightedScore / (300.0 * totalHitsOsu)));
				}
				setOnScripts('ratingOsu', osuPercent);
				setOnScripts('osuMania_n300', osuMania_n300);
				setOnScripts('osuMania_n200', osuMania_n200);
				setOnScripts('osuMania_n100', osuMania_n100);
				setOnScripts('osuMania_n50', osuMania_n50);
				setOnScripts('osuMania_nMiss', osuMania_nMiss);

			case 'DJMAX':
				var totalNotesDJ:Int = djmax_maxPerfect + djmax_perfect + djmax_great + djmax_good + djmax_bad + djmax_miss;
				var djmaxPercent:Float = 0.0;
				if (totalNotesDJ > 0)
				{
					var baseScorePerNote:Float = 1000000.0 / totalNotesDJ;
					var totalScore:Float = 0.0;
					totalScore += djmax_maxPerfect * baseScorePerNote * 1.0;
					totalScore += djmax_perfect * baseScorePerNote * 0.95;
					totalScore += djmax_great * baseScorePerNote * 0.80;
					totalScore += djmax_good * baseScorePerNote * 0.40;
					totalScore += djmax_bad * baseScorePerNote * 0.10;
					var comboBonus:Float = (djmax_maxCombo / totalNotesDJ) * 0.10 * 1000000.0;
					djmaxPercent = Math.min(1, Math.max(0, (totalScore + comboBonus) / 1100000.0));
				}
				setOnScripts('ratingDJMAX', djmaxPercent);
				setOnScripts('djmax_maxPerfect', djmax_maxPerfect);
				setOnScripts('djmax_perfect', djmax_perfect);
				setOnScripts('djmax_great', djmax_great);
				setOnScripts('djmax_good', djmax_good);
				setOnScripts('djmax_bad', djmax_bad);
				setOnScripts('djmax_miss', djmax_miss);
				setOnScripts('djmax_combo', djmax_combo);
				setOnScripts('djmax_maxCombo', djmax_maxCombo);

			case 'ITG':
				var totalNotesITG:Int = itg_FantasticPlus + itg_Fantastic + itg_Excellent + itg_Great + itg_Decent + itg_WayOff + itg_Miss;
				var itgPercent:Float = 0.0;
				if (totalNotesITG > 0)
					itgPercent = Math.min(1, Math.max(0, Math.max(0, itg_DP) / (totalNotesITG * 10.0)));
				setOnScripts('ratingITG', itgPercent);
				setOnScripts('itg_FantasticPlus', itg_FantasticPlus);
				setOnScripts('itg_Fantastic', itg_Fantastic);
				setOnScripts('itg_Excellent', itg_Excellent);
				setOnScripts('itg_Great', itg_Great);
				setOnScripts('itg_Decent', itg_Decent);
				setOnScripts('itg_WayOff', itg_WayOff);
				setOnScripts('itg_Miss', itg_Miss);
				setOnScripts('itg_DP', itg_DP);
		}

		updateScore(badHit, scoreBop); // score will only update after rating is calculated, if it's a badHit, it shouldn't bounce
	}

	#if ACHIEVEMENTS_ALLOWED
	private function checkForAchievement(achievesToCheck:Array<String> = null)
	{
		if(chartingMode) return;

		var usedPractice:Bool = (ClientPrefs.getGameplaySetting('practice') || ClientPrefs.getGameplaySetting('botplay') || ClientPrefs.getGameplaySetting('perfect'));
		if(cpuControlled) return;

		for (name in achievesToCheck) {
			if(!Achievements.exists(name)) continue;

			var unlock:Bool = false;
			if (name != WeekData.getWeekFileName() + '_nomiss') // common achievements
			{
				switch(name)
				{
					case 'ur_bad':
						unlock = (ratingPercent < 0.2 && !practiceMode);

					case 'ur_good':
						unlock = (ratingPercent >= 1 && !usedPractice);

					case 'oversinging':
						unlock = (boyfriend.holdTimer >= 10 && !usedPractice);

					case 'hype':
						unlock = (!boyfriendIdled && !usedPractice);

					case 'two_keys':
						unlock = (!usedPractice && keysPressed.length <= 2);

					case 'toastie':
						unlock = (!ClientPrefs.data.cacheOnGPU && !ClientPrefs.data.shaders && ClientPrefs.data.lowQuality && !ClientPrefs.data.antialiasing);

					#if BASE_GAME_FILES
					case 'debugger':
						unlock = (songName == 'test' && !usedPractice);
					#end
				}
			}
			else // any FC achievements, name should be "weekFileName_nomiss", e.g: "week3_nomiss";
			{
				if(isStoryMode && campaignMisses + songMisses < 1 && Difficulty.getString().toUpperCase() == 'HARD'
					&& storyPlaylist.length <= 1 && !changedDifficulty && !usedPractice)
					unlock = true;
			}

			if(unlock) Achievements.unlock(name);
		}
	}
	#end

	#if (!flash && sys)
	public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();
	#end
	public function createRuntimeShader(shaderName:String):Null<ErrorHandledRuntimeShader>
	{
		#if (!flash && sys)
		if(!ClientPrefs.data.shaders) return null;
		if(!runtimeShaders.exists(shaderName) && !initLuaShader(shaderName))
		{
			FlxG.log.warn('Shader $shaderName is missing!');
			return null;
		}

		var arr:Array<String> = runtimeShaders.get(shaderName);
		var shader:ErrorHandledRuntimeShader = new ErrorHandledRuntimeShader(shaderName, arr[0], arr[1]);
		if(shader.failed || ErrorHandledShader.isBroken(shader.failureKey))
		{
			FlxG.log.warn('Shader $shaderName with these sources failed before, skipping it for this session.');
			return null;
		}
		return shader;
		#else
		FlxG.log.warn("Platform unsupported for Runtime Shaders!");
		return null;
		#end
	}

	public function initLuaShader(name:String, ?glslVersion:Int = 120)
	{
		if(!ClientPrefs.data.shaders) return false;

		#if (!flash && sys)
		if(runtimeShaders.exists(name))
		{
			FlxG.log.warn('Shader $name was already initialized!');
			return true;
		}

		var source = backend.RuntimeShaderSource.load(name);
		if(source != null)
		{
			runtimeShaders.set(name, source);
			return true;
		}
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			addTextToDebug('Missing shader $name .frag AND .vert files!', FlxColor.RED);
			#else
			FlxG.log.warn('Missing shader $name .frag AND .vert files!');
			#end
		#else
		FlxG.log.warn('This platform doesn\'t support Runtime Shaders!');
		#end
		return false;
	}

	function capitalizeFirst(str:String):String {
		if (str == null || str.length == 0) return str;
		return str.substr(0, 1).toUpperCase() + str.substr(1).toLowerCase();
	}

	public function makeLuaTouchPad(DPadMode:String, ActionMode:String) {
		if(members.contains(luaTouchPad)) return;

		if(!variables.exists("luaTouchPad"))
			variables.set("luaTouchPad", luaTouchPad);

		luaTouchPad = new TouchPad(DPadMode, ActionMode, NONE);
		luaTouchPad.alpha = ClientPrefs.data.controlsAlpha;
	}

	public function addLuaTouchPad() {
		if(luaTouchPad == null || members.contains(luaTouchPad)) return;

		var target = LuaUtils.getTargetInstance();
		target.insert(target.members.length + 1, luaTouchPad);
	}

	public function addLuaTouchPadCamera() {
		if(luaTouchPad != null)
			luaTouchPad.cameras = [luaTpadCam];
	}

	public function removeLuaTouchPad() {
		if (luaTouchPad != null) {
			luaTouchPad.kill();
			luaTouchPad.destroy();
			remove(luaTouchPad);
			luaTouchPad = null;
		}
	}

	public function luaTouchPadPressed(button:Dynamic):Bool {
		if(luaTouchPad != null) {
			if(Std.isOfType(button, String))
				return luaTouchPad.buttonPressed(MobileInputID.fromString(button));
			else if(Std.isOfType(button, Array)){
				var FUCK:Array<String> = button; // haxe said "You Can't Iterate On A Dyanmic Value Please Specificy Iterator or Iterable *insert nerd emoji*" so that's the only i foud to fix
				var idArray:Array<MobileInputID> = [];
				for(strId in FUCK)
					idArray.push(MobileInputID.fromString(strId));
				return luaTouchPad.anyPressed(idArray);
			} else
				return false;
		}
		return false;
	}

	public function luaTouchPadJustPressed(button:Dynamic):Bool {
		if(luaTouchPad != null) {
			if(Std.isOfType(button, String))
				return luaTouchPad.buttonJustPressed(MobileInputID.fromString(button));
			else if(Std.isOfType(button, Array)){
				var FUCK:Array<String> = button;
				var idArray:Array<MobileInputID> = [];
				for(strId in FUCK)
					idArray.push(MobileInputID.fromString(strId));
				return luaTouchPad.anyJustPressed(idArray);
			} else
				return false;
		}
		return false;
	}

	public function luaTouchPadJustReleased(button:Dynamic):Bool {
		if(luaTouchPad != null) {
			if(Std.isOfType(button, String))
				return luaTouchPad.buttonJustReleased(MobileInputID.fromString(button));
			else if(Std.isOfType(button, Array)){
				var FUCK:Array<String> = button;
				var idArray:Array<MobileInputID> = [];
				for(strId in FUCK)
					idArray.push(MobileInputID.fromString(strId));
				return luaTouchPad.anyJustReleased(idArray);
			} else
				return false;
		}
		return false;
	}

	public function luaTouchPadReleased(button:Dynamic):Bool {
		if(luaTouchPad != null) {
			if(Std.isOfType(button, String))
				return luaTouchPad.buttonJustReleased(MobileInputID.fromString(button));
			else if(Std.isOfType(button, Array)){
				var FUCK:Array<String> = button;
				var idArray:Array<MobileInputID> = [];
				for(strId in FUCK)
					idArray.push(MobileInputID.fromString(strId));
				return luaTouchPad.anyReleased(idArray);
			} else
				return false;
		}
		return false;
	}

	#if SEREIN_3D
	var fallback3DProps:Array<FlxSprite> = [];
	var hidden3DProps:Array<FlxSprite> = [];

	public function register3DFallback(sprite:FlxSprite):Void
	{
		if (sprite != null && !fallback3DProps.contains(sprite)) fallback3DProps.push(sprite);
	}

	public function load3DScene(name:String):Bool
	{
		if (!ClientPrefs.data.scene3dEnabled) return disabled3DScene();
		try
		{
			var path = backend.serein3d.SceneDefinition.sceneAsset(name);
			return create3DSceneFromJSON(Paths.getTextFromFile(path));
		}
		catch (error:Dynamic) { report3DError(Std.string(error)); return false; }
	}

	public function create3DSceneFromJSON(text:String):Bool
	{
		if (!ClientPrefs.data.scene3dEnabled) return disabled3DScene();
		try
		{
			var definition = backend.serein3d.SceneDefinition.parse(text);
			backend.serein3d.SceneModelCatalog.applySelection(definition, ClientPrefs.data.scene3dModel);
			unload3DScene();
			scene3D = new backend.serein3d.Scene3DRuntime(definition, camGame);
			scene3D.onError = report3DError;
			scene3D.onModelLoaded = function(id:String) { callOnScripts('on3DModelLoaded', [id]); };
			last3DError = '';
			return true;
		}
		catch (error:Dynamic) { report3DError(Std.string(error)); return false; }
	}

	public function unload3DScene():Void
	{
		if (scene3D == null) return;
		scene3D.dispose();
		scene3D = null;
	}

	function disabled3DScene():Bool
	{
		// An explicit graphics preference is not a parser/GPU failure. Keep the
		// ordinary stage visible, and give scripts a reason for the false result.
		unload3DScene();
		last3DError = '3D rendering is disabled in Options > Graphics.';
		return false;
	}

	function report3DError(message:String):Void
	{
		last3DError = message;
		addTextToDebug('3D: ' + message, FlxColor.RED);
		callOnScripts('on3DError', [message]);
	}

	override public function draw():Void
	{
		if (scene3D != null) scene3D.render();
		if (scene3D != null && scene3D.ready)
			for (sprite in fallback3DProps) if (sprite.exists && sprite.visible) {
				sprite.visible = false;
				hidden3DProps.push(sprite);
			}
		try super.draw() catch (error:Dynamic) {
			restore3DFallbackProps();
			throw error;
		}
		restore3DFallbackProps();
	}

	function restore3DFallbackProps():Void
	{
		for (sprite in hidden3DProps) sprite.visible = true;
		hidden3DProps.resize(0);
	}
	#end

	function checkForResync():Void
	{
		if (endingSong || paused || syncSuspended || startingSong || !canResync) return;
		var master = FlxG.sound.music;
		if (master != null && master.playing)
			backend.SongAudioPlayback.correctDrift(vocalTracks(), master.time, playbackRate);
	}

	/** Retain the script API. SongClock follows the audio after a stalled frame.
	 * A second worker here used to spin while waiting and seek back to stale time. */
	public function runSongSyncThread():Void
	{
		if (!FlxG.signals.preUpdate.has(checkForResync))
			FlxG.signals.preUpdate.add(checkForResync);
	}
}
