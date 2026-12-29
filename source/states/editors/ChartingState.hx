package states.editors;

import flixel.FlxSubState;
import flixel.util.FlxSave;
import flixel.util.FlxSort;
import flixel.util.FlxSpriteUtil;
import flixel.util.FlxStringUtil;
import flixel.util.FlxDestroyUtil;
import flixel.input.keyboard.FlxKey;

import lime.utils.Assets;
import lime.media.AudioBuffer;

import flash.media.Sound;
import flash.geom.Rectangle;

import haxe.Json;
import serein.chart.ChartEvents;
import serein.chart.ChartDoctor;
import serein.editor.RecoverableChartWriter;
import serein.converter.LegacyChartEvent;
import serein.converter.VSliceEventPayload;
import haxe.Exception;
import haxe.io.Bytes;

import states.editors.content.MetaNote;
import states.editors.content.VSlice;
import states.editors.content.Prompt;
import states.editors.content.*;

import backend.Song;
import backend.ChartBackups;
import backend.StageData;
import backend.Highscore;
import backend.Difficulty;
import backend.SongAudio;
import backend.SongAudioPlayback;
import backend.SongAudioPlayback.VocalTrack;
import backend.NativeSong;
import backend.SongAudioResolver.SongAudioSelection;
import backend.EditorFilePicker;
import backend.ui.SereinEditorTheme;
import options.OptionsMenuTheme;
import states.editors.EditorWorkspace.EditorGuideSubstate;

import objects.Character;
import objects.HealthIcon;
import objects.Note;
import objects.StrumNote;

using DateTools;

private typedef EventGroupChange = {
	var note:EventMetaNote;
	var before:Array<Array<Dynamic>>;
	var after:Array<Array<Dynamic>>;
}

private typedef EventEdit = {
	var changes:Array<EventGroupChange>;
	var previousIndex:Int;
	var nextIndex:Int;
}

typedef UndoStruct = {
	var action:UndoAction;
	var data:Dynamic;
}

enum abstract UndoAction(String)
{
	var ADD_NOTE = 'Add Note';
	var DELETE_NOTE = 'Delete Note';
	var MOVE_NOTE = 'Move Note';
	var SELECT_NOTE = 'Select Note';
	var EDIT_EVENT = 'Edit Event';
}

enum abstract ChartingTheme(String)
{
	var LIGHT = 'light';
	var DARK = 'dark';
	var DEFAULT = 'default';
	var VSLICE = 'vslice';
	var CUSTOM = 'custom';
}

enum abstract WaveformTarget(String)
{
	var INST = 'inst';
	var PLAYER = 'voc';
	var OPPONENT = 'opp';
	var GIRLFRIEND = 'gf';
}

class ChartingState extends MusicBeatState implements PsychUIEventHandler.PsychUIEvent
{
	@:keep public var directMenuTouch:Bool = true;
	var toolbar:ChartEditorToolbar;
	var tipBg:FlxSprite;
	var fullTipText:FlxText;
	var selectingTool:Bool = false;
	var cleanChartSnapshot:String = null;
	static var generatorReturnBaseline:{song:String, path:String, clean:String} = null;
	static var stagePreviewReturn:{chart:SwagSong,path:String,clean:String,time:Float} = null;
	public static function restoreStagePreview():Bool {
		if(stagePreviewReturn==null)return false;
		var snapshot=stagePreviewReturn;stagePreviewReturn=null;
		NativeSong.switchEditorSnapshot(PlayState.SONG,snapshot.chart);
		PlayState.SONG=snapshot.chart;
		Song.chartPath=snapshot.path;
		Conductor.songPosition=snapshot.time;
		generatorReturnBaseline={song:PlayState.SONG.song,path:snapshot.path,clean:snapshot.clean};
		return true;
	}
	public static final defaultEvents:Array<Array<String>> =
	[
		['', "Nothing. Yep, that's right."], //Always leave this one empty pls
		['Dadbattle Spotlight', "Used in Dad Battle,\nValue 1: 0/1 = ON/OFF,\n2 = Target Dad\n3 = Target BF"],
		['Serein Backstage Light', 'Week 1 Erect stage lighting. Value 1: dad / bf / gf / all / dim / ambient. Value 2: transition time in seconds (0.06-3). Original notes and camera events remain unchanged.'],
		['Hey!', "Plays the \"Hey!\" animation from Bopeebo,\nValue 1: BF = Only Boyfriend, GF = Only Girlfriend,\nSomething else = Both.\nValue 2: Custom animation duration,\nleave it blank for 0.6s"],
		['Create Extra Strumline', 'Show a configured native strumline. Value 1: line ID or name (blank = GF). Configure lines in Strumlines first.'],
		['Remove Extra Strumline', 'Hide a configured native strumline. Notes and characters stay assigned to that line.'],
		['Strumline Visibility', 'Value 1: line ID/name. Value 2: true or false.'],
		['Camera Base Zoom', 'Value 1: new camera baseline, e.g. 0.5. Beat Zoom returns to this baseline.'],
		['Beat Zoom', 'Value 1: true/false. Value 2: beats between pulses (optional). Strength and decay are in Camera.'],
		['Set GF Speed', "Sets GF head bopping speed,\nValue 1: 1 = Normal speed,\n2 = 1/2 speed, 4 = 1/4 speed etc.\nUsed on Fresh during the beatbox parts.\n\nWarning: Value must be integer!"],
		['Philly Glow', "Exclusive to Week 3\nValue 1: 0/1/2 = OFF/ON/Reset Gradient\n \nNo, i won't add it to other weeks."],
		['Kill Henchmen', "For Mom's songs, don't use this please, i love them :("],
		['Add Camera Zoom', "Used on MILF on that one \"hard\" part\nValue 1: Camera zoom add (Default: 0.015)\nValue 2: UI zoom add (Default: 0.03)\nLeave the values blank if you want to use Default."],
		['BG Freaks Expression', "Should be used only in \"school\" Stage!"],
		['Trigger BG Ghouls', "Should be used only in \"schoolEvil\" Stage!"],
		['Play Animation', "Plays an animation on a Character,\nonce the animation is completed,\nthe animation changes to Idle\n\nValue 1: Animation to play.\nValue 2: Character (Dad, BF, GF)"],
		['Play Stage Animation', 'Value 1: Stage prop name. Value 2: Animation name.'],
		['Set Sprite Shader', 'Value 1: Stage prop, bf, dad or gf. Value 2: JSON with shader and optional float uniforms. Leave empty to restore the previous shader.'],
		['Set Stage Opacity', 'Value 1: Stage prop, bf, dad or gf. Value 2: JSON with alpha (0-1), seconds and ease.'],
		['Set Stage Color', 'Value 1: Stage prop, bf, dad or gf. Value 2: Hex color.'],
		['Flash Stage Camera', 'Value 1: Hex color. Value 2: Duration in seconds (up to 5). Follows Flashing Lights preference.'],
		['V-Slice Custom Event', 'Value 1: Name. Value 2: JSON with matching name, params, offset (ms), duration (steps), ease and easeDir.'],
		['V-Slice Bop Camera Once', 'Value 1: JSON with camGame and camHUD intensity multipliers. Omit a camera to leave it untouched.'],
		['V-Slice Prop Animation', 'Value 1: Case-sensitive stage prop. Value 2: JSON with anim (clip) and force (boolean).'],
		['V-Slice Raw Event', 'Value 1: Original event name. Value 2: Original JSON. Preserved for export without a built-in gameplay action.'],
		['EnableMask', 'Enable the alternate tank mask. Value 1 of off, false or 0 releases it.'],
		['DisableMask', 'Remove the alternate tank mask and restore normal stage lighting.'],
		['Nene Reaction', 'Weekend reaction on Philly Streets. Leave Value 1 empty for automatic selection, or choose surprised, hairBlowNormal, combo50, combo100 or combo200.'],
		['Camera Follow Pos', "Value 1: X\nValue 2: Y\n\nThe camera won't change the follow point\nafter using this, for getting it back\nto normal, leave both values blank."],
		['Alt Idle Animation', "Sets a specified postfix after the idle animation name.\nYou can use this to trigger 'idle-alt' if you set\nValue 2 to -alt\n\nValue 1: Character to set (Dad, BF or GF)\nValue 2: New postfix (Leave it blank to disable)"],
		['Screen Shake', "Value 1: Camera shake\nValue 2: HUD shake\n\nEvery value works as the following example: \"1, 0.05\".\nThe first number (1) is the duration.\nThe second number (0.05) is the intensity."],
		['Change Character', "Value 1: Character to change (Dad, BF, GF)\nValue 2: New character's name"],
		['Change Scroll Speed', "Value 1: Scroll Speed Multiplier (1 is default)\nValue 2: Time it takes to change fully in seconds."],
		['Render Distance', 'Value 1: incoming-note range in milliseconds, or default. Value 2: player, opponent, or both.'],
		['V-Slice Camera Focus', 'Value 1: player, opponent, girlfriend. Value 2: unused.'],
		['V-Slice Focus Camera', 'Value 1: JSON payload: char (-1/0/1/2), x, y, duration in steps, ease, easeDir. Value 2: unused.'],
		['V-Slice Zoom Camera', 'Value 1: JSON payload: zoom, mode (direct/stage), duration in steps, ease, easeDir. Value 2: unused.'],
		['V-Slice Scroll Speed', 'Value 1: JSON payload: scroll, absolute, duration in steps, ease, easeDir. Optional strumline (both/player/opponent), useStart and startScroll.'],
		['V-Slice Scroll Velocity', 'Value 1: JSON payload for note motion: velocity, duration in steps, ease, easeDir, strumline, useStart, startVelocity.'],
		['V-Slice Camera Bop', 'Value 1: JSON payload: rate (beats), intensity, offset (beats).'],
		['V-Slice Set Health Icon', 'Value 1: JSON payload: char (0/1), id, flipX, isPixel. Optional scale, offsetX, offsetY and shouldBop.'],
		['V-Slice Target Bop Speed', 'Value 1: JSON payload: target (BF/Dad/GF), rate (positive whole beats).'],
		['V-Slice Play Animation', 'Value 1: animation name. Value 2: BF/Dad/GF followed by comma and true/false for force.'],
		['Change BPM', 'Value 1 is the new positive BPM at this exact time. Use Playtest to check the tempo change.'],
		['Camera Focus', 'Value 1 selects player, opponent or girlfriend.'],
		['Target Camera', 'Legacy camera. Value 1 selects 0 (BF), 1 (Dad), 2 (GF) or -1. Value 2 contains x,y,steps,ease.'],
		['Zoom Camera', 'Stage-relative zoom. Value 1 contains steps,zoom. Value 2 selects the easing.'],
		['Set Camera Bopping', 'Value 1 sets the interval in whole beats. Value 2 sets intensity. Zero disables the effect.'],
		['Vslice Scroll Speed', 'Legacy absolute speed in Value 1. Set seconds in Value 2.'],
		['SetHealthIcon', 'Value 1 selects 0 (BF) or 1 (Dad). Value 2 names the icon.'],
		['Lyric Event', 'Value 1 sets the text. Leave it empty to hide. Value 2 sets an optional color.'],
		['Add Secondary Icon', 'Value 1 selects dad or bf. Value 2 enables swap on singing (true/false).'],
		#if SEREIN_3D
		['Load 3D Scene', 'Value 1 names a scene in stages3d, without the .json extension.'],
		['Unload 3D Scene', 'Return to the 2D stage. Both values can stay empty.'],
		['Set 3D Property', 'Value 1 selects object.property. Value 2 is a number.'],
		['Set 3D Visibility', 'Value 1 names the object. Set Value 2 to true or false.'],
		['Play 3D Animation', 'Value 1 names the model. Value 2 names its animation clip.'],
		#end
		['Set Property', "Value 1: Variable name\nValue 2: New value"],
		['Play Sound', "Value 1: Sound file name\nValue 2: Volume (Default: 1), ranges from 0 to 1"]
	];
	
	public static var keysArray:Array<FlxKey> = [ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN, EIGHT, NINE, ZERO, MINUS, PLUS]; // Vortex: player, opponent, then GF.
	public static var SHOW_EVENT_COLUMN = true;
	public static var GRID_COLUMNS_PER_PLAYER = 4;
	public static var GRID_PLAYERS = 3;
	public static var GRID_SIZE = 40;
	var middleLaneLabel:FlxText;
	var editedStrumline:Int=2;
	var strumlineFields:Array<Dynamic>=[];
	var cameraFields:Array<Dynamic>=[];

	public var quantizations:Array<Int> = [
		4,
		8,
		12,
		16,
		20,
		24,
		32,
		48,
		64,
		96,
		192
	];
	public var quantColors:Array<FlxColor> = [
		0xFFDF0000,
		0xFF4040CF,
		0xFFAF00AF,
		0xFFFFAF00,
		0xFFFFFFFF,
		0xFFFFA0FF,
		0xFFFF6030,
		0xFF00CFCF,
		0xFF00CF00,
		0xFF9F9F9F,
		0xFF3F3F3F,
	];
	var curQuant(default, set):Int = 16;
	function set_curQuant(v:Int)
	{
		curQuant = v;
		updateVortexColor();
		return curQuant;
	}
	function updateVortexColor()
		vortexIndicator.color = quantColors[Std.int(FlxMath.bound(quantizations.indexOf(curQuant), 0, quantColors.length - 1))];

	var sectionFirstNoteID:Int = 0;
	var sectionFirstEventID:Int = 0;
	var curSec:Int = 0;

	var chartEditorSave:FlxSave;
	var mainBox:PsychUIBox;
	var mainBoxPosition:FlxPoint = FlxPoint.get(934, 82);
	var infoBox:PsychUIBox;
	var infoBoxPosition:FlxPoint = FlxPoint.get(934, 494);
	var upperBox:PsychUIBox;
	var workflow:FlxSpriteGroup;
	var guideText:FlxText;
	var audioStatus:FlxText;
	var guideButtons:Array<PsychUIButton> = [];
	var advancedMode:Bool = false;
	var lastGuideTab:String = null;
	var audioSelection:SongAudioSelection;
	var audioReady:Bool = false;
	var audioPicker:EditorFilePicker;
	var audioModeDropDown:PsychUIDropDownMenu;
	
	var camUI:FlxCamera;

	var prevGridBg:ChartingGridSprite;
	var gridBg:ChartingGridSprite;
	var nextGridBg:ChartingGridSprite;
	var waveformSprite:FlxSprite;
	var scrollY:Float = 0;
	
	var zoomList:Array<Float> = [
		0.25,
		0.5,
		1,
		2,
		3,
		4,
		6,
		8,
		12,
		16,
		24
	];
	var curZoom:Float = 1;

	var mustHitIndicator:FlxSprite;
	var eventIcon:FlxSprite;
	var icons:Array<HealthIcon> = [];

	var events:Array<EventMetaNote> = [];
	var nextEventOrder:Int = 0;

	static function compareEvents(a:EventMetaNote, b:EventMetaNote):Int
	{
		var byTime = PlayState.sortByTime(a, b);
		return byTime != 0 ? byTime : a.chartOrder - b.chartOrder;
	}
	var notes:Array<MetaNote> = [];

	var behindRenderedNotes:FlxTypedGroup<MetaNote> = new FlxTypedGroup<MetaNote>();
	var curRenderedNotes:FlxTypedGroup<MetaNote> = new FlxTypedGroup<MetaNote>();
	var movingNotes:FlxTypedGroup<MetaNote> = new FlxTypedGroup<MetaNote>();
	var eventLockOverlay:FlxSprite;
	var vortexIndicator:FlxSprite;
	var strumLineNotes:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	var dummyArrow:FlxSprite;
	var isMovingNotes:Bool = false;
	var dragOriginalNotes:Array<MetaNote> = [];
	var dragOriginalEvents:Array<EventMetaNote> = [];
	var draggingPaste:Bool = false;
	var movingNotesLastData:Int = 0;
	var movingNotesLastY:Float = 0;
	
	var vocals:VocalTrack = new VocalTrack(0);
	var opponentVocals:VocalTrack = new VocalTrack(1);
	var girlfriendVocals:VocalTrack = new VocalTrack(2);
	var extraVocals:Array<VocalTrack> = [];
	function vocalTracks():Array<FlxSound> {
		var tracks:Array<FlxSound> = [vocals,opponentVocals,girlfriendVocals];
		for (track in extraVocals) tracks.push(track);
		return tracks;
	}

	function disposeExtraVocals():Void {
		for (track in extraVocals) {
			FlxG.sound.list.remove(track);
			track.destroy();
		}
		extraVocals.resize(0);
	}

	var timeLine:FlxSprite;
	var infoText:FlxText;

	var autoSaveIcon:FlxSprite;
	var outputTxt:FlxText;

	var selectionStart:FlxPoint = FlxPoint.get();
	var selectionBox:FlxSprite;

	var _shouldReset:Bool = true;
	final initialTool:String;
	public function new(?shouldReset:Bool = true, ?initialTool:String = 'chart')
	{
		this._shouldReset = shouldReset;
		this.initialTool = initialTool;
		super();
	}

	var bg:FlxSprite;
	var theme:ChartingTheme = DEFAULT;

	var copiedNotes:Array<Dynamic> = [];
	var copiedEvents:Array<Dynamic> = [];
	
	var _keysPressedBuffer:Array<Bool> = [];

	var vortexEnabled:Bool = false;
	var waveformEnabled:Bool = false;
	var waveformTarget:WaveformTarget = INST;

	override function create()
	{
		if(Difficulty.list.length < 1) Difficulty.resetList();
		_keysPressedBuffer.resize(keysArray.length);

		if(_shouldReset) Conductor.songPosition = 0;
		persistentUpdate = false;
		FlxG.mouse.visible = true;
		backend.ChartNoteLane.middleStart=8;
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);
		FlxG.sound.list.add(girlfriendVocals);

		vocals.autoDestroy = false;
		vocals.looped = false;
		opponentVocals.autoDestroy = false;
		opponentVocals.looped = true;
		girlfriendVocals.autoDestroy = false;
		girlfriendVocals.looped = false;
		// Stem lengths can differ. The instrumental owns the timeline.
		vocals.looped = opponentVocals.looped = false;
		add(fileDialog);
		audioPicker = new EditorFilePicker();
		add(audioPicker);

		initPsychCamera();
		camUI = new FlxCamera();
		camUI.bgColor.alpha = 0;
		FlxG.cameras.add(camUI, false);

		chartEditorSave = new FlxSave();
		chartEditorSave.bind('chart_editor_data', CoolUtil.getSavePath());

		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.scrollFactor.set();
		add(bg);

		if(chartEditorSave.data.autoSave != null) autoSaveCap = chartEditorSave.data.autoSave;
		if(chartEditorSave.data.backupLimit != null) backupLimit = chartEditorSave.data.backupLimit;
		if(chartEditorSave.data.vortex != null) vortexEnabled = chartEditorSave.data.vortex;

		if(chartEditorSave.data.customBgColor == null) chartEditorSave.data.customBgColor = '303030';
		if(chartEditorSave.data.customGridColors == null || chartEditorSave.data.customGridColors.length < 2)
			chartEditorSave.data.customGridColors = ['DFDFDF', 'BFBFBF'];
		if(chartEditorSave.data.customNextGridColors == null || chartEditorSave.data.customNextGridColors.length < 2)
			chartEditorSave.data.customNextGridColors = ['5F5F5F', '4A4A4A'];
		
		changeTheme(chartEditorSave.data.theme != null ? chartEditorSave.data.theme : DEFAULT, false);

		createGrids();

		waveformSprite = new FlxSprite(gridBg.x + (SHOW_EVENT_COLUMN ? GRID_SIZE : 0), 0).makeGraphic(1, 1, 0x00FFFFFF);
		waveformSprite.scrollFactor.x = 0;
		waveformSprite.visible = false;
		add(waveformSprite);

		dummyArrow = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		dummyArrow.setGraphicSize(GRID_SIZE, GRID_SIZE);
		dummyArrow.updateHitbox();
		dummyArrow.scrollFactor.x = 0;
		add(dummyArrow);

		vortexIndicator = new FlxSprite(gridBg.x - GRID_SIZE, FlxG.height/2).loadGraphic(Paths.image('editors/vortex_indicator'));
		vortexIndicator.setGraphicSize(GRID_SIZE);
		vortexIndicator.updateHitbox();
		vortexIndicator.scrollFactor.set();
		vortexIndicator.active = false;
		updateVortexColor();
		add(vortexIndicator);
		add(strumLineNotes);

		add(behindRenderedNotes);
		add(curRenderedNotes);
		add(movingNotes);

		eventLockOverlay = new FlxSprite(gridBg.x, 0).makeGraphic(1, 1, FlxColor.BLACK);
		eventLockOverlay.alpha = 0.6;
		eventLockOverlay.visible = false;
		eventLockOverlay.scrollFactor.x = 0;
		eventLockOverlay.scale.x = GRID_SIZE;
		eventLockOverlay.updateHitbox();
		add(eventLockOverlay);

		timeLine = new FlxSprite(gridBg.x, 0).makeGraphic(1, 1, FlxColor.WHITE);
		timeLine.setGraphicSize(Std.int(gridBg.width), 4);
		timeLine.updateHitbox();
		timeLine.color=SereinEditorTheme.ACCENT;
		timeLine.screenCenter(Y);
		timeLine.scrollFactor.set();
		add(timeLine);
		
		var startX:Float = gridBg.x;
		var startY:Float = FlxG.height/2;
		vortexIndicator.visible = strumLineNotes.visible = strumLineNotes.active = vortexEnabled;
		if(SHOW_EVENT_COLUMN) startX += GRID_SIZE;

		for (i in 0...Std.int(GRID_PLAYERS * GRID_COLUMNS_PER_PLAYER))
		{
			var note:StrumNote = new StrumNote(startX + (GRID_SIZE * i), startY, i % GRID_COLUMNS_PER_PLAYER, 0);
			note.scrollFactor.set();
			note.playAnim('static');
			note.alpha = 0.4;
			note.updateHitbox();
			if(note.width > note.height)
				note.setGraphicSize(GRID_SIZE);
			else
				note.setGraphicSize(0, GRID_SIZE);
	
			note.updateHitbox();
			note.x += GRID_SIZE/2 - note.width/2;
			note.y += GRID_SIZE/2 - note.height/2;
			strumLineNotes.add(note);
		}

		var columns:Int = 0;
		var iconX:Float = gridBg.x;
		var iconY:Float = 92;
		if(SHOW_EVENT_COLUMN)
		{
			eventIcon = new FlxSprite(0, iconY).loadGraphic(Paths.image('editors/eventIcon'));
			eventIcon.antialiasing = ClientPrefs.data.antialiasing;
			eventIcon.alpha = 0.6;
			eventIcon.setGraphicSize(30, 30);
			eventIcon.updateHitbox();
			eventIcon.scrollFactor.set();
			add(eventIcon);
			eventIcon.x = iconX + (GRID_SIZE * 0.5) - eventIcon.width/2;
			iconX += GRID_SIZE;

			columns++;
		}

		mustHitIndicator = FlxSpriteUtil.drawTriangle(new FlxSprite(0, iconY - 20).makeGraphic(16, 16, FlxColor.TRANSPARENT), 0, 0, 16);
		mustHitIndicator.scrollFactor.set();
		mustHitIndicator.flipY = true;
		mustHitIndicator.offset.x += mustHitIndicator.width/2;
		add(mustHitIndicator);

		var gridStripes:Array<Int> = [];
		for (i in 0...GRID_PLAYERS)
		{
			if(columns > 0) gridStripes.push(columns);
			columns += GRID_COLUMNS_PER_PLAYER;

			var card = new FlxSprite(iconX, 72).makeGraphic(GRID_SIZE*GRID_COLUMNS_PER_PLAYER, 88, SereinEditorTheme.PANEL);
			card.scrollFactor.set();add(card);
			var accent = new FlxSprite(iconX, 157).makeGraphic(GRID_SIZE*GRID_COLUMNS_PER_PLAYER, 3, [0xFFFF788B,0xFFFFC46B,0xFF62D9F3][i]);
			accent.scrollFactor.set();add(accent);
			var icon:HealthIcon = new HealthIcon();
			icon.autoAdjustOffset = false;
			icon.y = iconY;
			icon.alpha = 0.6;
			icon.scrollFactor.set();
			icon.scale.set(0.3, 0.3);
			icon.updateHitbox();
			icon.ID = [2,3,1][i];
			add(icon);
			icons.push(icon);
			var laneLabel=new FlxText(iconX, iconY+48, GRID_SIZE*GRID_COLUMNS_PER_PLAYER, ['OPPONENT','GF','BF PLAYER'][i], 16);
			laneLabel.setFormat(Paths.font('vcr.ttf'),16, [0xFFFF526E,0xFFFFC46B,0xFF4CB7FF][i],CENTER,OUTLINE,FlxColor.BLACK);
			laneLabel.scrollFactor.set();add(laneLabel);if(i==1) middleLaneLabel=laneLabel;
			
			icon.x = iconX + GRID_SIZE * (GRID_COLUMNS_PER_PLAYER/2) - icon.width/2;
			iconX += GRID_SIZE * GRID_COLUMNS_PER_PLAYER;
		}
		prevGridBg.stripes = nextGridBg.stripes = gridBg.stripes = gridStripes;
		
		selectionBox = new FlxSprite().makeGraphic(1, 1, 0xFFFFC46B);
		selectionBox.alpha = 0.4;
		selectionBox.blend = ADD;
		selectionBox.scrollFactor.set();
		selectionBox.visible = false;
		add(selectionBox);

		infoBox = new PsychUIBox(infoBoxPosition.x, infoBoxPosition.y, 330, 180, ['Information']);
		infoBox.scrollFactor.set();
		infoBox.cameras = [camUI];
		infoText = new FlxText(15, 10, 300, '', 14);
		infoText.scrollFactor.set();
		infoBox.getTab('Information').menu.add(infoText);
		add(infoBox);

		mainBox = new PsychUIBox(mainBoxPosition.x, mainBoxPosition.y, 330, 395, ['Charting', 'Data', 'Events', 'Note', 'Section', 'Song', 'Strumlines', 'Camera', 'Event Lab']);
		mainBox.tabHeight = 28;
		mainBox.maxTabsPerRow = 4;
		mainBox.canMinimize = false;
		mainBox.updateTabs();
		mainBox.selectedName = 'Song';
		mainBox.scrollFactor.set();
		mainBox.cameras = [camUI];
		add(mainBox);

		autoSaveIcon = new FlxSprite(50).loadGraphic(Paths.image('editors/autosave'));
		autoSaveIcon.screenCenter(Y);
		autoSaveIcon.scale.set(0.6, 0.6);
		autoSaveIcon.antialiasing = ClientPrefs.data.antialiasing;
		autoSaveIcon.scrollFactor.set();
		autoSaveIcon.alpha = 0;
		add(autoSaveIcon);

		var overviewTitle=new FlxText(20,492,300,'SONG OVERVIEW',12);
		overviewTitle.alignment=CENTER;overviewTitle.color=SereinEditorTheme.MUTED;overviewTitle.scrollFactor.set();add(overviewTitle);
		overview=new FlxSprite(118,516).makeGraphic(13,256,SereinEditorTheme.PANEL,true);
		overview.scale.set(8,0.55);overview.updateHitbox();overview.scrollFactor.set();overview.antialiasing=false;add(overview);
		overviewLine=new FlxSprite(114,516).makeGraphic(112,2,SereinEditorTheme.ACCENT);
		overviewLine.scrollFactor.set();add(overviewLine);
		// save data positions for the UI boxes
		if(chartEditorSave.data.mainBoxPosition != null && chartEditorSave.data.mainBoxPosition.length > 1)
			mainBox.setPosition(chartEditorSave.data.mainBoxPosition[0], chartEditorSave.data.mainBoxPosition[1]);
		if(chartEditorSave.data.infoBoxPosition != null && chartEditorSave.data.infoBoxPosition.length > 1)
			infoBox.setPosition(chartEditorSave.data.infoBoxPosition[0], chartEditorSave.data.infoBoxPosition[1]);
		for(box in [mainBox, infoBox])
			box.setPosition(FlxMath.bound(box.x, 0, FlxG.width - box.bg.width), FlxMath.bound(box.y, 72, FlxG.height - box.bg.height - 30));

		upperBox = new PsychUIBox(16, 72, 330, 300, ['File', 'Edit', 'View']);
		upperBox.scrollFactor.set();
		upperBox.isMinimized = true;
		upperBox.minimizeOnFocusLost = true;
		upperBox.canMove = false;
		upperBox.cameras = [camUI];
		upperBox.bg.visible = false;
		add(upperBox);
		for(box in [mainBox,infoBox,upperBox]) styleEditorBox(box);

		outputTxt = new FlxText(25, FlxG.height - 50, FlxG.width - 50, '', 20);
		outputTxt.borderSize = 2;
		outputTxt.borderStyle = OUTLINE_FAST;
		outputTxt.scrollFactor.set();
		outputTxt.cameras = [camUI];
		outputTxt.alpha = 0;
		add(outputTxt);
		fileDialog.onMessage = function(message) showOutput(message, true);

		if(PlayState.SONG == null) //Atleast try to avoid crashes
		{
			openNewChart();
		}

		updateJsonData();
		
		// TABS
		////// for main box
		addChartingTab();
		addDataTab();
		addEventsTab();
		addNoteTab();
		addSectionTab();
		addSongTab();
		addStrumlinesTab();
		addCameraTab();
		addEventLabTab();
		
		////// for upper box
		addFileTab();
		addEditTab();
		addViewTab();
		buildSereinWorkspace();
		for(box in [mainBox, infoBox, upperBox]) SereinEditorTheme.styleBox(box);
		setAdvancedMode(chartEditorSave.data.simpleMode != null ? chartEditorSave.data.simpleMode == false : chartEditorSave.data.sereinAdvanced == true, false);
		//

		loadMusic();
		reloadNotesDropdowns();
		if(!_shouldReset)
		{
			if(FlxG.sound.music != null) FlxG.sound.music.time = Math.max(0, Conductor.songPosition - Conductor.offset);
			SongAudioPlayback.sync(vocalTracks(), Math.max(0, Conductor.songPosition - Conductor.offset), false, playbackRate);
		}

		reloadNotes();
		updateGridVisibility();

		// CHARACTERS FOR THE DROP DOWNS
		var gameOverCharacters:Array<String> = loadFileList('characters/', 'data/characterList.txt');
		var characterList:Array<String> = gameOverCharacters.filter((name:String) -> (!name.endsWith('-dead') && !name.endsWith('-death')));
		playerDropDown.list = characterList;
		opponentDropDown.list = characterList;
		girlfriendDropDown.list = characterList;

		gameOverCharacters.insert(0, '');
		gameOverCharacters.sort(function(a:String, b:String)
		{
			if((a == '' || a.endsWith('-dead') || a.endsWith('-death')) && !(b == '' || b.endsWith('-dead') || b.endsWith('-death'))) return -1; //Prioritize "-dead" or "-death" characters
			return 0;
		});
		gameOverCharDropDown.list = gameOverCharacters;

		stageDropDown.list = loadFileList('stages/', 'data/stageList.txt');
		onChartLoaded();
		if (!_shouldReset && generatorReturnBaseline != null
			&& generatorReturnBaseline.song == PlayState.SONG.song && generatorReturnBaseline.path == Song.chartPath)
			cleanChartSnapshot = generatorReturnBaseline.clean;
		generatorReturnBaseline = null;
		switch (initialTool)
		{
			case 'camera', 'stage-preview': openLab(false);
			case 'event': mainBox.selectedName = 'Events';
			default:
		}

		var tipText:FlxText = new FlxText(FlxG.width - 210, FlxG.height - 30, 200, 'Press F1 for Help', 20);
		tipText.cameras = [camUI];
		tipText.setFormat(null, 16, FlxColor.WHITE, RIGHT);
		tipText.borderColor = FlxColor.BLACK;
		tipText.scrollFactor.set();
		tipText.borderSize = 1;
		tipText.active = false;
		add(tipText);

		tipBg = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		tipBg.cameras = [camUI];
		tipBg.scale.set(FlxG.width, FlxG.height);
		tipBg.updateHitbox();
		tipBg.scrollFactor.set();
		tipBg.visible = tipBg.active = false;
		tipBg.alpha = 0.6;
		add(tipBg);
		
		fullTipText = new FlxText(0, 0, FlxG.width - 200);
		fullTipText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER);
		fullTipText.cameras = [camUI];
		fullTipText.scrollFactor.set();
		fullTipText.visible = fullTipText.active = false;
		fullTipText.text = [
			"W/S/Mouse Wheel - Move Conductor's Time",
			"A/D - Change Sections",
			"Q/E - Decrease/Increase Note Sustain Length",
			"Hold Shift/Alt to Increase/Decrease move by 4x",
			"",
			"F12 - Preview Chart",
			"Enter - Playtest Chart",
			"Space - Stop/Resume song",
			"",
			"Alt + Click - Select Note(s)",
			"Shift + Click - Select/Unselect Note(s)",
			"Right Click - Selection Box",
			"",
			"R - Reset Section",
			"Shift + R - Go Back to the Start of the Song",
			"Z/X - Zoom in/out",
			"Left/Right - Change Snap",
			#if FLX_PITCH
			"Left Bracket / Right Bracket - Change Song Playback Rate",
			"ALT + Left Bracket / Right Bracket - Reset Song Playback Rate",
			#end
			"",
			"Ctrl + Z - Undo",
			"Ctrl + Y - Redo",
			"Ctrl + X - Cut Selected Notes",
			"Ctrl + C - Copy Selected Notes",
			"Ctrl + V - Paste Copied Notes",
			"Ctrl + A - Select all in current Section",
			"Ctrl + S - Quicksave",
		].join('\n');
		fullTipText.screenCenter();
		add(fullTipText);
		super.create();
	}

	static final GUIDED_TABS:Array<String> = ['Song', 'Note', 'Events', 'Charting'];
	function buildSereinWorkspace():Void
	{
		workflow = new FlxSpriteGroup(20, 80);
		workflow.cameras = [camUI];
		workflow.scrollFactor.set();
		workflow.add(new FlxSprite().makeGraphic(300, 400, SereinEditorTheme.PANEL));
		var heading = new FlxText(14, 10, 272, 'YOUR CHART, STEP BY STEP', 12);
		heading.color = SereinEditorTheme.ACCENT;
		workflow.add(heading);
		var labels = ['1  Set up song & BPM', '2  Place notes', '3  Add events', '4  Listen & playtest'];
		for(index in 0...GUIDED_TABS.length)
		{
			var tabName = GUIDED_TABS[index];
			var button = new PsychUIButton(12, 36 + index * 38, labels[index], function() {
				PsychUIInputText.focusOn = null;
				mainBox.isMinimized = false;
				mainBox.selectedName = tabName;
			}, 276, 32);
			button.text.size = 12;
			button.resize(276, 32);
			workflow.add(button);
			guideButtons.push(button);
		}
		guideText = new FlxText(14, 194, 272, '', 12);
		guideText.color = SereinEditorTheme.TEXT;
		workflow.add(guideText);
		var open = new PsychUIButton(12, 256, 'Open chart...', function() invokeFileAction('Open Chart...'), 134, 28);
		var fresh = new PsychUIButton(154, 256, 'New chart', function() invokeFileAction('New'), 134, 28);
		workflow.add(open); workflow.add(fresh);
		var audioLabel = new FlxText(14, 294, 272, 'IMPORT OGG AUDIO', 11);
		audioLabel.color = SereinEditorTheme.MUTED;
		workflow.add(audioLabel);
		var audioRoles = ['inst', 'mixed', 'player', 'girlfriend', 'opponent'];
		var audioLabels = ['Inst', 'Mixed vocals', 'BF vocals', 'GF vocals', 'Opponent'];
		for(index in 0...audioRoles.length)
		{
			var role = audioRoles[index];
			var button = new PsychUIButton(12 + (index % 3) * 94, 316 + Std.int(index / 3) * 32,
				audioLabels[index], function() importSongAudio(role), 88, 28);
			workflow.add(button);
		}
		audioStatus = new FlxText(12, 382, 276, 'Choose a song name before importing audio.', 10);
		audioStatus.color = SereinEditorTheme.MUTED;
		workflow.add(audioStatus);
		SereinEditorTheme.styleGroup(workflow);
		add(workflow);

		toolbar = new ChartEditorToolbar();
		toolbar.cameras = [camUI];
		add(toolbar);
	}

	function handleToolbar():Bool
	{
		if (toolbar == null) return false;
		var action = toolbar.consumeAction();
		if (action == null) return false;
		if (isMovingNotes || labDragging) { showOutput('Finish moving notes or events first.', true); return true; }
		switch (action)
		{
			case 'play': setSongPlaying(FlxG.sound.music == null || !FlxG.sound.music.playing);
			case 'preview': openEditorPlayState();
			case 'save': saveChart();
			case 'check': inspectCurrentChart();
			case 'undo': undo();
			case 'redo': redo();
			case 'generator': openGenerator();
			case 'tool': selectingTool = !selectingTool;
			case 'mode': setAdvancedMode(!advancedMode);
			case 'camera': openLab(false);
			case 'help':
				setSongPlaying(false);
				openSubState(new EditorGuideSubstate('Chart Editor',
					'1. Setup chooses the song, BPM, instrumental and vocal layout.\n\n2. Place notes by clicking or tapping the grid. Use Tool: Select to choose existing notes without deleting them.\n\n3. Use Listen, Preview or Enter to check the result. Undo and Redo preserve editing history.\n\n4. Generator creates a separate draft from your OGG stems. Back there returns to the current chart.\n\n5. Use Check to inspect the current chart, then save the JSON before leaving. Advanced mode reveals every tab and the File menu.\n\nSpace: play/pause   Ctrl+S: save   F1: complete keyboard controls'));
			case 'back': requestEditorExit();
		}
		updateSereinWorkspace();
		return true;
	}

	/** Inspect an editor snapshot rather than switching states or saving a chart. */
	function inspectCurrentChart():Void
	{
		if (!fileDialog.completed || (audioPicker != null && audioPicker.busy) || subState != null) return;
		if (isMovingNotes || labDragging) { showOutput('Finish moving notes or events before checking.', true); return; }
		PsychUIInputText.focusOn = null;
		setSongPlaying(false);
		try
		{
			var snapshot = chartSnapshot();
			var report = Bytes.ofString(snapshot).length > ChartDoctor.MAX_INPUT_BYTES
				? ChartDoctor.inspect(null) : ChartDoctor.inspect(snapshot);
			openSubState(new ChartDoctorPreviewSubstate(report));
		}
		catch(error:Dynamic) showOutput('Unable to inspect chart: ' + Std.string(error), true);
	}

	function chartSnapshot():String
	{
		updateChartData();
		return haxe.Json.stringify(PlayState.SONG);
	}

	function requestEditorExit():Void
	{
		setSongPlaying(false);
		var leave = function() {
			chartEditorSave.flush();
			ClientPrefs.toggleVolumeKeys(true);
			PlayState.chartingMode = false;
			MusicBeatState.switchState(new MasterEditorMenu());
			FlxG.sound.playMusic(Paths.music('freakyMenu'));
		};
		if (isMovingNotes || labDragging) { showOutput('Finish moving notes or events first.', true); return; }
		if (cleanChartSnapshot != null && chartSnapshot() != cleanChartSnapshot)
			openSubState(new Prompt('Discard unsaved changes and return to the editors?\nCancel to save your chart first.', leave));
		else leave();
	}

	function openGenerator():Void
	{
		if (isMovingNotes || labDragging) { showOutput('Finish moving the selected notes before opening the generator.', true); return; }
		setSongPlaying(false);
		var current = chartSnapshot();
		var open = function() {
			generatorReturnBaseline = {song: PlayState.SONG.song, path: Song.chartPath, clean: cleanChartSnapshot};
			var original:SwagSong = NativeSong.active(PlayState.SONG) ? PlayState.SONG : cast haxe.Json.parse(current);
			chartEditorSave.flush();
			MusicBeatState.switchState(new ChartGeneratorState(original, Song.chartPath, Conductor.songPosition));
		};
		if (cleanChartSnapshot != null && current != cleanChartSnapshot)
			openSubState(new Prompt('This chart has unsaved changes.\nBack in the generator returns to it; opening a generated chart replaces it.\nCancel to save this chart first.', open));
		else open();
	}

	/** Chart timestamps include the offset; the instrumental clock never does. */
	function seekChartTime(chartTime:Float):Void
	{
		if (!Math.isFinite(chartTime)) return;
		if (FlxG.sound.music == null || !audioReady) { Conductor.songPosition = chartTime; return; }
		var audioTime = FlxMath.bound(chartTime - Conductor.offset, 0, Math.max(0, FlxG.sound.music.length - 1));
		FlxG.sound.music.time = audioTime;
		Conductor.songPosition = audioTime + Conductor.offset;
		SongAudioPlayback.sync(vocalTracks(), audioTime, FlxG.sound.music.playing, playbackRate);
	}

	function invokeFileAction(label:String):Void
	{
		for(item in upperBox.getTab('File').menu.members)
			if(Std.isOfType(item, PsychUIButton))
			{
				var button:PsychUIButton = cast item;
				if(button.label.trim() == label && button.onClick != null) { button.onClick(); return; }
			}
	}

	function setAdvancedMode(value:Bool, persist:Bool = true):Void
	{
		PsychUIInputText.focusOn = null;
		advancedMode = value;
		mainBox.setVisibleTabs(value ? null : GUIDED_TABS);
		for(tab in mainBox.tabs)
		{
			tab.text.text = switch(tab.name) { case 'Song': 'Setup'; case 'Charting': 'Listen'; case 'Note': 'Notes'; case 'Strumlines': 'Lanes'; default: tab.name; };
			tab.text.size = value ? 10 : 12;
		}
		upperBox.isMinimized = true;
		upperBox.visible = upperBox.active = value;
		workflow.visible = workflow.active = !value;
		lastGuideTab = null;
		if(persist) { chartEditorSave.data.sereinAdvanced = value; chartEditorSave.data.simpleMode = !value; chartEditorSave.flush(); }
	}

	function updateSereinWorkspace():Void
	{
		if(toolbar == null || PlayState.SONG == null) return;
		toolbar.refresh(FlxG.sound.music != null && FlxG.sound.music.playing, audioReady,
			!isMovingNotes && currentUndo < undoActions.length, !isMovingNotes && currentUndo > 0,
			!advancedMode, selectingTool, '');
		if(lastGuideTab == mainBox.selectedName) return;
		lastGuideTab = mainBox.selectedName;
		guideText.text = switch(lastGuideTab)
		{
			case 'Song': 'Name the song, import Inst, then set BPM. Use Mixed vocals or separate BF / GF / Opponent tracks.';
			case 'Note': 'Click the grid to add or remove a note. Select with Alt + click; Q / E changes sustain. Undo is always available.';
			case 'Events': 'Choose an event, read its description, then click the leftmost grid lane. Values stay with that event.';
			default: 'Space plays or pauses. Preview checks notes; Playtest loads the real stage. Save keeps every lane and event.';
		};
		for(index in 0...guideButtons.length) SereinEditorTheme.styleButton(guideButtons[index], GUIDED_TABS[index] == lastGuideTab);
	}

	function importSongAudio(role:String):Void
	{
		if(audioPicker.busy || !fileDialog.completed) return;
		if (NativeSong.active(PlayState.SONG)) {
			showOutput('Pack audio is read-only. Save a separate chart and reopen it before importing replacement audio.', true);
			return;
		}
		PsychUIInputText.focusOn = null;
		setSongPlaying(false);
		audioPicker.openAudio(function(file) {
			try
			{
				var path = SongAudio.importBytes(backend.Song.resourceName(PlayState.SONG), role, file.bytes);
				if(role != 'inst')
				{
					PlayState.SONG.needsVoices = true;
					allowVocalsCheckBox.checked = true;
					Reflect.setField(PlayState.SONG, 'audioMode', role == 'mixed' ? 'mixed' : 'split');
					audioModeDropDown.selectedLabel = role == 'mixed' ? 'Mixed vocals' : 'Separate voices';
				}
				loadMusic(true);
				loadSection();
				forceDataUpdate = true;
				showOutput('Imported ' + file.name + ' as ' + role + '.');
			}
			catch(error:Dynamic) showOutput('Audio import failed: ' + Std.string(error), true);
		}, null, function(error) showOutput(error, true));
	}

	function editorPointerBlocked():Bool
	{
		if(toolbar != null && toolbar.coversPointer()) return true;
		if(fullTipText != null && fullTipText.visible) return true;
		if(labDragging || (labPreview!=null&&labPreview.visible&&FlxG.mouse.overlaps(labPreview,camUI)))return true;
		if(workflow != null && workflow.visible && FlxG.mouse.overlaps(workflow, camUI)) return true;
		for(box in [mainBox, infoBox, upperBox])
			if(box != null && box.visible && FlxG.mouse.overlaps(box.bg, camUI)) return true;
		return PsychUIInputText.focusOn != null;
	}

	function styleEditorBox(box:PsychUIBox):Void
	{
		SereinEditorTheme.styleBox(box);
	}
	var overview:FlxSprite;
	var overviewLine:FlxSprite;
	var overviewTimer:Float=1;
	function updateOverview(elapsed:Float):Void
	{
		if(overview==null || FlxG.sound.music==null || FlxG.sound.music.length<=0) return;
		var length=FlxG.sound.music.length;
		overviewLine.y=overview.y+FlxMath.bound(Conductor.songPosition/length,0,1)*overview.height;
		overviewTimer+=elapsed;
		if(overviewTimer<0.5) return;
		overviewTimer=0;
		overview.pixels.fillRect(new openfl.geom.Rectangle(0,0,13,256),SereinEditorTheme.PANEL);
		for(note in notes) if(note!=null && !note.isEvent) {
			var x=backend.ChartNoteLane.toVisual(Std.int(note.songData[1]))+1;
			var y=Std.int(FlxMath.bound(note.strumTime/length*255,0,255));
			if(x>0 && x<13) overview.pixels.setPixel32(x,y,note.gfLane ? 0xFFFFC46B : note.mustPress ? 0xFF4CB7FF : 0xFFFF526E);
		}
		for(event in events) if(event!=null) overview.pixels.setPixel32(0,Std.int(FlxMath.bound(event.strumTime/length*255,0,255)),0xFFFFAEAE);
		overview.dirty=true;
	}
	var gridColors:Array<FlxColor>;
	var gridColorsOther:Array<FlxColor>;
	function changeTheme(changeTo:ChartingTheme, ?doSave:Bool = true)
	{
		var oldTheme:ChartingTheme = theme;
		theme = changeTo;
		chartEditorSave.data.theme = changeTo;
		if(doSave) chartEditorSave.flush();

		switch(theme)
		{
			case LIGHT:
				bg.color = 0xFFA0A0A0;
				gridColors = [0xFFDFDFDF, 0xFFBFBFBF];
				gridColorsOther = [0xFF5F5F5F, 0xFF4A4A4A];
			case DARK:
				bg.color = 0xFF222222;
				gridColors = [0xFF3F3F3F, 0xFF2F2F2F];
				gridColorsOther = [0xFF1F1F1F, 0xFF111111];
			case VSLICE:
				bg.color = 0xFF673AB7;
				gridColors = [0xFFD0D0D0, 0xFFAFAFAF];
				gridColorsOther = [0xFF595959, 0xFF464646];
			case CUSTOM:
				bg.color = CoolUtil.colorFromString(chartEditorSave.data.customBgColor);
				gridColors = [CoolUtil.colorFromString(chartEditorSave.data.customGridColors[0]), CoolUtil.colorFromString(chartEditorSave.data.customGridColors[1])];
				gridColorsOther = [CoolUtil.colorFromString(chartEditorSave.data.customNextGridColors[0]), CoolUtil.colorFromString(chartEditorSave.data.customNextGridColors[1])];
			default:
				bg.color = SereinEditorTheme.BASE;
				gridColors = [0xFF19384C, 0xFF20445B];
				gridColorsOther = [0xFF102638, 0xFF142F42];
		}

		if(theme != oldTheme || theme == CUSTOM)
		{
			if(gridBg != null)
			{
				gridBg.loadGrid(gridColors[0], gridColors[1]);
				gridBg.vortexLineEnabled = vortexEnabled;
				gridBg.vortexLineSpace = GRID_SIZE * 4 * curZoom;
			}
			if(prevGridBg != null)
			{
				prevGridBg.loadGrid(gridColorsOther[0], gridColorsOther[1]);
				prevGridBg.vortexLineEnabled = vortexEnabled;
				prevGridBg.vortexLineSpace = GRID_SIZE * 4 * curZoom;
			}
			if(nextGridBg != null)
			{
				nextGridBg.loadGrid(gridColorsOther[0], gridColorsOther[1]);
				nextGridBg.vortexLineEnabled = vortexEnabled;
				nextGridBg.vortexLineSpace = GRID_SIZE * 4 * curZoom;
			}
		}
	}

	function openNewChart()
	{
		var song:SwagSong = {
			song: 'Test',
			notes: [],
			events: [],
			bpm: 150,
			needsVoices: true,
			speed: 1,
			offset: 0,

			player1: 'bf',
			player2: 'dad',
			gfVersion: 'gf',
			stage: 'stage',
			format: 'psych_v1'
		};
		Song.chartPath = null;
		loadChart(song);
	}

	function prepareReload()
	{
		updateJsonData();
		loadMusic();
		reloadNotes();
		onChartLoaded();
		updateHeads(true);
		
		autoSaveTime = 0;
		seekChartTime(Conductor.offset);
		curSec = 0;
		loadSection();
		forceDataUpdate = true;
	}

	function onChartLoaded()
	{
		backend.ChartNoteLane.middleStart=8;editedStrumline=2;
		refreshStrumlineFields();
		refreshCameraFields();
		if(PlayState.SONG == null) return;

		// SONG TAB
		songNameInputText.text = PlayState.SONG.song;
		allowVocalsCheckBox.checked = (PlayState.SONG.needsVoices != false); //If the song for some reason does not have this value, it will be set to true
		if(audioModeDropDown != null) audioModeDropDown.selectedIndex = ['auto', 'mixed', 'split'].indexOf(SongAudio.modeOf(PlayState.SONG));

		bpmStepper.value = PlayState.SONG.bpm;
		scrollSpeedStepper.value = PlayState.SONG.speed;
		var chartOffset = PlayState.SONG.offset;
		Conductor.offset = chartOffset != null && Math.isFinite(chartOffset) ? chartOffset : 0;
		audioOffsetStepper.value = Conductor.offset;

		playerDropDown.selectedLabel = PlayState.SONG.player1;
		opponentDropDown.selectedLabel = PlayState.SONG.player2;
		girlfriendDropDown.selectedLabel = PlayState.SONG.gfVersion;
		stageDropDown.selectedLabel = PlayState.SONG.stage;
		StageData.loadDirectory(PlayState.SONG);

		// DATA TAB
		gameOverCharDropDown.selectedLabel = PlayState.SONG.gameOverChar;
		gameOverSndInputText.text = PlayState.SONG.gameOverSound;
		gameOverLoopInputText.text = PlayState.SONG.gameOverLoop;
		gameOverRetryInputText.text = PlayState.SONG.gameOverEnd;

		noRGBCheckBox.checked = (PlayState.SONG.disableNoteRGB == true);

		noteTextureInputText.text = PlayState.SONG.arrowSkin;
		noteSplashesInputText.text = PlayState.SONG.splashSkin;
		cleanChartSnapshot = chartSnapshot();
	}
	
	var noteSelectionSine:Float = 0;
	var selectedNotes:Array<MetaNote> = [];
	var ignoreClickForThisFrame:Bool = false;
	var outputAlpha:Float = 0;
	var songFinished:Bool = false;

	var fileDialog:FileDialogHandler = new FileDialogHandler();
	var lastFocus:PsychUIInputText;

	var autoSaveTime:Float = 0;
	var autoSaveCap:Int = 2; //in minutes
	var backupLimit:Int = 10;

	var lastBeatHit:Int = 0;
	override function update(elapsed:Float)
	{
		// Android SAF results are delivered by these owned, tokenized pollers.
		fileDialog.update(elapsed);
		if(audioPicker != null) audioPicker.update(elapsed);
		if(!fileDialog.completed || (audioPicker != null && audioPicker.busy))
		{
			lastFocus = PsychUIInputText.focusOn;
			return;
		}
		if (subState != null) { super.update(elapsed); return; }
		if (timingDirty && !isMovingNotes && !labDragging && PsychUIInputText.focusOn == null) refreshChartTiming();
		if (handleToolbar()) return;
		if (PsychUIInputText.focusOn == null && FlxG.keys.justPressed.F2)
		{
			inspectCurrentChart();
			return;
		}
		if (controls.BACK && PsychUIInputText.focusOn == null && !isMovingNotes && !selectionBox.visible)
		{
			requestEditorExit();
			return;
		}
		updateSereinWorkspace();
		if(labPreview!=null){labPreview.visible=labPreviewText.visible=mainBox.selectedName=='Event Lab'&&mainBox.visible&&!mainBox.isMinimized;}
		if(mainBox.selectedName == 'Event Lab'){handleLabPointer();refreshLab();}else labDragging=false;

		for (num => key in keysArray)
			_keysPressedBuffer[num] = FlxG.keys.checkStatus(key, JUST_PRESSED);

		if(autoSaveCap > 0 && !isMovingNotes && !labDragging && PsychUIInputText.focusOn == null)
		{
			autoSaveTime += elapsed / 60.0;
			//trace(autoSaveTime);
			//#if debug if(FlxG.keys.justPressed.J) autoSaveTime += 20/60.0; #end
			if(autoSaveTime >= autoSaveCap #if debug || FlxG.keys.justPressed.NUMPADMULTIPLY #end)
			{
				FlxTween.cancelTweensOf(autoSaveIcon);
				autoSaveTime = 0;
				autoSaveIcon.alpha = 0;
				try
				{
					updateChartData();
					ChartBackups.save(PlayState.SONG, Song.chartPath, backupLimit);
					FlxTween.tween(autoSaveIcon, {alpha: 1}, 0.5, {onComplete: function(_)
						FlxTween.tween(autoSaveIcon, {alpha: 0}, 0.5, {startDelay: 2})
					});
				}
				catch (error:Dynamic)
				{
					showOutput('Autosave failed. Save a copy manually. ' + Std.string(error), true);
				}
			}
		}

		ClientPrefs.toggleVolumeKeys(PsychUIInputText.focusOn == null);

		var lastTime:Float = Conductor.songPosition;
		outputAlpha = Math.max(0, outputAlpha - elapsed);
		var holdingAlt:Bool = FlxG.keys.pressed.ALT;
		var pointerSelect:Bool = holdingAlt || selectingTool;
		if(audioReady && FlxG.sound.music != null)
		{
			if(PsychUIInputText.focusOn == null) //If not typing anything
			{
				if(FlxG.keys.justPressed.F12)
				{
					super.update(elapsed);
					openEditorPlayState();
					lastFocus = PsychUIInputText.focusOn;
					return;
				}
				else if(FlxG.keys.justPressed.F1)
				{
					var vis:Bool = !fullTipText.visible;
					tipBg.visible = tipBg.active = fullTipText.visible = fullTipText.active = vis;
				}

				var goingBack:Bool = false;
				if(FlxG.keys.pressed.RBRACKET || (FlxG.keys.pressed.LBRACKET && (goingBack = true)))
				{
					if(holdingAlt)
					{
						if(playbackRate != 1)
						{
							playbackRate = 1;
							setPitch();
						}
					}
					else
					{
						playbackRate = FlxMath.bound(playbackRate + elapsed * (!goingBack ? 1 : -1), playbackSlider.min, playbackSlider.max);
						setPitch();
					}
					playbackSlider.value = playbackRate;
				}

				if(vortexEnabled && _keysPressedBuffer.contains(true))
				{
					var typeSelected:String = noteTypes[noteTypeDropDown.selectedIndex];
					if(typeSelected != null)
					{
						typeSelected = typeSelected.trim();
						if(typeSelected.length < 1) typeSelected = null;
					}

					var step = Conductor.getStep(Conductor.songPosition) - cachedSectionRow[curSec];
					var interval = 16.0 / curQuant;
					var strumTime = timeAtRow(cachedSectionRow[curSec] + Math.floor(step / interval + 1e-8) * interval);

					trace('Vortex editor press at time: $strumTime');
					var deletedNotes:Array<MetaNote> = [];
					var addedNotes:Array<MetaNote> = [];
					for (num => press in _keysPressedBuffer)
					{
						if(!press) continue;

						// Try to find a note to delete first
						var didDelete:Bool = false;
						for (note in curRenderedNotes)
						{
							if(note == null || note.isEvent) continue;

							if(note.songData[1] == backend.ChartNoteLane.fromVisual(num) && Math.abs(strumTime - note.strumTime) < 1)
							{
								deletedNotes.push(note);
								didDelete = true;
								break;
							}
						}

						if(didDelete) continue;

						// If no notes were found, add a new in its place
						var didAdd:Bool = false;
						var noteSetupData:Array<Dynamic> = [strumTime, backend.ChartNoteLane.fromVisual(num), 0];
						if(typeSelected != null) noteSetupData.push(typeSelected);
	
						var noteAdded:MetaNote = createNote(noteSetupData);
						for (num in sectionFirstNoteID...notes.length)
						{
							var note = notes[num];
							if(note.strumTime >= strumTime)
							{
								notes.insert(num, noteAdded);
								didAdd = true;
								break;
							}
						}
						if(!didAdd) notes.push(noteAdded);
						addedNotes.push(noteAdded);
					}

					if(deletedNotes.length > 0)
					{
						var wasSelected:Bool = false;
						for (note in deletedNotes)
						{
							if(selectedNotes.contains(note))
							{
								selectedNotes.remove(note);
								wasSelected = true;
							}
							notes.remove(note);
						}
						if(wasSelected) onSelectNote();
						addUndoAction(DELETE_NOTE, {notes: deletedNotes});
					}
					if(addedNotes.length > 0)
						addUndoAction(ADD_NOTE, {notes: addedNotes});

					softReloadNotes(true);
				}
				else if(FlxG.keys.justPressed.A != FlxG.keys.justPressed.D && !holdingAlt)
				{
					if(FlxG.sound.music.playing)
						setSongPlaying(false);

					var shiftAdd:Int = FlxG.keys.pressed.SHIFT ? 4 : 1;

					if(FlxG.keys.justPressed.A)
					{
						if(curSec - shiftAdd < 0) shiftAdd = curSec;

						if(shiftAdd > 0)
						{
							loadSection(curSec - shiftAdd);
							seekChartTime(cachedSectionTimes[curSec] + 0.000001);
						}
					}
					else if(FlxG.keys.justPressed.D)
					{
						if(curSec + shiftAdd >= PlayState.SONG.notes.length) shiftAdd = PlayState.SONG.notes.length - curSec - 1;
						
						if(shiftAdd > 0)
						{
							loadSection(curSec + shiftAdd);
							seekChartTime(cachedSectionTimes[curSec] + 0.000001);
						}
					}
				}
				else if(FlxG.keys.justPressed.HOME)
				{
					setSongPlaying(false);
					seekChartTime(Conductor.offset);
					loadSection(0);
				}
				else if(FlxG.keys.justPressed.END)
				{
					setSongPlaying(false);
					seekChartTime(FlxG.sound.music.length - 1 + Conductor.offset);
					loadSection(PlayState.SONG.notes.length - 1);
				}
				else if(FlxG.keys.justPressed.R)
				{
					var timeToGoBack:Float = 0;
					if(!FlxG.keys.pressed.SHIFT) timeToGoBack = cachedSectionTimes[curSec] + (curSec > 0 ? 0.000001 : 0);
					else loadSection(0);
					seekChartTime(timeToGoBack);
				}
				else if(FlxG.keys.pressed.W != FlxG.keys.pressed.S || FlxG.mouse.wheel != 0)
				{
					if(FlxG.sound.music.playing)
						setSongPlaying(false);

					if(mouseSnapCheckBox.checked && FlxG.mouse.wheel != 0)
					{
						var snap = 16.0 / curQuant;
						var ticks = (FlxG.keys.pressed.SHIFT ? 4 : 1) * -FlxG.mouse.wheel;
						if (holdingAlt) snap /= 4;
						var step = Conductor.getStep(FlxG.sound.music.time + Conductor.offset);
						seekChartTime(timeAtRow((Math.round(step / snap) + ticks) * snap));
					}
					else
					{
						var speedMult:Float = (FlxG.keys.pressed.SHIFT ? 4 : 1) * (FlxG.mouse.wheel != 0 ? 4 : 1) / (holdingAlt ? 4 : 1);
						if(FlxG.keys.pressed.W || FlxG.mouse.wheel > 0)
							FlxG.sound.music.time -= Conductor.crochet * speedMult * 1.5 * elapsed / curZoom;
						else if(FlxG.keys.pressed.S || FlxG.mouse.wheel < 0)
							FlxG.sound.music.time += Conductor.crochet * speedMult * 1.5 * elapsed / curZoom;
					}

					FlxG.sound.music.time = FlxMath.bound(FlxG.sound.music.time, 0, FlxG.sound.music.length - 1);
					if(FlxG.sound.music.playing) setSongPlaying(!FlxG.sound.music.playing);
				}
				else if(FlxG.keys.justPressed.SPACE)
				{
					setSongPlaying(!FlxG.sound.music.playing);
				}
			}

			if(!songFinished) Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;
			updateScrollY();
		}

		super.update(elapsed);
		
		if(songFinished)
		{
			onSongComplete();
			lastTime = FlxG.sound.music.time;
			songFinished = false;
		}
		else if(FlxG.sound.music != null)
		{
			synchronizeVocals(lastTime);

			var section = sectionForTime(Conductor.songPosition);
			if (section != curSec) loadSection(section);
			Conductor.bpm = Conductor.getBPMFromSeconds(Conductor.songPosition).bpm;
		}

		if(PsychUIInputText.focusOn == null && lastFocus == null)
		{
			var doCut:Bool = false;
			var canContinue:Bool = true;
			if(FlxG.keys.justPressed.ENTER)
			{
				goToPlayState();
				return;
			}
			else if(FlxG.keys.pressed.CONTROL && !isMovingNotes && (FlxG.keys.justPressed.Z || FlxG.keys.justPressed.Y || FlxG.keys.justPressed.X ||
				FlxG.keys.justPressed.C || FlxG.keys.justPressed.V || FlxG.keys.justPressed.A || FlxG.keys.justPressed.S))
			{
				canContinue = false;
				if(FlxG.keys.justPressed.Z)
					undo();
				else if(FlxG.keys.justPressed.Y)
					redo();
				else if((doCut = FlxG.keys.justPressed.X) || FlxG.keys.justPressed.C) // Cut (Ctrl + X) and Copy (Ctrl + C)
				{
					if(selectedNotes.length > 0)
					{
						copiedNotes = [];
						copiedEvents = [];
						var pushedNotes:Array<Array<Dynamic>> = [];

						for (note in selectedNotes)
						{
							if(note == null) continue;

							var copied:Array<Dynamic> = makeNoteDataCopy(note.songData, note.isEvent);
							pushedNotes.push(copied);
							if(note.isEvent) copiedEvents.push(copied);
							else copiedNotes.push(copied);
						}
						pushedNotes.sort((a:Array<Dynamic>, b:Array<Dynamic>) -> FlxSort.byValues(FlxSort.ASCENDING, a[0], b[0]));
						
						var minTime:Float = pushedNotes[0][0];
						for (note in pushedNotes)
							note[0] -= minTime;
					}
				}
				else if(FlxG.keys.justPressed.V) // Paste (Ctrl + V)
				{
					if(copiedNotes.length > 0 || (!lockedEvents && copiedEvents.length > 0))
					{
						selectionBox.visible = false;
						resetSelectedNotes();
						var movable = backend.ChartNoteLane.canMoveClipboard(copiedNotes);
						selectedNotes = pasteCopiedNotesToSection(true, !lockedEvents, true, !movable);
						if (!movable || selectedNotes.length == 0)
						{
							// A hidden lane has no screen coordinate. Preserve its saved ID.
							selectedNotes = selectedNotes.filter(n -> n.isEvent || backend.ChartNoteLane.isShown(Std.int(n.songData[1])));
							onSelectNote();
						}
						else
						{
							haxe.ds.ArraySort.sort(selectedNotes, PlayState.sortByTime);
							var left = GRID_PLAYERS * GRID_COLUMNS_PER_PLAYER;
							for (note in selectedNotes)
							{
								if (note.isEvent) continue;
								var visualLane = backend.ChartNoteLane.toVisual(note.chartNoteData);
								if (visualLane < left) left = visualLane;
							}
							if (left == GRID_PLAYERS * GRID_COLUMNS_PER_PLAYER) left = 0;
							moveSelectedNotes(backend.ChartNoteLane.fromVisual(left), selectedNotes[0].chartY, true);
						}
					}
				}
				else if(FlxG.keys.justPressed.A) // Select All (Ctrl + A)
				{
					var sel = selectedNotes.copy();
					selectedNotes = curRenderedNotes.members.filter(n -> n != null && (!lockedEvents || !n.isEvent));
					addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
					onSelectNote();
					trace('Notes selected: ' + selectedNotes.length);
				}
				else if(FlxG.keys.justPressed.S) // Save (Ctrl + S)
					saveChart();
			}
			
			if(doCut || FlxG.keys.justPressed.DELETE || FlxG.keys.justPressed.BACKSPACE || (isMovingNotes && (FlxG.mouse.justPressedRight || FlxG.keys.justPressed.ESCAPE))) // Delete button
			{
				if (isMovingNotes) cancelMovingNotes();
				else if(selectedNotes.length > 0)
				{
					var removedNotes:Array<MetaNote> = [];
					var removedEvents:Array<EventMetaNote> = [];
					while(selectedNotes.length > 0)
					{
						var note:MetaNote = selectedNotes.pop();
						if(note == null) continue;
		
						var kind:String = !note.isEvent ? 'note' : 'event';
						trace('Removed $kind at time: ${note.strumTime}');
						if(!note.isEvent)
						{
							notes.remove(note);
							removedNotes.push(note);
						}
						else
						{
							var ev:EventMetaNote = cast (note, EventMetaNote);
							events.remove(ev);
							removedEvents.push(ev);
						}
					}
					selectedNotes = [];
					onSelectNote();
					softReloadNotes();
					addUndoAction(DELETE_NOTE, {notes: removedNotes, events: removedEvents});
				}
			}
			else if(canContinue)
			{
				if(FlxG.keys.justPressed.LEFT != FlxG.keys.justPressed.RIGHT) //Lower/Higher quant
				{
					if(FlxG.keys.justPressed.LEFT)
						curQuant = quantizations[Std.int(Math.max(quantizations.indexOf(curQuant) - 1, 0))];
					else
						curQuant = quantizations[Std.int(Math.min(quantizations.indexOf(curQuant) + 1, quantizations.length - 1))];
					forceDataUpdate = true;
				}
				else if(FlxG.keys.justPressed.Z != FlxG.keys.justPressed.X) //Decrease/Increase Zoom
				{
					if(FlxG.keys.justPressed.Z)
						curZoom = zoomList[Std.int(Math.max(zoomList.indexOf(curZoom) - 1, 0))];
					else
						curZoom = zoomList[Std.int(Math.min(zoomList.indexOf(curZoom) + 1, zoomList.length - 1))];
	
					layoutChart();
					loadSection();
					showOutput('Zoom: ${Math.round(curZoom * 100)}%');
					updateScrollY();
				}
			}
		}

		if(selectionBox.visible)
		{
			if(FlxG.mouse.releasedRight)
			{
				var sel = selectedNotes.copy();
				updateSelectionBox();
				if(!FlxG.keys.pressed.SHIFT && !pointerSelect)
					resetSelectedNotes();

				var selectionBounds = selectionBox.getScreenBounds(null, camUI);
				for (note in curRenderedNotes)
				{
					if(note == null) continue;

					if (lockedEvents && note.isEvent) continue;
					if(!selectedNotes.contains(note) || pointerSelect /*&& FlxG.overlap(selectionBox, note)*/) //overlap doesnt work here
					{
						var noteBounds = note.getScreenBounds(null, camUI);
						noteBounds.top -= scrollY;
						noteBounds.bottom -= scrollY;

						if(selectionBounds.overlaps(noteBounds))
						{
							if(pointerSelect && selectedNotes.contains(note))
							{
								selectedNotes.remove(note);
								note.colorTransform.redMultiplier = note.colorTransform.greenMultiplier = note.colorTransform.blueMultiplier = 1;
								if(note.animation.curAnim != null) note.animation.curAnim.curFrame = 0;
							}
							else selectedNotes.push(note);
							onSelectNote();
						}
					}
				}
				selectionBox.visible = false;
				addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
			}
			else if(FlxG.mouse.justMoved)
				updateSelectionBox();
		}
		else if(FlxG.mouse.pressedRight && !editorPointerBlocked() && (FlxG.mouse.deltaScreenX != 0 || FlxG.mouse.deltaScreenY != 0))
		{
			selectionBox.setPosition(FlxG.mouse.screenX, FlxG.mouse.screenY);
			selectionStart.set(FlxG.mouse.screenX, FlxG.mouse.screenY);
			selectionBox.visible = true;
			updateSelectionBox();
		}
		
		if(FlxG.mouse.justPressed && editorPointerBlocked())
			ignoreClickForThisFrame = true;

		var minX:Float = gridBg.x;
		if(SHOW_EVENT_COLUMN && lockedEvents) minX += GRID_SIZE;

		if(isMovingNotes && FlxG.mouse.justReleased)
			stopMovingNotes();

		if(!editorPointerBlocked() && FlxG.mouse.x >= minX && FlxG.mouse.x < gridBg.x + gridBg.width)
		{
			var diffX:Float = FlxG.mouse.x - gridBg.x;
			var diffY:Float = FlxG.mouse.y - gridBg.y;
			if(!FlxG.keys.pressed.SHIFT)
			{
				var increment = GRID_SIZE * curZoom * 16.0 / curQuant;
				diffY = Math.floor(diffY / increment) * increment;
			}

			if(nextGridBg.visible) diffY = Math.min(diffY, gridBg.height + nextGridBg.height);
			else diffY = Math.min(diffY, gridBg.height);

			if(prevGridBg.visible) diffY = Math.max(diffY, -prevGridBg.height);
			else diffY = Math.max(diffY, 0);

			var noteData:Int = Math.floor(diffX / GRID_SIZE);
			dummyArrow.visible = !selectionBox.visible;
			dummyArrow.x = gridBg.x + noteData * GRID_SIZE;
			if(SHOW_EVENT_COLUMN)
				noteData--;
			noteData = backend.ChartNoteLane.fromVisual(noteData);

			dummyArrow.y = gridBg.y + diffY;

			if(isMovingNotes)
			{
				// Move note data
				var nData:Int = backend.ChartNoteLane.toVisual(Std.int(Math.max(0, noteData)));
				if(movingNotesLastData != nData)
				{
					var isFirst:Bool = true;
					var movingNotesMinData:Int = 0;
					var movingNotesMaxData:Int = 0;
					for (note in selectedNotes) //Find boundaries first
					{
						if(note == null || note.isEvent) continue;
	
						var data:Int = backend.ChartNoteLane.toVisual(Std.int(note.songData[1]));
						if(isFirst || data < movingNotesMinData) movingNotesMinData = data;
						if(data > movingNotesMaxData) movingNotesMaxData = data;
						isFirst = false;
					}

					var diff:Int = nData - movingNotesLastData;
					var maxn:Int = (GRID_PLAYERS * GRID_COLUMNS_PER_PLAYER) - 1;
					movingNotesMinData += diff;
					movingNotesMaxData += diff;
					if(movingNotesMinData < 0)
						diff -= movingNotesMinData;
					else if(movingNotesMaxData > maxn)
						diff -= movingNotesMaxData - maxn;

					for (note in movingNotes)
					{
						if(note == null || note.isEvent) continue; //Events shouldn't change note data as they don't have one

						note.changeNoteData(backend.ChartNoteLane.fromVisual(backend.ChartNoteLane.toVisual(Std.int(note.songData[1])) + diff));
						positionNoteXByData(note);
					}
				}
				movingNotesLastData = nData;

				// Move note strum time
				if(dummyArrow.y != movingNotesLastY)
				{
					var diff:Float = dummyArrow.y - movingNotesLastY;
					for (note in movingNotes)
					{
						if (note == null) continue;
						var row = Conductor.getStep(note.strumTime) + diff / (GRID_SIZE * curZoom);
						note.setStrumTime(Math.max(-5000, timeAtRow(row)));
						positionNoteYOnTime(note);
						if (note.isEvent) cast(note, EventMetaNote).updateEventText();
					}
					movingNotesLastY = dummyArrow.y;
				}
			}
			else if(FlxG.mouse.justPressed && !ignoreClickForThisFrame)
			{
				if(FlxG.keys.pressed.CONTROL && FlxG.mouse.justPressed && !labDragging)
				{
					if(selectedNotes.length > 0)
						moveSelectedNotes(noteData, dummyArrow.y);
					else
						showOutput('You must select notes to move them!', true);
				}
				else if(FlxG.mouse.x >= gridBg.x && FlxG.mouse.x < gridBg.x + gridBg.width)
				{
					var closeNotes:Array<MetaNote> = curRenderedNotes.members.filter(function(note:MetaNote)
					{
						var chartY:Float = FlxG.mouse.y - note.chartY;
						return ((note.isEvent && noteData < 0) || (!note.isEvent && note.songData[1] == noteData)) && chartY >= 0 && chartY < GRID_SIZE;
					});
					haxe.ds.ArraySort.sort(closeNotes, function(a:MetaNote, b:MetaNote) {
						var y = FlxG.mouse.y - GRID_SIZE / 2;
						return Reflect.compare(Math.abs(a.chartY - y), Math.abs(b.chartY - y));
					});

					var closest = closeNotes[0];
					if(closest != null && (!closest.isEvent || !lockedEvents))
					{
						if(FlxG.keys.pressed.SHIFT || pointerSelect) // Select Note/Event
						{
							var sel = selectedNotes.copy();
							if(!selectedNotes.contains(closest))
							{
								selectedNotes.push(closest);
								addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
							}
							else if(!pointerSelect)
							{
								resetSelectedNotes();
								selectedNotes.remove(closest);
								addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
							}
							trace('Notes selected: ' + selectedNotes.length);
						}
						else if(!FlxG.keys.pressed.CONTROL) // Remove Note/Event
						{
							var kind:String = !closest.isEvent ? 'note' : 'event';
							trace('Removed $kind at time: ${closest.strumTime}');
							if(!closest.isEvent)
								notes.remove(closest);
							else
								events.remove(cast (closest, EventMetaNote));

							selectedNotes.remove(closest);
							curRenderedNotes.remove(closest, true);
							addUndoAction(DELETE_NOTE, !closest.isEvent ? {notes: [closest]} : {events: [closest]});
						}
						onSelectNote();
						forceDataUpdate = true;
					}
					else if(!pointerSelect && FlxG.mouse.y >= gridBg.y && FlxG.mouse.y < gridBg.y + gridBg.height) // Add note
					{
						var strumTime = timeAtRow(cachedSectionRow[curSec] + diffY / (GRID_SIZE * curZoom));
						if(noteData >= 0)
						{
							trace('Added note at time: $strumTime');
							var didAdd:Bool = false;

							var noteSetupData:Array<Dynamic> = [strumTime, noteData, 0];
							var typeSelected:String = noteTypes[Std.int(Math.max(0, noteTypeDropDown.selectedIndex))].trim();
							if(typeSelected != null && typeSelected.length > 0)
								noteSetupData.push(typeSelected);

							var noteAdded:MetaNote = createNote(noteSetupData);
							for (num in sectionFirstNoteID...notes.length)
							{
								var note = notes[num];
								if(note.strumTime >= strumTime)
								{
									notes.insert(num, noteAdded);
									didAdd = true;
									break;
								}
							}
							if(!didAdd) notes.push(noteAdded);

							if(!pointerSelect)
								resetSelectedNotes();

							selectedNotes.push(noteAdded);
							addUndoAction(ADD_NOTE, {notes: [noteAdded]});
						}
						else if(!lockedEvents)
						{
							trace('Added event at time: $strumTime');
							var didAdd:Bool = false;

							var eventAdded:EventMetaNote = createEvent([strumTime, [[eventsList[Std.int(Math.max(eventDropDown.selectedIndex, 0))][0], value1InputText.text, value2InputText.text]]]);
							for (num in sectionFirstEventID...events.length)
							{
								var event = events[num];
								if(event.strumTime > strumTime)
								{
									events.insert(num, eventAdded);
									didAdd = true;
									break;
								}
							}
							if(!didAdd) events.push(eventAdded);

							if(!pointerSelect)
								resetSelectedNotes();

							selectedNotes.push(eventAdded);
							addUndoAction(ADD_NOTE, {events: [eventAdded]});
						}
						onSelectNote();
						softReloadNotes();
					}
				}
			}
		}
		else if(!ignoreClickForThisFrame)
		{
			if(FlxG.mouse.justPressed)
				resetSelectedNotes();

			dummyArrow.visible = false;
		}
		ignoreClickForThisFrame = false;

		if(Conductor.songPosition != lastTime || forceDataUpdate)
		{
			var curTime:String = FlxStringUtil.formatTime(Conductor.songPosition / 1000, true);
			var songLength:String = (FlxG.sound.music != null) ? FlxStringUtil.formatTime(FlxG.sound.music.length / 1000, true) : '???';
			var str:String =  '$curTime / $songLength' +
							  '\n\nSection: $curSec' +
							  '\nBeat: $curBeat' +
							  '\nStep: $curStep' +
							  '\n\nBeat Snap: ${curQuant} / 16' +
							  '\nSelected: ${selectedNotes.length}';

			if(str != infoText.text)
			{
				infoText.text = str;
				if(infoText.autoSize) infoText.autoSize = false;
			}

			var vortexPlaying:Bool = (vortexEnabled && FlxG.sound.music != null && FlxG.sound.music.playing);
			var canPlayHitSound:Bool = (FlxG.sound.music != null && FlxG.sound.music.playing && lastTime < Conductor.songPosition);
			var hitSoundPlayer:Bool = (hitsoundPlayerStepper.value > 0);
			var hitSoundOpp:Bool = (hitsoundOpponentStepper.value > 0);
			var hitSoundGF:Bool = (hitsoundGFStepper.value > 0);
			for (note in curRenderedNotes)
			{
				if(note == null || note.isEvent) continue;

				note.alpha = (note.strumTime >= Conductor.songPosition) ? 1 : 0.6;
				if(Conductor.songPosition > note.strumTime && lastTime <= note.strumTime)
				{
					if(canPlayHitSound)
					{
						if(note.gfLane)
						{
							if(hitSoundGF) FlxG.sound.play(Paths.sound('hitsound'), hitsoundGFStepper.value);
							hitSoundGF = false;
						}
						else if(hitSoundPlayer && note.mustPress)
						{
							FlxG.sound.play(Paths.sound('hitsound'), hitsoundPlayerStepper.value);
							hitSoundPlayer = false;
						}
						else if(hitSoundOpp && !note.mustPress)
						{
							FlxG.sound.play(Paths.sound('hitsound'), hitsoundOpponentStepper.value);
							hitSoundOpp = false;
						}
					}

					if(vortexPlaying)
					{
						var strumNote:StrumNote = strumLineNotes.members[backend.ChartNoteLane.toVisual(Std.int(note.songData[1]))];
						if(strumNote != null)
						{
							strumNote.playAnim('confirm', true);
							strumNote.resetAnim = Math.max(Conductor.stepCrochet * 1.25, note.sustainLength) / 1000 / playbackRate;
						}
					}
				}
			}
			forceDataUpdate = false;
			
			// moved from beatHit()
			if(metronomeStepper.value > 0 && lastBeatHit != curBeat)
				FlxG.sound.play(Paths.sound('Metronome_Tick'), metronomeStepper.value);

			lastBeatHit = curBeat;
		}

		if(selectedNotes.length > 0)
		{
			noteSelectionSine += elapsed;
			var sineValue:Float = 0.75 + Math.cos(Math.PI * noteSelectionSine * (isMovingNotes ? 8 : 2)) / 4;
			//trace(sineValue);

			var canResize = PsychUIInputText.focusOn == null && lastFocus == null && !isMovingNotes;
			var qPress = canResize && FlxG.keys.justPressed.Q;
			var ePress = canResize && FlxG.keys.justPressed.E;
			var addSus = (FlxG.keys.pressed.SHIFT ? 4 : 1) * (Conductor.stepCrochet / 2);
			if(qPress) addSus *= -1;

			if(qPress != ePress && selectedNotes.length != 1)
				susLengthStepper.value += addSus;

			for (note in selectedNotes)
			{
				if(note == null || !note.exists) continue;

				if(!note.isEvent)
				{
					if(qPress != ePress)
					{
						var end = note.strumTime + note.sustainLength;
						var delta = (FlxG.keys.pressed.SHIFT ? 2.0 : 0.5) * (qPress ? -1 : 1);
						var length = timeAtRow(Conductor.getStep(end) + delta) - note.strumTime;
						note.setSustainLength(length, Conductor.getBPMFromSeconds(note.strumTime).stepCrochet, curZoom);
						if(selectedNotes.length == 1)
							susLengthStepper.value = note.sustainLength;
					}
					note.animation.update(elapsed); //let selected notes be animated for better visibility
				}
				note.colorTransform.redMultiplier = note.colorTransform.greenMultiplier = note.colorTransform.blueMultiplier = sineValue;
			}
		}
		else noteSelectionSine = 0;

		outputTxt.alpha = outputAlpha;
		outputTxt.visible = (outputAlpha > 0);
		FlxG.camera.scroll.y = scrollY;
		updateOverview(elapsed);
		lastFocus = PsychUIInputText.focusOn;
	}

	function moveSelectedNotes(noteData:Int, lastY:Float, paste:Bool = false):Void
	{
		if (isMovingNotes) return;
		dragOriginalNotes = [];
		dragOriginalEvents = [];
		draggingPaste = paste;
		for (note in selectedNotes)
		{
			if (note == null || (note.isEvent && lockedEvents)) continue;
			if (!note.isEvent)
			{
				notes.remove(note);
				if (!paste) dragOriginalNotes.push(note);
				movingNotes.add(paste ? note : createNote(note.songData.copy(), sectionForTime(note.strumTime)));
			}
			else
			{
				var event:EventMetaNote = cast note;
				events.remove(event);
				if (!paste) dragOriginalEvents.push(event);
				var moved = paste ? event : createEvent(makeNoteDataCopy(note.songData, true));
				moved.chartOrder = event.chartOrder;
				movingNotes.add(moved);
			}
		}
		selectedNotes = movingNotes.members.copy();
		isMovingNotes = selectedNotes.length > 0;
		movingNotesLastY = lastY;
		movingNotesLastData = backend.ChartNoteLane.toVisual(noteData);
		movingNotes.sort(cast PlayState.sortByTime);
		softReloadNotes();
	}

	function cancelMovingNotes():Void
	{
		resetSelectedNotes();
		for (note in movingNotes) if (note != null) note.destroy();
		movingNotes.clear();
		isMovingNotes = false;
		if (!draggingPaste) actionPushNotes(dragOriginalNotes, dragOriginalEvents);
		else softReloadNotes();
		dragOriginalNotes = [];
		dragOriginalEvents = [];
		draggingPaste = false;
		onSelectNote();
	}

	function stopMovingNotes():Void
	{
		if (!isMovingNotes) return;
		var pushedNotes:Array<MetaNote> = [];
		var pushedEvents:Array<EventMetaNote> = [];
		for (note in movingNotes)
		{
			if (note == null) continue;
			if (note.isEvent) pushedEvents.push(cast note);
			else pushedNotes.push(note);
		}
		movingNotes.clear();
		isMovingNotes = false;
		if (draggingPaste) addUndoAction(ADD_NOTE, {notes: pushedNotes, events: pushedEvents});
		else addUndoAction(MOVE_NOTE, {originalNotes: dragOriginalNotes, originalEvents: dragOriginalEvents,
			movedNotes: pushedNotes, movedEvents: pushedEvents});
		dragOriginalNotes = [];
		dragOriginalEvents = [];
		draggingPaste = false;
		actionPushNotes(pushedNotes, pushedEvents);
		onSelectNote();
	}

	function makeNoteDataCopy(originalData:Array<Dynamic>, isEvent:Bool)
	{
		var dataCopy:Array<Dynamic> = originalData.copy();
		if(isEvent) dataCopy[1] = ChartEvents.copyGroup(dataCopy[1]);
		return dataCopy;
	}

	function updateScrollY()
	{
		scrollY = Conductor.getStep(Conductor.songPosition) * GRID_SIZE * curZoom - FlxG.height / 2;
	}

	function updateSelectionBox()
	{
		var diffX:Float = FlxG.mouse.screenX - selectionStart.x;
		var diffY:Float = FlxG.mouse.screenY - selectionStart.y;
		selectionBox.setPosition(selectionStart.x, selectionStart.y);

		if(diffX < 0) //Fixes negative X scale
		{
			diffX = Math.abs(diffX);
			selectionBox.x -= diffX;
		}
		if(diffY < 0) //Fixes negative Y scale
		{
			diffY = Math.abs(diffY);
			selectionBox.y -= diffY;
		}
		selectionBox.scale.set(diffX, diffY);
		selectionBox.updateHitbox();
	}

	function showOutput(message:String, isError:Bool = false)
	{
		trace(message);
		outputTxt.text = message;
		outputTxt.y = FlxG.height - outputTxt.height - 30;
		outputAlpha = 4;
		if(isError)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.6);
			outputTxt.color = FlxColor.RED;
		}
		else
		{
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
			outputTxt.color = FlxColor.WHITE;
		}
	}

	function resetSelectedNotes()
	{
		for (note in selectedNotes)
		{
			if(note == null || !note.exists) continue;

			note.colorTransform.redMultiplier = note.colorTransform.greenMultiplier = note.colorTransform.blueMultiplier = 1;
			if(note.animation.curAnim != null) note.animation.curAnim.curFrame = 0;
		}
		selectedNotes = [];
		onSelectNote();
		forceDataUpdate = true;
	}

	function onSelectNote()
	{
		finishEventTyping();
		selectedEventText.visible = false;
		if(selectedNotes.length == 1) //Only one note selected
		{
			var note:MetaNote = selectedNotes[0];
			strumTimeStepper.value = note.strumTime;
			if(!note.isEvent)
			{
				susLengthLastVal = susLengthStepper.value = note.sustainLength;
				noteTypeDropDown.selectedIndex = Std.int(Math.max(0, noteTypes.indexOf(note.noteType)));
			}
			else
			{
				susLengthLastVal = susLengthStepper.value = 0;
				noteTypeDropDown.selectedLabel = '';
				updateSelectedEventText();
			}
		}
		else if(selectedNotes.length > 1)
		{
			susLengthStepper.min = -susLengthStepper.max;
			susLengthLastVal = susLengthStepper.value = 0;
			strumTimeStepper.value = selectedNotes[0].strumTime;
			noteTypeDropDown.selectedLabel = '';
			eventDropDown.selectedLabel = '';
			value1InputText.text = '';
			value2InputText.text = '';
		}
		forceDataUpdate = true;
	}

	function updateSelectedEventText()
	{
		if(selectedNotes.length == 1 && selectedNotes[0].isEvent)
		{
			var eventNote:EventMetaNote = cast (selectedNotes[0], EventMetaNote);
			curEventSelected = Std.int(FlxMath.bound(curEventSelected, 0, eventNote.events.length - 1));
			selectedEventText.text = 'Selected Event: ${curEventSelected + 1} / ${eventNote.events.length}';
			selectedEventText.visible = true;
			
			var item = eventNote.events[curEventSelected];
			var id = findEvent(item[0]);
			if (id < 0)
			{
				id = registerEvent(item[0], CHART_EVENT_HELP);
				refreshEventChoices();
			}
			eventDropDown.selectedIndex = id;
			eventDescriptionText.text = eventsList[id][1];
			value1InputText.text = ChartEvents.text(item[1]);
			value2InputText.text = ChartEvents.text(item[2]);
		}
		else selectedEventText.visible = false;
	}

	function createGrids()
	{
		var destroyed:Bool = false;
		var stripes:Array<Int> = null;
		if(prevGridBg != null)
		{
			stripes = prevGridBg.stripes;
			remove(prevGridBg);
			remove(gridBg);
			remove(nextGridBg);
			prevGridBg = FlxDestroyUtil.destroy(prevGridBg);
			gridBg = FlxDestroyUtil.destroy(gridBg);
			nextGridBg = FlxDestroyUtil.destroy(nextGridBg);
			destroyed = true;
		}

		var columnCount:Int = (GRID_COLUMNS_PER_PLAYER * GRID_PLAYERS) + (SHOW_EVENT_COLUMN ? 1 : 0);
		gridBg = new ChartingGridSprite(columnCount, gridColors[0], gridColors[1]);
		gridBg.screenCenter(X);

		prevGridBg = new ChartingGridSprite(columnCount, gridColorsOther[0], gridColorsOther[1]);
		nextGridBg = new ChartingGridSprite(columnCount, gridColorsOther[0], gridColorsOther[1]);
		prevGridBg.x = nextGridBg.x = gridBg.x;
		prevGridBg.stripes = nextGridBg.stripes = gridBg.stripes = stripes;
		
		if(destroyed)
		{
			insert(getFirstNull(), prevGridBg);
			insert(getFirstNull(), nextGridBg);
			insert(getFirstNull(), gridBg);
			loadSection();
		}
		else
		{
			add(prevGridBg);
			add(nextGridBg);
			add(gridBg);
		}
	}

	var cachedSectionRow:Array<Float>;
	var cachedSectionTimes:Array<Float>;
	var cachedSectionCrochets:Array<Float>;
	var cachedSectionBPMs:Array<Float>;
	function canOpenChart(song:SwagSong):Bool
	{
		var reason = Song.editorError(song);
		if (reason == null) return true;
		showOutput('Kept the open song. ' + reason, true);
		return false;
	}

	function loadChart(song:SwagSong)
	{
		if (!NativeSong.active(song)) NativeSong.clear();
		PlayState.SONG = song;
		StageData.loadDirectory(PlayState.SONG);
		Conductor.bpm = PlayState.SONG.bpm;
	}

	function loadMusic(?killAudio:Bool = false)
	{
		setSongPlaying(false);
		var authoredOffset:Dynamic = Reflect.field(PlayState.SONG, 'offset');
		Conductor.offset = authoredOffset == null ? 0 : Std.parseFloat(Std.string(authoredOffset));
		if (!Math.isFinite(Conductor.offset)) Conductor.offset = 0;
		var time:Float = Math.max(0, Conductor.songPosition - Conductor.offset);
		audioReady = false;
		disposeExtraVocals();
		audioSelection = null;
		for(track in vocalTracks()) { @:privateAccess track.cleanup(true); }
		if(FlxG.sound.music != null) FlxG.sound.music.stop();
		// No old song or placeholder beep can remain behind a failed import.
		if(FlxG.sound.music == null) FlxG.sound.music = new FlxSound();
		else { @:privateAccess FlxG.sound.music.cleanup(true); }

		if(killAudio)
		{
			var keys:Array<String> = [];
			for(key => sound in Paths.currentTrackedSounds)
				if(key.contains('/songs/${Paths.formatToSongPath(PlayState.SONG.song)}/') || key.contains('/song/${Paths.formatToSongPath(PlayState.SONG.song)}/')) keys.push(key);
			for(key in keys)
			{
				var sound = Paths.currentTrackedSounds.get(key);
				if(sound != null) sound.close();
				Assets.cache.clear(key);
				Paths.currentTrackedSounds.remove(key);
				Paths.localTrackedAssets.remove(key);
			}
		}
		try
		{
			audioSelection = NativeSong.active(PlayState.SONG) ? NativeSong.audio() : SongAudio.resolve(backend.Song.resourceName(PlayState.SONG), {
				mode: SongAudio.modeOf(PlayState.SONG), player: characterData.vocalsP1,
				opponent: characterData.vocalsP2, girlfriend: characterData.vocalsP3
			});
			if (!NativeSong.active(PlayState.SONG)) audioSelection.applyOffsets(PlayState.SONG);
			vocals.setDelay(audioSelection.playerOffset);
			opponentVocals.setDelay(audioSelection.opponentOffset);
			var instrumental = SongAudio.load(audioSelection.instrumental,'inst');
			if(instrumental == null) throw 'Instrumental not found. Import Inst.ogg for this song.';
			FlxG.sound.playMusic(instrumental, 0, false);
			FlxG.sound.music.pause();
			FlxG.sound.music.time = time;
			FlxG.sound.music.onComplete = function() songFinished = true;
			audioReady = FlxG.sound.music.length > 0;
			if(!audioReady) throw 'The instrumental could not be decoded.';
			if(PlayState.SONG.needsVoices)
			{
				var paths = audioSelection.vocalPaths();
				var primary:Array<VocalTrack> = [vocals,opponentVocals,girlfriendVocals];
				for(index in 0...paths.length)
				{
					var sound = SongAudio.load(paths[index]);
					if(sound == null || sound.length <= 0) continue;
					var role = audioSelection.vocalRole(index);
					var track = index < 3 ? primary[index] : new VocalTrack(role,audioSelection.offsetForRole(role));
					track.loadEmbedded(sound, false, false);
					track.autoDestroy = false;
					track.volume = 0;
					if (index >= 3) {
						extraVocals.push(track);
						FlxG.sound.list.add(track);
					}
				}
				SongAudioPlayback.sync(vocalTracks(), time, false, playbackRate);
			}
			if(audioStatus != null) audioStatus.text = 'Audio: ' + (audioSelection.mode == 'mixed' ? 'Inst + mixed vocals' : 'Inst + separate voices');
			if(audioSelection.warnings.length > 0) showOutput(audioSelection.warnings.join(' / '), true);
		}
		catch(error:Dynamic)
		{
			if(audioStatus != null) audioStatus.text = audioReady ? 'Instrumental ready; check vocals.' : 'Import Inst to hear this chart.';
			showOutput(Std.string(error), true);
		}
		#if DISCORD_ALLOWED
		DiscordClient.changePresence('Chart Editor', 'Song: ' + PlayState.SONG.song);
		#end
		updateAudioVolume();
		setPitch();
		_cacheSections();
	}

	function onSongComplete()
	{
		trace('song completed');
		setSongPlaying(false);
		seekChartTime(FlxG.sound.music.length - 1 + Conductor.offset);
		curSec = PlayState.SONG.notes.length - 1;
		forceDataUpdate = true;
	}

	function updateAudioVolume()
	{
		if(instVolumeStepper == null) return;
		if(FlxG.sound.music != null) FlxG.sound.music.volume = instVolumeStepper.value;
		vocals.volume = playerVolumeStepper.value;
		opponentVocals.volume = opponentVolumeStepper.value;
		girlfriendVocals.volume = girlfriendVolumeStepper.value;
		if(instMuteCheckBox.checked && FlxG.sound.music != null) FlxG.sound.music.volume = 0;
		if(playerMuteCheckBox.checked) vocals.volume = 0;
		if(opponentMuteCheckBox.checked) opponentVocals.volume = 0;
		if(girlfriendMuteCheckBox.checked) girlfriendVocals.volume = 0;
		for (track in extraVocals) track.volume = track.role == 0 ? vocals.volume : opponentVocals.volume;
	}

	var playbackRate:Float = 1;
	function setPitch(?value:Null<Float>)
	{
		if(value == null) value = playbackRate;
		SongAudioPlayback.setPitch([FlxG.sound.music].concat(vocalTracks()), value);
	}

	function setSongPlaying(doPlay:Bool)
	{
		if(FlxG.sound.music == null) return;
		if(doPlay && !audioReady) { showOutput('Import an instrumental in Setup before playing.', true); return; }
		if(doPlay) { if(FlxG.sound.music.time < 0) FlxG.sound.music.time = 0; FlxG.sound.music.play(); }
		else FlxG.sound.music.pause();
		SongAudioPlayback.sync(vocalTracks(), FlxG.sound.music.time, doPlay, playbackRate);
		updateAudioVolume();
		for(note in strumLineNotes)
		{
			note.alpha = doPlay ? 1 : 0.4;
			if(!doPlay) { note.playAnim('static'); note.resetAnim = 0; }
		}
	}

	function synchronizeVocals(previousChartTime:Float):Void
	{
		if(!audioReady || FlxG.sound.music == null) return;
		var master = FlxG.sound.music;
		if (master.playing) SongAudioPlayback.correctDrift(vocalTracks(),master.time,playbackRate,30);
		else if (previousChartTime != master.time + Conductor.offset) SongAudioPlayback.sync(vocalTracks(),master.time,false,playbackRate);
	}

	function reloadNotes()
	{
		selectedNotes = [];
		for (note in notes) if(note != null) note.destroy();
		for (event in events) if(event != null) event.destroy();
		notes = [];
		events = [];
		nextEventOrder = 0;
		resetEditorHistory();
		labNote = null;
		labDragging = false;
		labLast = -1;
		curEventSelected = 0;
		selectedEventText.visible = false;

		for (secNum => section in PlayState.SONG.notes)
			for (note in section.sectionNotes)
				if(note != null)
					notes.push(createNote(note, secNum));

		for (eventNum => event in PlayState.SONG.events)
			if(event != null) // keep every authored event, including events beyond the audio end
				events.push(createEvent(event));

		notes.sort(PlayState.sortByTime);
		haxe.ds.ArraySort.sort(events, compareEvents);

		trace('Note count: ${notes.length}');
		trace('Events count: ${events.length}');
		loadSection();
	}

	function createNote(note:Dynamic, ?secNum:Null<Int> = null)
	{
		if(secNum == null) secNum = sectionForTime(note[0]);
		var section = PlayState.SONG.notes[secNum];

		var daStrumTime:Float = note[0];
		var daNoteData:Int = Std.int(note[1] % GRID_COLUMNS_PER_PLAYER);
		var gottaHitNote:Bool = backend.ChartNoteLane.isPlayer(Std.int(note[1]));

		var swagNote:MetaNote = new MetaNote(daStrumTime, daNoteData, note);
		swagNote.mustPress = gottaHitNote;
		swagNote.loadSustain();
		swagNote.gfLane = backend.ChartNoteLane.isGf(Std.int(note[1]));
		swagNote.gfNote = swagNote.gfLane || (section.gfSection && gottaHitNote == section.mustHitSection);
		swagNote.noteType = note[3];
		swagNote.scrollFactor.x = 0;
		var txt:FlxText = swagNote.findNoteTypeText(swagNote.noteType != null ? noteTypes.indexOf(swagNote.noteType) : 0);
		if(txt != null) txt.visible = showNoteTypeLabels;

		swagNote.updateHitbox();
		if(swagNote.width > swagNote.height)
			swagNote.setGraphicSize(GRID_SIZE);
		else
			swagNote.setGraphicSize(0, GRID_SIZE);

		swagNote.updateHitbox();
		swagNote.active = false;
		positionNoteXByData(swagNote);
		positionNoteYOnTime(swagNote);
		return swagNote;
	}

	var timingDirty:Bool = false;

	inline function timeAtRow(row:Float):Float
	{
		return Conductor.beatToSeconds(row / 4);
	}

	function layoutChart():Void
	{
		for (note in notes) if (note != null) positionNoteYOnTime(note);
		for (event in events) if (event != null) positionNoteYOnTime(event);
	}

	function refreshChartTiming():Void
	{
		// The first pass collects the current end time and tempo events. A tempo
		// change may move a section boundary across an existing note.
		writeChartData();
		_cacheSections();
		groupNotesBySection();
		layoutChart();
		loadSection(sectionForTime(Conductor.songPosition));
		updateScrollY();
		labLast = -1;
		forceDataUpdate = true;
	}

	function sectionForTime(time:Float):Int
	{
		var lo = 0;
		var hi = PlayState.SONG.notes.length;
		while (lo + 1 < hi)
		{
			var mid = (lo + hi) >> 1;
			if (cachedSectionTimes[mid] <= time) lo = mid;
			else hi = mid;
		}
		return lo;
	}

	function createEvent(event:Dynamic)
	{
		var daStrumTime:Float = event[0];
		var swagEvent:EventMetaNote = new EventMetaNote(daStrumTime, event);
		swagEvent.chartOrder = nextEventOrder++;
		swagEvent.x = gridBg.x;
		swagEvent.eventText.x = swagEvent.x - swagEvent.eventText.width - 10;
		swagEvent.scrollFactor.x = 0;
		swagEvent.active = false;

		positionNoteYOnTime(swagEvent);
		return swagEvent;
	}

	function _cacheSections(extend:Bool = true)
	{
		var time:Float = 0;
		var row:Float = 0;
		cachedSectionRow = [];
		cachedSectionTimes = [];
		cachedSectionCrochets = [];
		cachedSectionBPMs = [];

		if(PlayState.SONG == null)
		{
			cachedSectionRow.push(0);
			cachedSectionTimes.push(0);
			cachedSectionCrochets.push(0);
			cachedSectionBPMs.push(0);
			return;
		}

		if(PlayState.SONG.notes.length == 0) PlayState.SONG.notes.push({sectionNotes: [], sectionBeats: 4,
			mustHitSection: true, bpm: PlayState.SONG.bpm, changeBPM: false, altAnim: false, gfSection: false});
		var bpm:Float = PlayState.SONG.bpm;
		for (section in PlayState.SONG.notes)
		{
			var beats:Null<Float> = section.sectionBeats;
			if (beats == null || !Math.isFinite(beats) || beats <= 0) section.sectionBeats = 4;
		}
		Conductor.mapBPMChanges(PlayState.SONG);
		timingDirty = false;
		for (section in PlayState.SONG.notes)
		{
			bpm = Conductor.getBPMFromStep(row).bpm;
			cachedSectionRow.push(row);
			cachedSectionTimes.push(time);
			cachedSectionCrochets.push(Conductor.calculateCrochet(bpm));
			cachedSectionBPMs.push(bpm);
			row += 4 * section.sectionBeats;
			time = timeAtRow(row);
		}

		// Extend the display to cover authored event/note times even without an instrumental.
		var authoredEnd:Float = 0;
		for(section in PlayState.SONG.notes)for(note in section.sectionNotes)
			if(note!=null&&Math.isFinite(note[0])) {
				var sustain:Float=note[2]==null?0:note[2];
				authoredEnd=Math.max(authoredEnd,note[0]+(Math.isFinite(sustain)?Math.max(0,sustain):0));
			}
		if(PlayState.SONG.events!=null)for(event in PlayState.SONG.events)
			if(event!=null&&Math.isFinite(event[0]))authoredEnd=Math.max(authoredEnd,event[0]);
		var neededEnd=authoredEnd+0.001;
		if(audioReady&&FlxG.sound.music!=null)neededEnd=Math.max(neededEnd,FlxG.sound.music.length+Conductor.offset);
		if(extend && time < neededEnd && Math.isFinite(bpm) && bpm > 0) // Extend only; never remove authored content
		{
			var lastSection = PlayState.SONG.notes[PlayState.SONG.notes.length-1];
			var sectionBeats:Float = 4;
			var rowAdd:Float = 4 * sectionBeats;
			var mustHitSec:Bool = lastSection != null ? lastSection.mustHitSection : true;
			var changeBpmSec:Bool = false;
			var altAnimSec:Bool = lastSection != null ? lastSection.altAnim : false;
			var gfSec:Bool = lastSection != null ? lastSection.gfSection : false;

			while(time<neededEnd && PlayState.SONG.notes.length<50000)
			{
				var nextTime = timeAtRow(row + rowAdd);
				if (!Math.isFinite(nextTime) || nextTime <= time) break;
				bpm = Conductor.getBPMFromStep(row).bpm;
				var beat = Conductor.calculateCrochet(bpm);
				PlayState.SONG.notes.push({
					sectionNotes: [],
					sectionBeats: sectionBeats,
					mustHitSection: mustHitSec,
					bpm: bpm,
					changeBPM: changeBpmSec,
					altAnim: altAnimSec,
					gfSection: gfSec
				});

				cachedSectionRow.push(row);
				cachedSectionTimes.push(time);
				cachedSectionCrochets.push(beat);
				cachedSectionBPMs.push(bpm);

				row += rowAdd;
				time = nextTime;

				if(time>=neededEnd)trace('created sections until ${PlayState.SONG.notes.length-1}');
			}
		}
		cachedSectionRow.push(row);
		cachedSectionTimes.push(time);
	}

	var showPreviousSection:Bool = true;
	var showNextSection:Bool = true;
	var showNoteTypeLabels:Bool = true;
	var forceDataUpdate:Bool = true;
	function loadSection(?sec:Null<Int> = null)
	{
		if(sec != null) curSec = sec;
		curSec = Std.int(FlxMath.bound(curSec, 0, PlayState.SONG.notes.length-1));
		Conductor.bpm = cachedSectionBPMs[curSec];

		var hei:Float = 0;
		if(curSec > 0)
		{
			prevGridBg.y = cachedSectionRow[curSec-1] * GRID_SIZE * curZoom;
			prevGridBg.rows = 4 * PlayState.SONG.notes[curSec-1].sectionBeats * curZoom;
			prevGridBg.visible = showPreviousSection;
			hei += prevGridBg.height;
			eventLockOverlay.y = prevGridBg.y;
		}
		else prevGridBg.visible = false;

		if(curSec < PlayState.SONG.notes.length - 1)
		{
			nextGridBg.y = cachedSectionRow[curSec+1] * GRID_SIZE * curZoom;
			nextGridBg.rows = 4 * PlayState.SONG.notes[curSec+1].sectionBeats * curZoom;
			nextGridBg.visible = showNextSection;
			hei += nextGridBg.height;
		}
		else nextGridBg.visible = false;

		gridBg.y = cachedSectionRow[curSec] * GRID_SIZE * curZoom;
		gridBg.rows = 4 * PlayState.SONG.notes[curSec].sectionBeats * curZoom;
		hei += gridBg.height;

		if(!prevGridBg.visible) eventLockOverlay.y = gridBg.y;
		eventLockOverlay.scale.y = hei;
		eventLockOverlay.updateHitbox();

		softReloadNotes();
		updateHeads();

		var sec = getCurChartSection();
		if(sec != null)
		{
			mustHitCheckBox.checked = sec.mustHitSection;
			gfSectionCheckBox.checked = sec.gfSection;
			altAnimSectionCheckBox.checked = sec.altAnim;
			changeBpmCheckBox.checked = sec.changeBPM;
			changeBpmStepper.value = Conductor.bpm;
			beatsPerSecStepper.value = sec.sectionBeats;

			strumTimeStepper.step = Conductor.stepCrochet;
			susLengthStepper.step = cachedSectionCrochets[curSec] / 4 / 2;
			susLengthStepper.max = susLengthStepper.step * 128;
			if(selectedNotes.length > 1) susLengthStepper.min = -susLengthStepper.max;
			else susLengthStepper.min = 0;
		}
		prevGridBg.vortexLineEnabled = gridBg.vortexLineEnabled = nextGridBg.vortexLineEnabled = vortexEnabled;
		prevGridBg.vortexLineSpace = gridBg.vortexLineSpace = nextGridBg.vortexLineSpace = GRID_SIZE * 4 * curZoom;
		updateWaveform();
	}

	function softReloadNotes(onlyCurrent:Bool = false)
	{
		if(!onlyCurrent) behindRenderedNotes.clear();
		curRenderedNotes.clear();

		var minTime:Float = getMinNoteTime(curSec);
		var maxTime:Float = getMaxNoteTime(curSec);
		function curSecFilter(note:MetaNote)
		{
			return (note.strumTime >= minTime && note.strumTime < maxTime);
		}

		var firstNote:Bool = false;
		var firstEvent:Bool = false;
		sectionFirstNoteID = 0;
		sectionFirstEventID = 0;
		for (num => note in notes)
		{
			if(note != null && backend.ChartNoteLane.isShown(Std.int(note.songData[1])) && curSecFilter(note))
			{
				if(!firstNote) { sectionFirstNoteID = num; firstNote = true; }
				curRenderedNotes.add(note);
				note.alpha = (note.strumTime >= Conductor.songPosition) ? 1 : 0.6;
			}
		}

		if(SHOW_EVENT_COLUMN)
		{
			for (num => event in events)
			{
				if(event != null && curSecFilter(event))
				{
					if(!firstEvent) { sectionFirstEventID = num; firstEvent = true; }
					curRenderedNotes.add(event);
					event.alpha = (event.strumTime >= Conductor.songPosition) ? 1 : 0.6;
					event.eventText.visible = true;
				}
			}
		}

		if(!onlyCurrent)
		{
			if(showPreviousSection || showNextSection)
			{
				var prevMinTime:Float = getMinNoteTime(curSec-1);
				var prevMaxTime:Float = getMaxNoteTime(curSec-1);
				var nextMinTime:Float = getMinNoteTime(curSec+1);
				var nextMaxTime:Float = getMaxNoteTime(curSec+1);
				function otherSecFilter(note:MetaNote)
				{
					return (prevGridBg.visible && (note.strumTime >= prevMinTime && note.strumTime < prevMaxTime)) ||
						(nextGridBg.visible && (note.strumTime >= nextMinTime && note.strumTime < nextMaxTime));
				}
	
				for(note in notes.filter(n->backend.ChartNoteLane.isShown(Std.int(n.songData[1])) && otherSecFilter(n)))
				{
					behindRenderedNotes.add(note);
					note.alpha = 0.4;
				}

				if(SHOW_EVENT_COLUMN)
				{
					for(event in events.filter(otherSecFilter))
					{
						behindRenderedNotes.add(event);
						event.alpha = 0.4;
						event.eventText.visible = false;
					}
				}
			}
		}
	}

	function getMinNoteTime(sec:Int)
	{
		var minTime:Float = Math.NEGATIVE_INFINITY;
		if(sec > 0)
			minTime = cachedSectionTimes[sec];
		return minTime;
	}

	function getMaxNoteTime(sec:Int)
	{
		var maxTime:Float = Math.POSITIVE_INFINITY;
		if(sec>=0 && sec+1 < cachedSectionTimes.length)
			maxTime = cachedSectionTimes[sec + 1];
		return maxTime;
	}

	function positionNoteXByData(note:MetaNote, ?data:Null<Int> = null)
	{
		if(data == null) data = note.songData[1];

		var noteX:Float = gridBg.x + (GRID_SIZE - note.width) / 2;
		if(SHOW_EVENT_COLUMN) noteX += GRID_SIZE;

		noteX += GRID_SIZE * backend.ChartNoteLane.toVisual(data);
		note.x = noteX;
		//trace(gridBg.x, noteX);
	}

	function positionNoteYOnTime(note:MetaNote)
	{
		var noteY = Conductor.getStep(note.strumTime) * GRID_SIZE * curZoom;
		if (note.hasSustain) note.layoutSustain(curZoom);
		noteY = Math.max(noteY, -150);
		note.y = noteY + (GRID_SIZE/2 - note.height/2);
		note.chartY = noteY;
		//trace(gridBg.y, noteY);
	}

	var characterData:Dynamic = {};
	function updateJsonData():Void
	{
		for (i in 1...4)
		{
			//trace('adding iconP$i');
			var data:CharacterFile = loadCharacterFile(i == 3 ? PlayState.SONG.gfVersion : Reflect.field(PlayState.SONG, 'player$i'));
			Reflect.setField(characterData, 'iconP$i', data != null && data.healthicon != null ? data.healthicon : 'face');
			Reflect.setField(characterData, 'vocalsP$i', data != null && data.vocals_file != null ? data.vocals_file : '');
		}
	}
	
	var _lastSec:Int = -1;
	var _lastGfSection:Null<Bool> = null;
	function updateHeads(ignoreCheck:Bool = false):Void
	{
		var curSecData:SwagSection = PlayState.SONG.notes[curSec];
		var isGfSection:Bool = (curSecData != null && curSecData.gfSection == true);
		if(_lastGfSection == isGfSection && _lastSec == curSec && !ignoreCheck) return; //optimization

		for (i in 0...GRID_PLAYERS)
		{
			var icon:HealthIcon = icons[i];
			//trace('changing iconP${icon.ID}');
			var gfData:CharacterFile = i == 1 ? loadCharacterFile(PlayState.SONG.gfVersion) : null;
			var iconName:String = i == 1 ? (gfData != null ? gfData.healthicon : 'gf') : Reflect.field(characterData, 'iconP${icon.ID}');
			icon.changeIcon(iconName);
		}

		if(icons.length > 1)
		{
			var iconP1:HealthIcon = icons[2];
			var iconP2:HealthIcon = icons[0];
			var mustHitSection:Bool = (curSecData != null && curSecData.mustHitSection == true);
			if (isGfSection)
			{
				if (mustHitSection)
					iconP1.changeIcon('gf');
				else
					iconP2.changeIcon('gf');
			}

			if(mustHitSection)
				mustHitIndicator.x = iconP1.x + iconP1.width/2;
			else
				mustHitIndicator.x = iconP2.x + iconP2.width/2;
		}
		_lastGfSection = isGfSection;
		_lastSec = curSec;
	}

	var playbackSlider:PsychUISlider;

	var mouseSnapCheckBox:PsychUICheckBox;
	var ignoreProgressCheckBox:PsychUICheckBox;
	var hitsoundPlayerStepper:PsychUINumericStepper;
	var hitsoundOpponentStepper:PsychUINumericStepper;
	var hitsoundGFStepper:PsychUINumericStepper;
	var metronomeStepper:PsychUINumericStepper;

	var instVolumeStepper:PsychUINumericStepper;
	var instMuteCheckBox:PsychUICheckBox;
	var playerVolumeStepper:PsychUINumericStepper;
	var playerMuteCheckBox:PsychUICheckBox;
	var opponentVolumeStepper:PsychUINumericStepper;
	var opponentMuteCheckBox:PsychUICheckBox;
	var girlfriendVolumeStepper:PsychUINumericStepper;
	var girlfriendMuteCheckBox:PsychUICheckBox;
	function addChartingTab()
	{
		var tab_group = mainBox.getTab('Charting').menu;
		var objX = 10;
		var objY = 10;

		var txt = new FlxText(objX, objY, 300, 'Editor listening controls. Save the chart before sharing.');
		txt.alignment = CENTER;
		tab_group.add(txt);

		objY += 25;
		playbackSlider = new PsychUISlider(50, objY, function(v:Float) setPitch(playbackRate = v), 1, 0.1, 5.0, 200);
		playbackSlider.label = 'Playback Rate';
		
		objY += 60;
		mouseSnapCheckBox = new PsychUICheckBox(objX, objY, 'Mouse Scroll Snap', 100, function() chartEditorSave.data.mouseScrollSnap = mouseSnapCheckBox.checked);
		mouseSnapCheckBox.checked = chartEditorSave.data.mouseScrollSnap;

		ignoreProgressCheckBox = new PsychUICheckBox(objX + 150, objY, 'Ignore Progress Warnings', 100, function() chartEditorSave.data.ignoreProgressWarns = ignoreProgressCheckBox.checked);
		ignoreProgressCheckBox.checked = chartEditorSave.data.ignoreProgressWarns;

		objY += 50;
		hitsoundPlayerStepper = new PsychUINumericStepper(objX, objY, 0.2, 0, 0, 1, 1);
		hitsoundOpponentStepper = new PsychUINumericStepper(objX + 100, objY, 0.2, 0, 0, 1, 1);
		metronomeStepper = new PsychUINumericStepper(objX + 200, objY, 0.2, 0, 0, 1, 1);
		objY += 50;
		hitsoundGFStepper = new PsychUINumericStepper(objX, objY, 0.2, 0, 0, 1, 1);

		objY += 50;
		instVolumeStepper = new PsychUINumericStepper(objX, objY, 0.1, 0.6, 0, 1, 1);
		instVolumeStepper.onValueChange = updateAudioVolume;
		playerVolumeStepper = new PsychUINumericStepper(objX + 100, objY, 0.1, 1, 0, 1, 1);
		playerVolumeStepper.onValueChange = updateAudioVolume;
		opponentVolumeStepper = new PsychUINumericStepper(objX + 200, objY, 0.1, 1, 0, 1, 1);
		opponentVolumeStepper.onValueChange = updateAudioVolume;

		objY += 25;
		instMuteCheckBox = new PsychUICheckBox(objX, objY, 'Mute', 60, updateAudioVolume);
		playerMuteCheckBox = new PsychUICheckBox(objX + 100, objY, 'Mute', 60, updateAudioVolume);
		opponentMuteCheckBox = new PsychUICheckBox(objX + 200, objY, 'Mute', 60, updateAudioVolume);
		girlfriendVolumeStepper = new PsychUINumericStepper(objX + 100, 195, 0.1, 1, 0, 1, 1);
		girlfriendVolumeStepper.onValueChange = updateAudioVolume;
		girlfriendMuteCheckBox = new PsychUICheckBox(objX + 200, 195, 'Mute GF', 80, updateAudioVolume);

		tab_group.add(playbackSlider);
		tab_group.add(mouseSnapCheckBox);
		tab_group.add(ignoreProgressCheckBox);

		tab_group.add(new FlxText(hitsoundPlayerStepper.x, hitsoundPlayerStepper.y - 15, 100, 'Hitsound (Player):'));
		tab_group.add(new FlxText(hitsoundOpponentStepper.x, hitsoundOpponentStepper.y - 15, 100, 'Hitsound (Opp.):'));
		tab_group.add(new FlxText(metronomeStepper.x, metronomeStepper.y - 15, 100, 'Metronome:'));
		tab_group.add(hitsoundPlayerStepper);
		tab_group.add(hitsoundOpponentStepper);
		tab_group.add(new FlxText(hitsoundGFStepper.x, hitsoundGFStepper.y - 15, 100, 'Hitsound (GF):'));
		tab_group.add(hitsoundGFStepper);
		tab_group.add(metronomeStepper);
		
		tab_group.add(new FlxText(instVolumeStepper.x, instVolumeStepper.y - 15, 100, 'Inst. Volume:'));
		tab_group.add(new FlxText(playerVolumeStepper.x, playerVolumeStepper.y - 15, 100, 'BF / Shared:'));
		tab_group.add(new FlxText(opponentVolumeStepper.x, opponentVolumeStepper.y - 15, 100, 'Opp. Vocals:'));
		tab_group.add(instVolumeStepper);
		tab_group.add(instMuteCheckBox);
		tab_group.add(playerVolumeStepper);
		tab_group.add(playerMuteCheckBox);
		tab_group.add(opponentVolumeStepper);
		tab_group.add(opponentMuteCheckBox);
		tab_group.add(new FlxText(girlfriendVolumeStepper.x, girlfriendVolumeStepper.y - 15, 100, 'GF Vocals:'));
		tab_group.add(girlfriendVolumeStepper);
		tab_group.add(girlfriendMuteCheckBox);
	}

	var gameOverCharDropDown:PsychUIDropDownMenu;
	var gameOverSndInputText:PsychUIInputText;
	var gameOverLoopInputText:PsychUIInputText;
	var gameOverRetryInputText:PsychUIInputText;
	var noRGBCheckBox:PsychUICheckBox;
	var noteTextureInputText:PsychUIInputText;
	var noteSplashesInputText:PsychUIInputText;
	function lineData():Dynamic return backend.ChartStrumlines.list(PlayState.SONG,true)[editedStrumline];
	function selectStrumline(id:Int):Void
	{
	 editedStrumline=id;
	 backend.ChartNoteLane.middleStart=id>=3 ? backend.ChartStrumlines.columnStart(id) : 8;
	 if(middleLaneLabel!=null) middleLaneLabel.text=id>=3 ? Std.string(lineData().name).toUpperCase() : 'GF';
	 resetSelectedNotes();
	 for(note in notes) if(note!=null) positionNoteXByData(note);
	 softReloadNotes();refreshStrumlineFields();
	}
	function refreshStrumlineFields():Void
	{
	 if(strumlineFields.length==0 || PlayState.SONG==null) return;
	 var lines=backend.ChartStrumlines.list(PlayState.SONG);
	 if(lines.length==0) {var preview:Dynamic=haxe.Json.parse(haxe.Json.stringify(PlayState.SONG));lines=backend.ChartStrumlines.list(preview,true);}
	 if(editedStrumline>=lines.length) editedStrumline=2;
	 var line=lines[editedStrumline];
	 strumlineFields[0].text=editedStrumline+': '+line.name;
	 strumlineFields[1].text=backend.codename.CodenameData.list(line.characters).join(',');
	 strumlineFields[2].selectedIndex=Std.int(line.type);
	 strumlineFields[3].selectedIndex=backend.ChartStrumlines.player(line);
	 strumlineFields[4].value=backend.codename.CodenameData.number(line.strumLinePos,0.5);
	 strumlineFields[5].value=backend.codename.CodenameData.number(line.strumScale,0.65);
	 strumlineFields[6].checked=line.visible!=false;
	 strumlineFields[7].value=backend.codename.CodenameData.number(line.actorX);
	 strumlineFields[8].value=backend.codename.CodenameData.number(line.actorY);
	 strumlineFields[9].value=backend.codename.CodenameData.number(line.actorSpacing,160);
	}
	function addStrumlinesTab():Void
	{
	 var tab=mainBox.getTab('Strumlines').menu;
	 var selected=new FlxText(10,8,275,'GF / independent notes',12);tab.add(selected);
	 tab.add(new PsychUIButton(10,30,'Previous',function(){var l=backend.ChartStrumlines.list(PlayState.SONG,true);selectStrumline((editedStrumline+l.length-1)%l.length);},75));
	 tab.add(new PsychUIButton(90,30,'Next',function(){var l=backend.ChartStrumlines.list(PlayState.SONG,true);selectStrumline((editedStrumline+1)%l.length);},65));
	 tab.add(new PsychUIButton(160,30,'+ Strumline',function(){selectStrumline(backend.ChartStrumlines.add(PlayState.SONG));showOutput('New line is in the middle columns. Previous/Next switches lines.');},115));
	 tab.add(new FlxText(10,58,280,'Characters (comma separated):',10));
	 var chars=new PsychUIInputText(10,74,265,'gf',8);chars.onChange=function(old,cur){lineData().characters=backend.ChartStrumlines.characters(cur);};tab.add(chars);
	 tab.add(new FlxText(10,101,125,'Character side:',10));
	 var role=new PsychUIDropDownMenu(10,117,['Opponent','Player','Additional'],function(id:Int,text:String){if(editedStrumline<3) {showOutput("Primary line sides stay fixed. Add an extra line to choose its side.");return;}lineData().type=id;});tab.add(role);
	 tab.add(new FlxText(155,101,125,'Control:',10));
	 var control=new PsychUIDropDownMenu(155,117,['CPU','Player 1','Player 2'],function(id:Int,text:String){lineData().inputPlayer=id;});tab.add(control);
	 var x=new PsychUINumericStepper(10,158,0.05,0.5,0,1,2,90);x.onValueChange=function(){lineData().strumLinePos=x.value;};tab.add(x);
	 var scale=new PsychUINumericStepper(155,158,0.05,0.65,0.1,2,2,90);scale.onValueChange=function(){lineData().strumScale=scale.value;};tab.add(scale);
	 tab.add(new FlxText(10,143,125,'HUD X (0..1)',10));tab.add(new FlxText(155,143,125,'Strum scale',10));
	 var visible:PsychUICheckBox=null;visible=new PsychUICheckBox(10,190,'Show receptors',125,function(){lineData().visible=visible.checked;});visible.checked=true;tab.add(visible);
	 var ax=new PsychUINumericStepper(10,231,10,0,-5000,5000,0,75);ax.onValueChange=function(){lineData().actorX=ax.value;};tab.add(ax);
	 var ay=new PsychUINumericStepper(105,231,10,0,-5000,5000,0,75);ay.onValueChange=function(){lineData().actorY=ay.value;};tab.add(ay);
	 var spacing=new PsychUINumericStepper(200,231,10,160,-1000,1000,0,75);spacing.onValueChange=function(){lineData().actorSpacing=spacing.value;};tab.add(spacing);
	 tab.add(new FlxText(10,216,275,'Actor X         Actor Y        Spacing',10));
	 tab.add(new FlxText(10,265,280,'GF stays between OPP and BF. Extra lines use the middle grid when selected. Save the chart to keep all lines.',10));
	 strumlineFields=[selected,chars,role,control,x,scale,visible,ax,ay,spacing];
	}
	function refreshCameraFields():Void {
	 if(cameraFields.length!=6 || PlayState.SONG==null) return;
	 var config=backend.BeatZoom.config(ClientPrefs.data,PlayState.SONG);
	 cameraFields[0].checked=config.enabled;
	 var keys=['base','game','hud','interval','decay'];
	 for(i in 0...keys.length) cameraFields[i+1].value=Reflect.field(config,keys[i]);
	}

	function addCameraTab():Void
	{
	 var tab=mainBox.getTab('Camera').menu;
	 function config():Dynamic {
	  if(PlayState.SONG.jsliceBeatZoom==null) PlayState.SONG.jsliceBeatZoom=backend.BeatZoom.config(ClientPrefs.data);
	  return PlayState.SONG.jsliceBeatZoom;
	 }
	 var enabled:PsychUICheckBox=null;
	 enabled=new PsychUICheckBox(10,15,'Beat Zoom for this chart',200,function(){config().enabled=enabled.checked;});
	 enabled.checked=backend.BeatZoom.config(ClientPrefs.data,PlayState.SONG).enabled;tab.add(enabled);cameraFields=[enabled];
	 var specs=[{name:'Base zoom (0 = stage, e.g. 0.5)',key:'base',step:0.05,max:4.0},
	 {name:'Game pulse',key:'game',step:0.01,max:1.0},{name:'HUD pulse',key:'hud',step:0.005,max:1.0},
	 {name:'Every N beats',key:'interval',step:1.0,max:64.0},{name:'Return speed',key:'decay',step:0.5,max:30.0}];
	 for(i in 0...specs.length) {
	  var spec=specs[i];tab.add(new FlxText(10,50+i*45,280,spec.name,10));
	  var current=backend.BeatZoom.config(ClientPrefs.data,PlayState.SONG);
	  var step=new PsychUINumericStepper(10,65+i*45,spec.step,Reflect.field(current,spec.key),0,spec.max,3,110);
	  step.onValueChange=function(){Reflect.setField(config(),spec.key,step.value);};tab.add(step);cameraFields.push(step);
	 }
	}

	var labTypes:Array<String>=['V-Slice Focus Camera','V-Slice Zoom Camera','V-Slice Scroll Speed','V-Slice Camera Bop','V-Slice Target Bop Speed','V-Slice Play Animation','Render Distance','V-Slice Set Health Icon','V-Slice Scroll Velocity','V-Slice Bop Camera Once','V-Slice Custom Event','V-Slice Prop Animation'];
	var labEases:Array<String>=['CLASSIC','INSTANT','linear','sineIn','sineOut','sineInOut','quadIn','quadOut','quadInOut','cubeIn','cubeOut','cubeInOut','quartIn','quartOut','quartInOut','quintIn','quintOut','quintInOut','expoIn','expoOut','expoInOut','smoothStepIn','smoothStepOut','smoothStepInOut','smootherStepIn','smootherStepOut','smootherStepInOut','elasticIn','elasticOut','elasticInOut','backIn','backOut','backInOut','bounceIn','bounceOut','bounceInOut','circIn','circOut','circInOut'];
	var labKind:PsychUIDropDownMenu;
	var labEase:PsychUIDropDownMenu;
	var labTime:PsychUIInputText;
	var labFields:Array<PsychUIInputText>=[];
	var labLabels:Array<FlxText>=[];
	var labTimeline:FlxSprite;
	var labStatus:FlxText;
	var labNote:EventMetaNote;
	var labEditable:Bool = false;
	var labSub:Int=0;
	var labType:Int=0;
	var labLast:Float=-1;
	var labPreview:FlxSprite;
	var labPreviewText:FlxText;
	var labDragging:Bool=false;
	var labDragX:Float=0;
	var labDragAt:Float=0;
	var labDragTime:Float=0;
	var labDragMoved:Bool=false;
	var labStageId:String=null;
	var labStage:Dynamic;

	function openLab(persist:Bool = true):Void {
		PsychUIInputText.focusOn=null;
		if(!advancedMode)setAdvancedMode(true, persist);
		mainBox.selectedName='Event Lab';
		if(selectedNotes.length==1&&selectedNotes[0].isEvent){labNote=cast selectedNotes[0];labSub=curEventSelected;loadLab();}
		else {labNote=null;labTime.text=Std.string(Math.max(0,Conductor.songPosition));}
		labLast=-1;
	}
	function addEventLabTab():Void {
		var tab=mainBox.getTab('Event Lab').menu;
		tab.add(new PsychUIButton(202,0,'Edit values',showLabValues,106,21));
		var header=new FlxText(10,4,190,'EVENT TIMELINE',12);header.color=SereinEditorTheme.ACCENT;tab.add(header);
		labTimeline=new FlxSprite(70,23).makeGraphic(240,54,0xFF15232F,true);tab.add(labTimeline);
		for(i=>name in ['Focus','Zoom','Other'])tab.add(new FlxText(10,23+i*18,60,name,10));
		tab.add(new PsychUIButton(10,83,'Previous',function(){navigateLab(-1);},72,24));
		tab.add(new PsychUIButton(86,83,'Next',function(){navigateLab(1);},60,24));
		tab.add(new PsychUIButton(151,83,'At cursor',function(){labNote=null;labTime.text=Std.string(Math.max(0,Conductor.songPosition));labStatus.text='New event';},74,24));
		tab.add(new PsychUIButton(230,83,'Seek',function(){var t=ChartEvents.decimal(labTime.text);if(Math.isFinite(t))seekChartTime(t);},78,24));
		labKind=new PsychUIDropDownMenu(10,125,labTypes,function(id:Int,name:String){labType=id;setLabFields();},185);
		labTime=new PsychUIInputText(204,125,104,'0',10);tab.add(labTime);
		tab.add(new FlxText(10,110,180,'Event type',10));tab.add(new FlxText(204,110,105,'Time (ms)',10));
		for(i in 0...4){
			var x=10+(i%2)*150,y=151+Std.int(i/2)*40;
			var label=new FlxText(x,y,146,'',10);tab.add(label);labLabels.push(label);
			var input=new PsychUIInputText(x,y+14,140,'',10);tab.add(input);labFields.push(input);
		}
		labEase=new PsychUIDropDownMenu(10,244,labEases,function(id:Int,name:String){},150);
		tab.add(new FlxText(10,230,150,'Easing',10));
		tab.add(new PsychUIButton(166,244,'Add',function(){commitLab(false);},65,24));
		tab.add(new PsychUIButton(235,244,'Apply',function(){commitLab(true);},73,24));
		tab.add(new PsychUIButton(10,275,'Stage Preview',function(){goToPlayState(true);},130,24));
		labStatus=new FlxText(146,275,165,'Select an event or add one.',10);tab.add(labStatus);
		tab.add(labEase);tab.add(labKind);setLabFields();
		labPreview=new FlxSprite(20,108).makeGraphic(300,170,0xFF15232F,true);labPreview.scrollFactor.set();labPreview.cameras=[camUI];labPreview.visible=false;add(labPreview);
		labPreviewText=new FlxText(20,282,300,'Camera framing (stage anchors, schematic)',11);labPreviewText.scrollFactor.set();labPreviewText.cameras=[camUI];labPreviewText.visible=false;add(labPreviewText);
	}
	function setLabFields():Void {
		if(labEase==null||labFields.length!=4)return;
		var labels:Array<String>=switch(labType){
			case 0:['Target (-1/0/1/2)','X offset / position','Y offset / position','Duration (steps)'];
			case 1:['Zoom','Mode (direct/stage)','Duration (steps)',''];
			case 2:['Speed','Absolute (true/false)','Duration (steps)','Side (both/player/opponent)'];
			case 3:['Rate (beats)','Intensity','Offset (beats)',''];
			case 4:['Target (BF/Dad/GF)','Rate (whole beats)','',''];
			case 5:['Animation','Target (BF/Dad/GF)','Force (true/false)',''];
			case 6:['Range (ms or default)','Side (player/opponent/both)','',''];case 7:['Target (0/1)','Icon ID','Flip X (true/false)','Pixel (true/false)'];
			case 8:['Velocity','Side (both/player/opponent)','Duration (steps)','Start (blank/auto/value)'];
			case 9:['Game intensity','HUD intensity','',''];
			case 10:['Event name','Params (JSON list)','Duration (steps)','Offset (ms)'];
			case 11:['Prop','Animation','Force (true/false)',''];
			default:['','','',''];
		};
		var defaults:Array<String>=switch(labType){case 0:['0','0','0','4'];case 1:['1','direct','4',''];case 2:['1','false','4','both'];case 3:['4','1','0',''];case 4:['BF','1','',''];case 5:['idle','BF','false',''];case 6:['default','both','',''];case 7:['1','face','false','false'];case 8:['1','both','4',''];case 9:['1','1','',''];case 10:['sserafimDark','[{"name":"amount","value":"0.5"}]','4','0'];case 11:['','idle','true',''];default:['','','',''];};
		for(i in 0...4){labLabels[i].text=labels[i];labFields[i].text=defaults[i];labFields[i].visible=labFields[i].active=labels[i]!='';}
		labEase.selectedIndex=labType==0?0:2;
	}
	function cameraEvent(item:Array<Dynamic>):Dynamic
	{
		var first = ChartEvents.text(item[1]);
		var second = ChartEvents.text(item[2]);
		return switch (item[0])
		{
			case 'Target Camera': LegacyChartEvent.focus(first, second);
			case 'Zoom Camera': LegacyChartEvent.zoom(first, second);
			case 'V-Slice Focus Camera': VSliceEventPayload.parse(first, 'focus');
			case 'V-Slice Zoom Camera': VSliceEventPayload.parse(first, 'zoom');
			case 'Camera Focus', 'V-Slice Camera Focus':
				var target = backend.ChartCameraFocus.normalize(first);
				target == null ? null : VSliceEventPayload.focus({char: target == 'opponent' ? 1 : target == 'girlfriend' ? 2 : 0});
			default: null;
		};
	}

	function loadLab():Void
	{
		labEditable = false;
		if (labNote == null || !events.contains(labNote) || labSub < 0 || labSub >= labNote.events.length) return;
		var item = labNote.events[labSub];
		var name:String = item[0];
		labTime.text = Std.string(labNote.strumTime);
		var index = labTypes.indexOf(name);
		if (name == 'V-Slice Camera Focus') index = 0;
		if (index < 0) { labStatus.text = 'Use Edit values for ' + name; return; }
		labType = index;
		labKind.selectedIndex = index;
		setLabFields();
		var first = ChartEvents.text(item[1]);
		var second = ChartEvents.text(item[2]);
		if (labType == 10 || labType == 11) {
			try {
				var data:Dynamic = Json.parse(second);
				labFields[0].text = first;
				if (labType == 10) {
					var timing = VSliceEventPayload.custom(data);
					if (timing == null || data.name != first) throw 'Bad custom event';
					labFields[1].text = Json.stringify(data.params ?? []);
					labFields[2].text = Std.string(timing.duration);
					labFields[3].text = Std.string(timing.offset);
					var easing = labEases.indexOf(timing.ease);
					if (easing >= 0) labEase.selectedIndex = easing;
				} else {
					if (!Std.isOfType(data.anim,String)) throw 'Missing prop animation';
					labFields[1].text = data.anim;
					labFields[2].text = Std.string(data.force==true);
				}
			} catch (_:Dynamic) { labStatus.text = 'Invalid data. Use Edit values.'; return; }
		}
		else if (labType == 5)
		{
			var args = second.split(',');
			labFields[0].text = first;
			labFields[1].text = args[0];
			labFields[2].text = args.length > 1 ? args[1] : 'false';
		}
		else if (labType == 6)
		{
			labFields[0].text = first;
			labFields[1].text = second;
		}
		else
		{
			var kind = ['focus', 'zoom', 'scroll', 'bop', 'dance', '', '', 'healthIcon', 'velocity', 'once'][index];
			var payload:Dynamic = index <= 1 ? cameraEvent(item) : VSliceEventPayload.parse(first, kind);
			if (payload == null) { labStatus.text = 'Invalid data. Use Edit values.'; return; }
			var keys:Array<String> = switch (index)
			{
				case 0: ['char', 'x', 'y', 'duration'];
				case 1: ['zoom', 'mode', 'duration'];
				case 2: ['scroll', 'absolute', 'duration', 'strumline'];
				case 3: ['rate', 'intensity', 'offset'];
				case 7: ['char', 'id', 'flipX', 'isPixel'];
				case 8: ['velocity', 'strumline', 'duration'];
				case 9: ['camGame','camHUD'];
				default: ['target', 'rate'];
			};
			for (i => key in keys) labFields[i].text = ChartEvents.text(Reflect.field(payload, key));
			if (index == 8 && payload.useStart)
				labFields[3].text = payload.startVelocity == null ? 'auto' : Std.string(payload.startVelocity);
			var ease = labEases.indexOf(Reflect.field(payload, 'ease'));
			if (ease >= 0) labEase.selectedIndex = ease;
		}
		labEditable = true;
		labStatus.text = 'Event ' + (labSub + 1) + '/' + labNote.events.length;
	}

	function showLabValues():Void
	{
		if (lockedEvents || isMovingNotes) { showOutput('Unlock events and finish moving notes first.', true); return; }
		if (labNote == null || !events.contains(labNote)) { showOutput('Choose an event first.', true); return; }
		PsychUIInputText.focusOn = null;
		resetSelectedNotes();
		mainBox.selectedName = 'Events';
		curEventSelected = labSub;
		selectedNotes.push(labNote);
		onSelectNote();
	}

	function browseEvent(direction:Int):Void
	{
		if (lockedEvents || isMovingNotes) { showOutput('Unlock events and finish moving notes first.', true); return; }
		if (events.length == 0) { showOutput('There are no events in this chart.', true); return; }
		labNote = selectedNotes.length == 1 && selectedNotes[0].isEvent ? cast selectedNotes[0] : null;
		labSub = curEventSelected;
		navigateLab(direction);
		showLabValues();
	}

	function navigateLab(direction:Int):Void
	{
		var ordered = events.filter(e -> e != null && e.events.length > 0);
		haxe.ds.ArraySort.sort(ordered, compareEvents);
		if (ordered.length == 0) { labStatus.text = 'No events in chart'; return; }
		var index = ordered.indexOf(labNote);
		if (index < 0)
		{
			if (direction < 0)
			{
				index = ordered.length - 1;
				while (index >= 0 && ordered[index].strumTime > Conductor.songPosition) index--;
				if (index < 0) index = ordered.length - 1;
				labSub = ordered[index].events.length - 1;
			}
			else
			{
				index = 0;
				while (index < ordered.length && ordered[index].strumTime < Conductor.songPosition) index++;
				if (index == ordered.length) index = 0;
				labSub = 0;
			}
		}
		else
		{
			labSub += direction;
			if (labSub < 0)
			{
				index = (index + ordered.length - 1) % ordered.length;
				labSub = ordered[index].events.length - 1;
			}
			else if (labSub >= ordered[index].events.length)
			{
				index = (index + 1) % ordered.length;
				labSub = 0;
			}
		}
		setSongPlaying(false);
		labNote = ordered[index];
		loadLab();
		seekChartTime(labNote.strumTime);
		labLast = -1;
	}

	function commitLab(replace:Bool):Void {
		if(lockedEvents){labStatus.text='Events are locked';return;}
		if(replace&&(labNote==null||!events.contains(labNote)||labSub<0||labSub>=labNote.events.length)){labStatus.text='Select an event first';return;}
		if(isMovingNotes || labDragging) return;
		if(replace && !labEditable){labStatus.text='Use Edit values for this event';return;}
		var at=ChartEvents.decimal(labTime.text);
		if(!Math.isFinite(at)||at<0||at>=getMaxNoteTime(PlayState.SONG.notes.length-1)){labStatus.text='Invalid chart time';return;}
		var a=labFields.map(f->f.text.trim()),ease=labEases[labEase.selectedIndex],name=labTypes[labType],v1='',v2='';
		function n(i:Int):Float return ChartEvents.decimal(a[i]);
		var valid:Dynamic=null;
		switch(labType){
			case 0:valid=serein.converter.VSliceEventPayload.focus({char:n(0),x:n(1),y:n(2),duration:n(3),ease:ease});
			case 1:valid=serein.converter.VSliceEventPayload.zoom({zoom:n(0),mode:a[1],duration:n(2),ease:ease});
			case 2:if(a[1]=='true'||a[1]=='false')valid=serein.converter.VSliceEventPayload.scroll({scroll:n(0),absolute:a[1]=='true',duration:n(2),ease:ease,strumline:a[3]});
			case 3:valid=serein.converter.VSliceEventPayload.bop({rate:n(0),intensity:n(1),offset:n(2)});
			case 4:valid=serein.converter.VSliceEventPayload.dance({target:a[0],rate:n(1)});
			case 5:var target=serein.converter.VSliceEventPayload.target(a[1]);if(target==null||a[0]==''||(a[2]!='true'&&a[2]!='false')){labStatus.text='Invalid animation';return;}v1=a[0];v2=target+','+a[2];
			case 6:if(!['player','opponent','both'].contains(a[1])||(a[0]!='default'&&(!Math.isFinite(n(0))||n(0)<0))){labStatus.text='Invalid render distance';return;}v1=a[0];v2=a[1];
			case 7:if((a[2]=='true'||a[2]=='false')&&(a[3]=='true'||a[3]=='false'))valid=serein.converter.VSliceEventPayload.healthIcon({char:n(0),id:a[1],flipX:a[2]=='true',isPixel:a[3]=='true'});
			case 8:
				var start:Null<Float> = a[3] == '' || a[3] == 'auto' ? null : n(3);
				valid = VSliceEventPayload.velocity({velocity:n(0), strumline:a[1], duration:n(2), ease:ease,
					useStart:a[3] != '', startVelocity:start});
			case 9: valid = VSliceEventPayload.once({camGame:n(0),camHUD:n(1)});
			case 10:
				try {
					var params:Dynamic = Json.parse(a[1]);
					if (!Std.isOfType(params,Array)) throw 'Expected a parameter list';
					for (param in (cast params:Array<Dynamic>))
						if (!VSliceEventPayload.object(param) || !Std.isOfType(param.name,String) || !Reflect.hasField(param,'value'))
							throw 'Each parameter needs name and value';
					var custom:Dynamic = {name:a[0],params:params,duration:n(2),offset:n(3),ease:ease};
					if (VSliceEventPayload.custom(custom)==null) throw 'Invalid custom event';
					v1 = a[0];
					v2 = Json.stringify(custom);
				} catch (_:Dynamic) { labStatus.text='Check name, params and time';return; }
			case 11:
				if (a[0]=='' || a[1]=='' || !['true','false'].contains(a[2])) { labStatus.text='Invalid prop animation';return; }
				v1 = a[0];
				v2 = Json.stringify({anim:a[1],force:a[2]=='true'});
		}
		if(labType<5||labType==7||labType==8||labType==9){if(valid==null){labStatus.text='Invalid parameters';return;}v1=Json.stringify(valid);}
		var entry:Array<Dynamic> = [name, v1, v2];
		if (replace)
		{
			var original = labNote.events[labSub];
			if (name == original[0])
			{
				entry = original.copy();
				entry[1] = v1;
				if (labType == 5 || labType == 6 || labType >= 10) entry[2] = v2;
				// Preserve authored fields not represented by the four lab controls.
				if ([1,2,7,10,11].contains(labType)) try {
					var column = labType >= 10 ? 2 : 1;
					var old:Dynamic = Json.parse(ChartEvents.text(original[column]));
					var changed:Dynamic = Json.parse(ChartEvents.text(entry[column]));
					if (VSliceEventPayload.object(old)) {
						for (key in Reflect.fields(old)) {
							if (!Reflect.hasField(changed,key)
								|| (labType == 1 && ['widescreenScaleX','widescreenScaleY'].contains(key))
								|| (labType == 2 && ['useStart','startScroll'].contains(key))
								|| (labType == 7 && ['scale','offsetX','offsetY','shouldBop'].contains(key)))
								Reflect.setField(changed,key,Reflect.field(old,key));
						}
						entry[column] = Json.stringify(changed);
					}
				} catch (_:Dynamic) { labStatus.text='Use Edit values for this event'; return; }
			}
		}
		writeLabEvent(at, entry, replace);
		labStatus.text = replace ? 'Event updated' : 'Event added';
	}

	// Keep row metadata and the relative order of simultaneous commands.
	function writeLabEvent(at:Float, entry:Array<Dynamic>, replace:Bool):Void
	{
		var before = labNote;
		var parts:Array<EventMetaNote> = [];
		var row:Array<Dynamic> = [at, [entry]];
		var index = 0;
		if (replace)
		{
			var old = makeNoteDataCopy(before.songData, true);
			var remaining:Array<Array<Dynamic>> = old[1];
			if (at == before.strumTime)
			{
				index = labSub;
				remaining[index] = entry;
				row = old;
			}
			else if (remaining.length > 1)
			{
				remaining.splice(labSub, 1);
				var sibling = createEvent(old);
				sibling.chartOrder = before.chartOrder;
				parts.push(sibling);
			}
			else row = row.concat(old.slice(2));
		}
		var next = createEvent(row);
		if (replace && at == before.strumTime) next.chartOrder = before.chartOrder;
		parts.push(next);
		resetSelectedNotes();
		if (replace)
		{
			events.remove(before);
			addUndoAction(MOVE_NOTE, {originalEvents: [before], movedEvents: parts});
		}
		else addUndoAction(ADD_NOTE, {events: parts});
		for (part in parts) events.push(part);
		haxe.ds.ArraySort.sort(events, compareEvents);
		labNote = next;
		curEventSelected = labSub = index;
		selectedNotes.push(next);
		onSelectNote();
		loadLab();
		softReloadNotes();
	}

	function labLane(name:String):Int return switch(name){
		case 'V-Slice Focus Camera','V-Slice Camera Focus','Camera Focus','Target Camera','Camera Follow Pos':0;
		case 'V-Slice Zoom Camera','Zoom Camera','Add Camera Zoom','Camera Base Zoom':1;
		default:2;
	}
	function labDuration():Float {
		var end:Float=getMaxNoteTime(PlayState.SONG.notes.length-1);
		return Math.isFinite(end)&&end>0?end:1;
	}
	function labEventWidth(item:Array<Dynamic>,time:Float,total:Float):Int {
		var w=3;
		if(labLane(item[0])<2 || item[0]=='V-Slice Scroll Velocity'){
			var p:Dynamic = item[0]=='V-Slice Scroll Velocity' ? VSliceEventPayload.parse(ChartEvents.text(item[1]),'velocity') : cameraEvent(item);
			if(p!=null&&p.ease!='CLASSIC'&&p.ease!='INSTANT'){
				var bpm=Conductor.getBPMFromSeconds(time).bpm;
				if(bpm>0)w=Std.int(Math.max(3,Math.min(240,p.duration*15000/bpm/total*239)));
			}
		}
		return w;
	}
	function handleLabPointer():Void {
		if(labTimeline==null||!mainBox.visible||mainBox.isMinimized||isMovingNotes||PlayState.SONG==null)return;
		if(!labDragging&&!FlxG.mouse.overlaps(labTimeline,camUI))return;
		var pt=FlxG.mouse.getWorldPosition(camUI);
		var x=pt.x-labTimeline.x,y=pt.y-labTimeline.y;pt.put();
		var total=labDuration();
		if(FlxG.mouse.justPressed&&!labDragging){
			var lane=Std.int(FlxMath.bound(Math.floor(y/18),0,2)),best:Float=99999;
			var found:EventMetaNote=null,index=0;
			for(event in events)if(event!=null)for(i=>item in event.events){
				if(labLane(item[0])!=lane)continue;
				var start=FlxMath.bound(event.strumTime/total*239,0,239);
				if(x>=start-4&&x<=start+labEventWidth(item,event.strumTime,total)+4&&Math.abs(x-start)<best){
					best=Math.abs(x-start);found=event;index=i;
				}
			}
			PsychUIInputText.focusOn=null;setSongPlaying(false);ignoreClickForThisFrame=true;
			if(found==null){seekChartTime(FlxMath.bound(x/239*total,0,total));labLast=-1;return;}
			labNote=found;labSub=index;loadLab();labLast=-1;
			if(!lockedEvents){labDragging=true;labDragMoved=false;labDragX=x;labDragAt=found.strumTime;labDragTime=labDragAt;}
			else seekChartTime(found.strumTime);
		}
		if(labDragging){
			ignoreClickForThisFrame=true;
			if(Math.abs(x-labDragX)>=3)labDragMoved=true;
			if(labDragMoved){
				labDragTime=FlxMath.bound(labDragAt+(x-labDragX)/239*total,0,Math.max(0,total-0.001));
				if(!FlxG.keys.pressed.SHIFT){
					var snapped = timeAtRow(Math.round(Conductor.getStep(labDragTime)));
					labDragTime = FlxMath.bound(snapped, 0, Math.max(0, total - 0.001));
				}
				labTime.text=Std.string(Math.round(labDragTime*1000)/1000);labLast=-1;
			}
			if(!FlxG.mouse.pressed){
				labDragging=false;
				if(labDragMoved&&!lockedEvents)moveLabRaw(labDragTime);
				else if(labNote!=null)seekChartTime(labNote.strumTime);
				labLast=-1;
			}
		}
	}
	// Move just the chosen event, preserving its untouched payload and its siblings.
	function moveLabRaw(at:Float):Void {
		var before=labNote;
		if(before==null||!events.contains(before)||labSub<0||labSub>=before.events.length||at==before.strumTime)return;
		writeLabEvent(at, before.events[labSub].copy(), true);
		seekChartTime(at);forceDataUpdate=true;labStatus.text='Event moved';
	}
	function renderLabPreview(now:Float):Void {
		if(labPreview==null||!labPreview.visible)return;
		var stageId=PlayState.SONG.stage;
		if(labStage==null||labStageId!=stageId){
			labStageId=stageId;
			try{labStage=StageData.getStageFile(stageId);}catch(e:Dynamic){labStage=null;}
		}
		if(labStage==null){labPreviewText.text='No stage coordinates available';return;}
		var stage:Dynamic=labStage;
		function point(v:Dynamic,fx:Float,fy:Float):Array<Float> return v!=null&&v.length>=2?[v[0],v[1]]:[fx,fy];
		var anchors=[point(stage.boyfriend,770,100),point(stage.opponent,100,100),point(stage.girlfriend,400,130)];
		var offsets=[point(stage.camera_boyfriend,0,0),point(stage.camera_opponent,0,0),point(stage.camera_girlfriend,0,0)];
		var base:Float=stage.defaultZoom>0?stage.defaultZoom:1;
		var cx:Float=anchors[0][0],cy:Float=anchors[0][1],z:Float=base,focus:Dynamic=null,zoom:Dynamic=null;
		function advance(t:Float):Void{
			if(focus!=null){var f=PlayState.vsliceProgress(focus,t);cx=focus.fromX+(focus.toX-focus.fromX)*f;cy=focus.fromY+(focus.toY-focus.fromY)*f;}
			if(zoom!=null){var f=PlayState.vsliceProgress(zoom,t);z=zoom.from+(zoom.to-zoom.from)*f;}
		}
		var ordered=events.copy();haxe.ds.ArraySort.sort(ordered, compareEvents);
		for(event in ordered)if(event!=null&&event.strumTime<=now)for(item in event.events){
			var name=item[0],at=event.strumTime;
			if(labLane(name)==0){
				var payload:Dynamic = cameraEvent(item);
				if(payload==null)continue;
				advance(at);
				var target:Int=payload.char,tx:Float=payload.x,ty:Float=payload.y;
				if(target>=0){tx+=anchors[target][0]+offsets[target][0];ty+=anchors[target][1]+offsets[target][1];}
				var bpm=Conductor.getBPMFromSeconds(at).bpm;
				focus={start:at,duration:payload.ease=='CLASSIC'||payload.ease=='INSTANT'||bpm<=0?0:payload.duration*15000/bpm,ease:payload.ease,fromX:cx,fromY:cy,toX:tx,toY:ty};
			}else if(labLane(name)==1){
				var payload:Dynamic = cameraEvent(item);if(payload==null)continue;
				advance(at);var bpm=Conductor.getBPMFromSeconds(at).bpm;
				zoom={start:at,duration:payload.ease=='INSTANT'||bpm<=0?0:payload.duration*15000/bpm,ease:payload.ease,from:z,to:payload.zoom*(payload.mode=='stage'?base:1)};
			}
		}
		advance(now);z=Math.max(0.01,z);
		var pixels=labPreview.pixels;pixels.fillRect(new Rectangle(0,0,300,170),0xFF15232F);
		var minX:Float=cx-640/z,maxX:Float=cx+640/z,minY:Float=cy-360/z,maxY:Float=cy+360/z;
		for(a in anchors){minX=Math.min(minX,a[0]-80);maxX=Math.max(maxX,a[0]+80);minY=Math.min(minY,a[1]-80);maxY=Math.max(maxY,a[1]+80);}
		var scale=Math.min(280/Math.max(1,maxX-minX),150/Math.max(1,maxY-minY));
		function px(x:Float):Float return 10+(x-minX)*scale;
		function py(y:Float):Float return 10+(y-minY)*scale;
		var frameX=px(cx-640/z),frameY=py(cy-360/z),fw=1280/z*scale,fh=720/z*scale;
		pixels.fillRect(new Rectangle(frameX,frameY,fw,fh),0xFF294256);
		for(i in 0...3){var a=anchors[i],color=[0xFF58C7FF,0xFFFF657A,0xFF65D6A7][i];pixels.fillRect(new Rectangle(px(a[0])-4,py(a[1])-4,9,9),color);}
		pixels.fillRect(new Rectangle(px(cx)-6,py(cy),13,1),0xFFFFFFFF);
		pixels.fillRect(new Rectangle(px(cx),py(cy)-6,1,13),0xFFFFFFFF);
		labPreview.dirty=true;
		labPreviewText.text='Stage anchor preview (BF blue / Dad red / GF green)\nX '+Math.round(cx)+'  Y '+Math.round(cy)+'  Zoom '+(Math.round(z*100)/100)+'x';
	}
	function refreshLab():Void {
		if(labTimeline==null||PlayState.SONG==null||PlayState.SONG.notes.length==0)return;
		if(labLast>=0&&Math.abs(Conductor.songPosition-labLast)<100&&!forceDataUpdate)return;
		labLast=Conductor.songPosition;
		var duration=labDuration(),pixels=labTimeline.pixels;
		renderLabPreview(Conductor.songPosition);
		pixels.fillRect(new Rectangle(0,0,240,54),0xFF15232F);
		for(i in 1...3)pixels.fillRect(new Rectangle(0,i*18,240,1),0xFF405266);
		for(event in events)if(event!=null)for(item in event.events){
			var name=item[0],lane=labLane(name);
			var at=event.strumTime;
			if(labDragging&&event==labNote&&event.events[labSub]==item)at=labDragTime;
			var x=Std.int(FlxMath.bound(at/duration*239,0,239)),w=labEventWidth(item,at,duration);
			var color=event==labNote?0xFFFFFFFF:lane==0?0xFF58C7FF:lane==1?0xFFBD95FF:0xFF65D6A7;
			pixels.fillRect(new Rectangle(x,lane*18+3,Math.min(w,240-x),12),color);
		}
		var cursor=Std.int(FlxMath.bound(Conductor.songPosition/duration*239,0,239));pixels.fillRect(new Rectangle(cursor,0,1,54),0xFFFFCB6B);labTimeline.dirty=true;
	}

	function addDataTab()
	{
		var tab_group = mainBox.getTab('Data').menu;
		var objX = 10;
		var objY = 25;
		gameOverCharDropDown = new PsychUIDropDownMenu(objX, objY, [''], function(id:Int, character:String)
		{
			PlayState.SONG.gameOverChar = character;
			if(character.length < 1) Reflect.deleteField(PlayState.SONG, 'gameOverChar');
			trace('selected $character');
		});

		objY += 40;
		gameOverSndInputText = new PsychUIInputText(objX, objY, 120, '', 8);
		gameOverSndInputText.onChange = function(old:String, cur:String)
		{
			PlayState.SONG.gameOverSound = cur;
			if(cur.trim().length < 1) Reflect.deleteField(PlayState.SONG, 'gameOverSound');
		}
		objY += 40;
		gameOverLoopInputText = new PsychUIInputText(objX, objY, 120, '', 8);
		gameOverLoopInputText.onChange = function(old:String, cur:String)
		{
			PlayState.SONG.gameOverLoop = cur;
			if(cur.trim().length < 1) Reflect.deleteField(PlayState.SONG, 'gameOverLoop');
		}
		objY += 40;
		gameOverRetryInputText = new PsychUIInputText(objX, objY, 120, '', 8);
		gameOverRetryInputText.onChange = function(old:String, cur:String)
		{
			PlayState.SONG.gameOverEnd = cur;
			if(cur.trim().length < 1) Reflect.deleteField(PlayState.SONG, 'gameOverEnd');
		}

		objY += 35;
		noRGBCheckBox = new PsychUICheckBox(objX, objY, 'Disable Note RGB', 100, updateNotesRGB);
		
		objY += 40;
		noteTextureInputText = new PsychUIInputText(objX, objY, 120, '');
		noteTextureInputText.unfocus = function()
		{
			var changed:Bool = false;
			if(PlayState.SONG.arrowSkin != noteTextureInputText.text) changed = true;
			PlayState.SONG.arrowSkin = noteTextureInputText.text.trim();
			if(PlayState.SONG.arrowSkin.trim().length < 1) PlayState.SONG.arrowSkin = null;

			if(changed)
			{
				var textureLoad:String = 'images/${noteTextureInputText.text}.png';
				if(Paths.fileExists(textureLoad, IMAGE) || noteTextureInputText.text.trim() == '')
				{
					for (note in notes)
					{
						if(note == null) continue;
						note.reloadNote(note.texture);
		
						if(note.width > note.height)
							note.setGraphicSize(GRID_SIZE);
						else
							note.setGraphicSize(0, GRID_SIZE);
		
						note.updateHitbox();
					}
					if(noteTextureInputText.text.trim().length > 0) showOutput('Reloaded notes to: "$textureLoad"');
					else showOutput('Reloaded notes to default texture');
					
				}
				else showOutput('ERROR: "$textureLoad" not found.', true);
			}
		};

		noteSplashesInputText = new PsychUIInputText(objX + 140, objY, 120, '');
		noteSplashesInputText.onChange = function(old:String, cur:String)
		{
			PlayState.SONG.splashSkin = cur;
			if(cur.trim().length < 1) PlayState.SONG.splashSkin = null;
		}
	
		tab_group.add(new FlxText(gameOverCharDropDown.x, gameOverCharDropDown.y - 15, 120, 'Game Over Character:'));
		tab_group.add(new FlxText(gameOverSndInputText.x, gameOverSndInputText.y - 15, 180, 'Game Over Death Sound (sounds/):'));
		tab_group.add(new FlxText(gameOverLoopInputText.x, gameOverLoopInputText.y - 15, 180, 'Game Over Loop Music (music/):'));
		tab_group.add(new FlxText(gameOverRetryInputText.x, gameOverRetryInputText.y - 15, 180, 'Game Over Retry Music (music/):'));
		tab_group.add(gameOverSndInputText);
		tab_group.add(gameOverLoopInputText);
		tab_group.add(gameOverRetryInputText);
		tab_group.add(noRGBCheckBox);

		tab_group.add(new FlxText(noteTextureInputText.x, noteTextureInputText.y - 15, 100, 'Note Texture:'));
		tab_group.add(new FlxText(noteSplashesInputText.x, noteSplashesInputText.y - 15, 120, 'Note Splashes Texture:'));
		tab_group.add(noteTextureInputText);
		tab_group.add(noteSplashesInputText);

		tab_group.add(gameOverCharDropDown); //lowest priority to display properly
	}

	var eventDropDown:PsychUIDropDownMenu;
	var value1InputText:PsychUIInputText;
	var value2InputText:PsychUIInputText;
	var selectedEventText:FlxText;
	var eventDescriptionText:FlxText;

	var eventsList:Array<Array<String>>;
	var curEventSelected:Int = 0;
	static inline var CHART_EVENT_HELP = 'Event from this chart. Its script or stage defines the values.';
	var typingEdit:EventEdit;
	var typingField:Int = -1;

	function finishEventTyping():Void
	{
		typingEdit = null;
		typingField = -1;
	}

	function findEvent(name:String):Int
	{
		for (i => entry in eventsList) if (entry[0] == name) return i;
		return -1;
	}

	function registerEvent(name:String, help:String):Int
	{
		var id = findEvent(name);
		if (id >= 0) return id;
		eventsList.push([name, help]);
		return eventsList.length - 1;
	}

	function refreshEventChoices():Void
	{
		var last = eventDropDown.selectedLabel;
		eventDropDown.list = [for (entry in eventsList) entry[0]];
		var index = findEvent(last);
		eventDropDown.selectedIndex = index < 0 ? 0 : index;
		eventDescriptionText.text = eventsList[eventDropDown.selectedIndex][1];
	}

	function enabledScriptExtensions():Array<String>
	{
		var extensions:Array<String> = [];
		if (backend.ScriptRuntimeProfile.allowLua()) extensions.push('.lua');
		if (backend.ScriptRuntimeProfile.allowHaxe())
		{
			extensions.push('.hx');
			for (path in backend.PsychScriptFiles.alternatives('script.hx'))
				extensions.push('.' + haxe.io.Path.extension(path));
		}
		return extensions;
	}

	function loadEventChoices():Void
	{
		eventsList = defaultEvents.copy();
		var files = loadFileList('custom_events/', null, ['.txt']);
		files.sort(Reflect.compare);
		for (name in files)
		{
			var description = Paths.getTextFromFile('custom_events/$name.txt');
			registerEvent(name, description == null ? CHART_EVENT_HELP : description);
		}
		var extensions = enabledScriptExtensions();
		if (extensions.length > 0)
		{
			var scripts = loadFileList('custom_events/', null, extensions);
			scripts.sort(Reflect.compare);
			for (name in scripts) registerEvent(name, 'Custom event. Check custom_events for its script parameters.');
		}
		if (PlayState.SONG.events != null)
			for (row in PlayState.SONG.events)
			{
				var group:Array<Dynamic> = row[1];
				for (item in group) registerEvent(item[0], CHART_EVENT_HELP);
			}
		refreshEventChoices();
	}

	function resetEditorHistory():Void
	{
		finishEventTyping();
		undoActions = [];
		currentUndo = 0;
	}

	function beginEventEdit():EventEdit
	{
		var edit:EventEdit = {changes: [], previousIndex: curEventSelected, nextIndex: curEventSelected};
		if (lockedEvents || isMovingNotes) return edit;
		for (note in selectedNotes)
		{
			if (note == null || !note.isEvent) continue;
			var event:EventMetaNote = cast note;
			if (event.events.length == 0 || !events.contains(event)) continue;
			edit.changes.push({note: event, before: event.events, after: ChartEvents.copyGroup(event.events)});
		}
		return edit;
	}

	function recordEventEdit(edit:EventEdit):Void
	{
		if (edit.changes.length == 0) return;
		for (change in edit.changes) change.note.setGroup(change.after);
		labEditable = false;
		curEventSelected = edit.nextIndex;
		addUndoAction(EDIT_EVENT, edit);
		forceDataUpdate = true;
		labLast = -1;
	}

	function restoreEventEdit(edit:EventEdit, forward:Bool):Void
	{
		resetSelectedNotes();
		for (change in edit.changes)
		{
			change.note.setGroup(forward ? change.after : change.before);
			if (!lockedEvents) selectedNotes.push(change.note);
		}
		curEventSelected = forward ? edit.nextIndex : edit.previousIndex;
		onSelectNote();
	}

	// All keystrokes in one focused field make one undo step.
	function changeEventField(field:Int, value:String):Void
	{
		if (lockedEvents || isMovingNotes || selectedNotes.length == 0) return;
		var continuing = typingEdit != null && typingField == field;
		var edit = continuing ? typingEdit : beginEventEdit();
		if (edit.changes.length == 0) return;
		var changed = false;
		for (change in edit.changes)
		{
			var group = change.after;
			var index = selectedNotes.length > 1 ? group.length - 1 : curEventSelected;
			if (index < 0 || index >= group.length || ChartEvents.text(group[index][field]) == value) continue;
			group[index][field] = value;
			changed = true;
			if (continuing) change.note.updateEventText();
		}
		if (!changed) return;
		if (!continuing)
		{
			recordEventEdit(edit);
			if (field != 0) { typingEdit = edit; typingField = field; }
		}
		labLast = -1;
		forceDataUpdate = true;
	}

	function editEventGroup(action:String):Void
	{
		PsychUIInputText.focusOn = null;
		if (lockedEvents) { showOutput('Events are locked.', true); return; }
		if (selectedNotes.length != 1 || !selectedNotes[0].isEvent || isMovingNotes)
		{
			showOutput('Select a single event group first.', true);
			return;
		}
		var edit = beginEventEdit();
		if (edit.changes.length == 0) return;
		var change = edit.changes[0];
		var group = change.after;
		var index = curEventSelected;
		if (index < 0 || index >= group.length) return;
		switch (action)
		{
			case 'previous', 'next':
				curEventSelected = FlxMath.wrap(index + (action == 'next' ? 1 : -1), 0, group.length - 1);
				updateSelectedEventText();
				return;
			case 'duplicate':
				group.insert(index + 1, group[index].copy());
				edit.nextIndex = index + 1;
			case 'remove':
				if (group.length == 1)
				{
					actionRemoveNotes(null, [change.note]);
					addUndoAction(DELETE_NOTE, {events: [change.note]});
					onSelectNote();
					return;
				}
				group.splice(index, 1);
				edit.nextIndex = index < group.length ? index : index - 1;
			case 'earlier', 'later':
				var target = index + (action == 'earlier' ? -1 : 1);
				if (target < 0 || target >= group.length) return;
				group.insert(target, group.splice(index, 1)[0]);
				edit.nextIndex = target;
			default: return;
		}
		recordEventEdit(edit);
		updateSelectedEventText();
	}

	function importEventRows(rows:Array<Dynamic>, replace:Bool):Bool
	{
		if (lockedEvents || isMovingNotes || labDragging) return false;
		var imported:Array<EventMetaNote> = [];
		try
		{
			for (row in rows) imported.push(createEvent(row));
		}
		catch (error:Dynamic)
		{
			for (note in imported) note.destroy();
			showOutput('Could not import events: ' + Std.string(error), true);
			return false;
		}
		if (imported.length == 0) return false;
		resetSelectedNotes();
		labNote = null;
		labEditable = false;
		curEventSelected = 0;
		if (replace)
		{
			addUndoAction(MOVE_NOTE, {originalEvents: events.copy(), movedEvents: imported});
			events = imported.copy();
		}
		else
		{
			addUndoAction(ADD_NOTE, {events: imported});
			events = events.concat(imported);
		}
		haxe.ds.ArraySort.sort(events, compareEvents);
		for (event in imported)
			for (item in event.events) registerEvent(item[0], CHART_EVENT_HELP);
		refreshEventChoices();
		refreshChartTiming();
		showOutput('Imported ' + imported.length + ' event groups.');
		return true;
	}

	function addEventsTab()
	{
		var tab = mainBox.getTab('Events').menu;
		tab.add(new FlxText(10, 4, 305, 'Event name (type to search)', 11));
		eventDropDown = new PsychUIDropDownMenu(10, 20, [], function(id:Int, name:String)
		{
			if (id < 0 || id >= eventsList.length) return;
			eventDescriptionText.text = eventsList[id][1];
			changeEventField(0, eventsList[id][0]);
		}, 278);
		eventDropDown.searchAnywhere = true;

		tab.add(new PsychUIButton(10, 49, '<', () -> editEventGroup('previous'), 36, 25));
		tab.add(new PsychUIButton(51, 49, '>', () -> editEventGroup('next'), 36, 25));
		selectedEventText = new FlxText(95, 55, 215, '', 11);
		selectedEventText.visible = false;
		tab.add(selectedEventText);
		tab.add(new PsychUIButton(10, 80, 'Duplicate', () -> editEventGroup('duplicate'), 82, 25));
		tab.add(new PsychUIButton(96, 80, 'Remove', () -> editEventGroup('remove'), 72, 25));
		tab.add(new PsychUIButton(172, 80, 'Earlier', () -> editEventGroup('earlier'), 66, 25));
		tab.add(new PsychUIButton(242, 80, 'Later', () -> editEventGroup('later'), 66, 25));

		value1InputText = new PsychUIInputText(10, 125, 144, '', 10);
		value2InputText = new PsychUIInputText(164, 125, 144, '', 10);
		value1InputText.onChange = function(old:String, cur:String) changeEventField(1, cur);
		value2InputText.onChange = function(old:String, cur:String) changeEventField(2, cur);
		value1InputText.unfocus = finishEventTyping;
		value2InputText.unfocus = finishEventTyping;
		tab.add(new FlxText(10, 109, 140, 'Value 1', 11));
		tab.add(new FlxText(164, 109, 140, 'Value 2', 11));
		tab.add(value1InputText);
		tab.add(value2InputText);
		tab.add(new PsychUIButton(10, 153, 'Previous', () -> browseEvent(-1), 86, 26));
		tab.add(new PsychUIButton(101, 153, 'Next', () -> browseEvent(1), 65, 26));
		tab.add(new PsychUIButton(171, 153, 'Open Event Lab', () -> openLab(), 137, 26));
		eventDescriptionText = new FlxText(10, 188, 300, defaultEvents[0][1], 10);
		tab.add(eventDescriptionText);
		tab.add(eventDropDown);
	}

	var susLengthLastVal:Float = 0; //used for multiple notes selected
	var susLengthStepper:PsychUINumericStepper;
	var strumTimeStepper:PsychUINumericStepper;
	var noteTypeDropDown:PsychUIDropDownMenu;
	var noteTypes:Array<String>;
	function addNoteTab()
	{
		var tab_group = mainBox.getTab('Note').menu;
		var objX = 10;
		var objY = 25;

		susLengthStepper = new PsychUINumericStepper(objX, objY, Conductor.stepCrochet / 2, 0, 0, Conductor.stepCrochet * 128, 1, 80);
		susLengthStepper.onValueChange = function()
		{
			var halfStep:Float = (Conductor.stepCrochet / 2);
			trace(halfStep, susLengthStepper.value);
			var val:Float = Math.round(susLengthStepper.value / halfStep) * halfStep;
			susLengthStepper.value = val;
			if(susLengthLastVal != susLengthStepper.value)
			{
				if(selectedNotes.length > 1)
				{
					for (note in selectedNotes)
					{
						if(note == null || note.isEvent) continue;
						note.setSustainLength(note.sustainLength + (susLengthStepper.value - susLengthLastVal), Conductor.stepCrochet, curZoom);
					}
				}
				else if(selectedNotes.length == 1) selectedNotes[0].setSustainLength(susLengthStepper.value, Conductor.stepCrochet, curZoom);
				susLengthLastVal = susLengthStepper.value;
			}
		};

		objY += 40;
		strumTimeStepper = new PsychUINumericStepper(objX, objY, Conductor.stepCrochet, 0, -5000, Math.POSITIVE_INFINITY, 3, 120);
		strumTimeStepper.onValueChange = function()
		{
			if(selectedNotes.length < 1) return;

			var firstTime:Float = selectedNotes[0].strumTime;
			for (note in selectedNotes)
			{
				if(note == null) continue;

				note.setStrumTime(Math.max(-5000, strumTimeStepper.value + (note.strumTime - firstTime)));
				positionNoteYOnTime(note);

				if(note.isEvent)
				{
					cast (note, EventMetaNote).updateEventText();
				}
			}
			notes.sort(PlayState.sortByTime);
			haxe.ds.ArraySort.sort(events, compareEvents);
			timingDirty = true;
			labLast = -1;
			softReloadNotes();
		};
		
		objY += 40;
		noteTypeDropDown = new PsychUIDropDownMenu(objX, objY, [], function(id:Int, changeToType:String)
		{
			var newSelected:Array<MetaNote> = [];
			var typeSelected:String = noteTypes[id].trim();
			for (note in selectedNotes)
			{
				if(note == null || note.isEvent) continue;

				if(typeSelected != null && typeSelected.length > 0)
					note.songData[3] = typeSelected;
				else
					if (note.songData.length == 4) note.songData.pop();
				else if (note.songData.length > 4) note.songData[3] = '';

				var id:Int = notes.indexOf(note);
				if(id > -1)
				{
					notes[id] = createNote(note.songData, sectionForTime(note.strumTime));
					actionReplaceNotes(note, notes[id]);
					newSelected.push(notes[id]);
					note.destroy();
				}
			}
			selectedNotes = newSelected;
			softReloadNotes();
		}, 150);
		
		tab_group.add(new FlxText(susLengthStepper.x, susLengthStepper.y - 15, 80, 'Sustain length:'));
		tab_group.add(new FlxText(strumTimeStepper.x, strumTimeStepper.y - 15, 100, 'Note Hit time (ms):'));
		tab_group.add(new FlxText(noteTypeDropDown.x, noteTypeDropDown.y - 15, 80, 'Note Type:'));
		tab_group.add(susLengthStepper);
		tab_group.add(strumTimeStepper);
		tab_group.add(noteTypeDropDown);
	}

	var mustHitCheckBox:PsychUICheckBox;
	var gfSectionCheckBox:PsychUICheckBox;
	var altAnimSectionCheckBox:PsychUICheckBox;

	var changeBpmCheckBox:PsychUICheckBox;
	var changeBpmStepper:PsychUINumericStepper;
	var beatsPerSecStepper:PsychUINumericStepper;

	function addSectionTab()
	{
		var affectNotes:PsychUICheckBox = null;
		var affectEvents:PsychUICheckBox = null;
		var copyLastSecStepper:PsychUINumericStepper = null;
		var tab_group = mainBox.getTab('Section').menu;
		var objX = 10;
		var objY = 10;
		function copyNotesOnSection(?secOff:Int = 0, ?showMessage:Bool = true) //Used on "Copy Section" and "Copy Last Section" buttons
		{
			var curSectionTime:Null<Float> = cachedSectionTimes[curSec - secOff];
			if(curSectionTime == null)
			{
				//showOutput('ERROR: Unknown section??', true);
				return;
			}

			var nextSectionTime:Null<Float> = cachedSectionTimes[curSec - secOff + 1];
			if(nextSectionTime == null) nextSectionTime = Math.POSITIVE_INFINITY;

			var notesCopyNum:Int = 0;
			if(affectNotes.checked)
			{
				copiedNotes = [];
				for (note in notes)
				{
					if(note.strumTime >= curSectionTime && note.strumTime < nextSectionTime)
					{
						var dataCopy:Array<Dynamic> = makeNoteDataCopy(note.songData, false);
						dataCopy[0] = note.strumTime - curSectionTime;
						copiedNotes.push(dataCopy);
						notesCopyNum++;
					}
				}
			}

			var eventsCopyNum:Int = 0;
			if(affectEvents.checked)
			{
				copiedEvents = [];
				for (event in events)
				{
					if(event.strumTime >= curSectionTime && event.strumTime < nextSectionTime)
					{
						var dataCopy:Array<Dynamic> = makeNoteDataCopy(event.songData, true);
						dataCopy[0] = event.strumTime - curSectionTime;
						copiedEvents.push(dataCopy);
						eventsCopyNum++;
					}
				}
			}

			if(showMessage)
			{
				if(notesCopyNum == 0 && eventsCopyNum == 0)
				{
					showOutput('Nothing to copy!', true);
					return;
				}

				var str:String = '';
				if(notesCopyNum > 0) str += 'Notes Copied: $notesCopyNum';
				if(eventsCopyNum > 0)
				{
					if(str.length > 0) str += '\n';
					str += 'Events Copied: $eventsCopyNum';
				}
	
				if(str.length > 0) showOutput(str);
			}
		}

		mustHitCheckBox = new PsychUICheckBox(objX, objY, 'Must Hit Sec.', 70, function()
		{
			var sec = getCurChartSection();
			if(sec != null) sec.mustHitSection = mustHitCheckBox.checked;
			updateHeads(true);
		});
		gfSectionCheckBox = new PsychUICheckBox(objX + 100, objY, 'GF Section', 70, function()
		{
			var sec = getCurChartSection();
			if(sec != null) sec.gfSection = gfSectionCheckBox.checked;
			updateHeads(true);
		});
		altAnimSectionCheckBox = new PsychUICheckBox(objX + 200, objY, 'Alt Anim', 70, function()
		{
			var sec = getCurChartSection();
			if(sec != null) sec.altAnim = altAnimSectionCheckBox.checked;
		});

		objY += 40;
		changeBpmCheckBox = new PsychUICheckBox(objX, objY, 'Change BPM', 80, function()
		{
			var sec = getCurChartSection();
			if(sec != null)
			{
				sec.changeBPM = changeBpmCheckBox.checked;
				if(!Reflect.hasField(sec, 'bpm')) sec.bpm = changeBpmStepper.value;
				adaptNotesToNewTimes();
			}
		});

		objY += 25;
		changeBpmStepper = new PsychUINumericStepper(objX, objY, 1, 0, 1, 400, 3);
		changeBpmStepper.onValueChange = function()
		{
			var sec = getCurChartSection();
			if(sec != null)
			{
				sec.bpm = changeBpmStepper.value;
				sec.changeBPM = true;
				changeBpmCheckBox.checked = true;
				adaptNotesToNewTimes();
			}
		};

		beatsPerSecStepper = new PsychUINumericStepper(objX + 150, objY, 1, 4, 1, 16, 2);
		beatsPerSecStepper.onValueChange = function()
		{
			beatsPerSecStepper.value = Math.round(beatsPerSecStepper.value * 4) / 4;
			var sec = getCurChartSection();
			if(sec != null)
			{
				sec.sectionBeats = beatsPerSecStepper.value;
				adaptNotesToNewTimes();
			}
		};

		objY += 40;
		var copyButton:PsychUIButton = new PsychUIButton(objX, objY, 'Copy Section', copyNotesOnSection.bind());
		var pasteButton:PsychUIButton = new PsychUIButton(objX + 100, objY, 'Paste Section', function()
		{
			pasteCopiedNotesToSection(affectNotes.checked, affectEvents.checked);
		});
		var clearButton:PsychUIButton = new PsychUIButton(objX + 200, objY, 'Clear', function()
		{
			var clearedNotes:Array<MetaNote> = [];
			var clearedEvents:Array<EventMetaNote> = [];
			for (note in curRenderedNotes)
			{
				if (note == null) continue;
				if (!note.isEvent && affectNotes.checked) clearedNotes.push(note);
				if (note.isEvent && affectEvents.checked && !lockedEvents) clearedEvents.push(cast note);
			}
			if (clearedNotes.length == 0 && clearedEvents.length == 0) return;
			actionRemoveNotes(clearedNotes, clearedEvents);
			addUndoAction(DELETE_NOTE, {notes: clearedNotes, events: clearedEvents});
			onSelectNote();
		});
		clearButton.normalStyle.bgColor = FlxColor.RED;
		clearButton.normalStyle.textColor = FlxColor.WHITE;

		objY += 25;
		affectNotes = new PsychUICheckBox(objX, objY, 'Notes', 60);
		affectNotes.checked = true;
		affectEvents = new PsychUICheckBox(objX + 100, objY, 'Events', 60);

		objY += 32;
		var copyLastSecButton:PsychUIButton = new PsychUIButton(objX, objY, 'Copy Last Section', function()
		{
			var lastCopiedNotes = copiedNotes;
			var lastCopiedEvents = copiedEvents;
			copiedNotes = [];
			copiedEvents = [];
			copyNotesOnSection(Std.int(copyLastSecStepper.value), false);
			pasteCopiedNotesToSection(affectNotes.checked, affectEvents.checked);
			copiedNotes = lastCopiedNotes;
			copiedEvents = lastCopiedEvents;
		});
		copyLastSecButton.resize(80, 26);
		copyLastSecStepper = new PsychUINumericStepper(objX + 110, objY + 2, 1, 1, -999, 999, 0);
		
		objY += 40;
		var swapSectionButton:PsychUIButton = new PsychUIButton(objX, objY, 'Swap Section', function()
		{
			var maxData:Int = GRID_COLUMNS_PER_PLAYER * 2;
			for (note in curRenderedNotes)
			{
				if(note != null && !note.isEvent)
				{
					var data:Int = backend.ChartNoteLane.swapSides(Std.int(note.songData[1]));
					note.changeNoteData(data);
					positionNoteXByData(note);
				}
			}
			softReloadNotes(true);
		});
		var duetSectionButton:PsychUIButton = new PsychUIButton(objX + 100, objY, 'Duet Section', function()
		{
			var side:Int = -1;
			for (note in curRenderedNotes.members)
			{
				if(note == null || note.isEvent || note.gfLane) continue;

				//First figure out if there are notes on more than one player's sides to cancel operation early
				if(side > -1)
				{
					if(Math.floor(note.songData[1] / GRID_COLUMNS_PER_PLAYER) != side)
					{
						showOutput('You cannot press this button with notes on more than one side.');
						return;
					}
				}
				else side = Math.floor(note.songData[1] / GRID_COLUMNS_PER_PLAYER);
			}

			var pushedNotes:Array<MetaNote> = [];
			for (note in curRenderedNotes.members)
			{
				if(note == null || note.isEvent || note.gfLane) continue;

				for (i in 0...2)
				{
					if(i == side) continue;

					var songDataCopy:Array<Dynamic> = note.songData.copy();
					songDataCopy[1] = note.noteData + i * GRID_COLUMNS_PER_PLAYER;
					var newNote = createNote(songDataCopy);
					notes.push(newNote);
					pushedNotes.push(newNote);
				}
			}
			notes.sort(PlayState.sortByTime);
			softReloadNotes(true);
			
			addUndoAction(ADD_NOTE, {notes: pushedNotes});
		});
		var mirrorNotesButton:PsychUIButton = new PsychUIButton(objX + 200, objY, 'Mirror Notes', function()
		{
			var maxData:Int = GRID_COLUMNS_PER_PLAYER * GRID_PLAYERS;
			for (note in curRenderedNotes)
			{
				if(note == null || note.isEvent) continue;

				var data:Int = Std.int(note.songData[1]);
				note.changeNoteData((Math.floor(data / GRID_COLUMNS_PER_PLAYER) * GRID_COLUMNS_PER_PLAYER) + GRID_COLUMNS_PER_PLAYER - note.noteData - 1);
				positionNoteXByData(note);
			}
			softReloadNotes(true);
		});

		tab_group.add(mustHitCheckBox);
		tab_group.add(gfSectionCheckBox);
		tab_group.add(altAnimSectionCheckBox);

		tab_group.add(new FlxText(beatsPerSecStepper.x, beatsPerSecStepper.y - 15, 100, 'Beats per Section:'));
		tab_group.add(changeBpmCheckBox);
		tab_group.add(changeBpmStepper);
		tab_group.add(beatsPerSecStepper);
		
		tab_group.add(copyButton);
		tab_group.add(pasteButton);
		tab_group.add(clearButton);
		tab_group.add(affectNotes);
		tab_group.add(affectEvents);

		tab_group.add(copyLastSecButton);
		tab_group.add(copyLastSecStepper);

		tab_group.add(swapSectionButton);
		tab_group.add(duetSectionButton);
		tab_group.add(mirrorNotesButton);
	}

	function reloadNotesDropdowns()
	{
		if (eventDropDown != null) loadEventChoices();

		// Note type drop down
		if(noteTypeDropDown != null)
		{
			var exts = enabledScriptExtensions();
			exts.push('.txt');
			noteTypes = loadFileList('custom_notetypes/', null, exts);
			for (id => noteType in Note.defaultNoteTypes)
				if(!noteTypes.contains(noteType))
					noteTypes.insert(id, noteType);

			if(Song.chartPath != null && Song.chartPath.length > 0)
			{
				var parentFolder:String = Song.chartPath.replace('\\', '/');
				parentFolder = parentFolder.substr(0, parentFolder.lastIndexOf('/')+1);
				var notetypeFile:Array<String> = CoolUtil.coolTextFile(parentFolder + 'notetypes.txt');
				if(notetypeFile.length > 0)
				{
					for (ntTyp in notetypeFile)
					{
						var name:String = ntTyp.trim();
						if(!noteTypes.contains(name))
							noteTypes.push(name);
					}
				}
			}
			
			// Keep script-only and unknown chart types available, including ones from other engines.
			if (PlayState.SONG.notes != null) for (section in PlayState.SONG.notes)
			{
				if (section == null || section.sectionNotes == null) continue;
				for (note in section.sectionNotes)
					if (note != null && Std.isOfType(note[3], String) && !noteTypes.contains(note[3])) noteTypes.push(note[3]);
			}
			noteTypeDropDown.searchAnywhere = true;
			var displayNoteTypes:Array<String> = noteTypes.copy();
			for (id => key in displayNoteTypes)
			{
				if(id == 0) continue;
				displayNoteTypes[id] = '$id. $key';
			}
			
			var lastSelected:String = noteTypeDropDown.selectedLabel;
			noteTypeDropDown.list = displayNoteTypes;
			noteTypeDropDown.selectedLabel = lastSelected;
			if (noteTypeDropDown.selectedIndex < 0) noteTypeDropDown.selectedIndex = 0;
		}
	}

	function pasteCopiedNotesToSection(?canCopyNotes:Bool = true, ?canCopyEvents:Bool = true, ?showMessage:Bool = true, recordHistory:Bool = true) //Used on "Paste Section" and "Copy Last Section" buttons
	{
		var curSectionTime:Null<Float> = cachedSectionTimes[curSec];
		if(curSectionTime == null)
		{
			showOutput('ERROR: Unknown section??', true);
			return [];
		}

		var pushedNotes:Array<MetaNote> = [];
		var nts:Array<MetaNote> = [];
		var evs:Array<EventMetaNote> = [];
		if(canCopyNotes && copiedNotes.length > 0)
		{
			for (note in copiedNotes)
			{
				if(note == null) continue;
				var dataCopy:Array<Dynamic> = makeNoteDataCopy(note, false);
				dataCopy[0] += curSectionTime;

				var createdNote = createNote(dataCopy, sectionForTime(dataCopy[0]));
				notes.push(createdNote);
				pushedNotes.push(createdNote);
				nts.push(createdNote);
			}
			notes.sort(PlayState.sortByTime);
		}

		if(canCopyEvents && !lockedEvents && copiedEvents.length > 0)
		{
			for (event in copiedEvents)
			{
				if(event == null) continue;
				var dataCopy:Array<Dynamic> = makeNoteDataCopy(event, true);
				dataCopy[0] += curSectionTime;

				var createdEvent = createEvent(dataCopy);
				events.push(createdEvent);
				pushedNotes.push(createdEvent);
				evs.push(createdEvent);
			}
			haxe.ds.ArraySort.sort(events, compareEvents);
		}
		loadSection();
		
		if(showMessage)
		{
			if(nts.length == 0 && evs.length == 0)
			{
				showOutput('Nothing to paste!', true);
				return [];
			}

			var str:String = '';
			if(nts.length > 0) str += 'Notes Added: ${nts.length}';
			if(evs.length > 0)
			{
				if(str.length > 0) str += '\n';
				str += 'Events Added: ${evs.length}';
			}

			if(str.length > 0) showOutput(str);
		}
		if (recordHistory && (nts.length > 0 || evs.length > 0)) addUndoAction(ADD_NOTE, {notes: nts, events: evs});
		return pushedNotes;
	}

	var songNameInputText:PsychUIInputText;
	var allowVocalsCheckBox:PsychUICheckBox;

	var bpmStepper:PsychUINumericStepper;
	var scrollSpeedStepper:PsychUINumericStepper;
	var audioOffsetStepper:PsychUINumericStepper;

	var stageDropDown:PsychUIDropDownMenu;
	var playerDropDown:PsychUIDropDownMenu;
	var opponentDropDown:PsychUIDropDownMenu;
	var girlfriendDropDown:PsychUIDropDownMenu;
	
	function addSongTab()
	{
		var tab_group = mainBox.getTab('Song').menu;
		var objX = 10;
		var objY = 25;

		songNameInputText = new PsychUIInputText(objX, objY, 100, 'None', 8);
		songNameInputText.onChange = function(old:String, cur:String) PlayState.SONG.song = cur;

		allowVocalsCheckBox = new PsychUICheckBox(objX, objY + 20, 'Allow Vocals', 80, function()
		{
			PlayState.SONG.needsVoices = allowVocalsCheckBox.checked;
			loadMusic();
		});
		var reloadAudioButton:PsychUIButton = new PsychUIButton(objX + 120, objY, 'Reload Audio', function() loadMusic(true), 80);

		#if mac
		var reloadJsonButton:PsychUIButton = new PsychUIButton(objX + 205, objY, 'Reload JSON', function()
		{
			var cur = Paths.formatToSongPath(songNameInputText.text);
			var curdiff = Highscore.formatSong(cur, PlayState.storyDifficulty);
			var diff = false;
			var loadedChart:SwagSong = try {
				diff = true;
				Song.getChart(curdiff, cur);
			} catch (e) {
				diff = false;
				Song.getChart(cur, cur);
			}
			if (!canOpenChart(loadedChart)) return;

			var func:Void->Void = function()
			{
				loadChart(loadedChart);
				Song.chartPath = diff ? curdiff : cur;
				reloadNotesDropdowns();
				prepareReload();
				showOutput('Opened chart "${diff ? curdiff : cur}" successfully!');
			}
					
			if(!ignoreProgressCheckBox.checked) openSubState(new Prompt('Warning: Any unsaved progress\nwill be lost.', func));
			else func();
		}, 80);
		#end

		objY += 65;
		//(x:Float = 0, y:Float = 0, step:Float = 1, defValue:Float = 0, min:Float = -999, max:Float = 999, decimals:Int = 0, ?wid:Int = 60, ?isPercent:Bool = false)
		bpmStepper = new PsychUINumericStepper(objX, objY, 1, 1, 1, 400, 3);
		bpmStepper.onValueChange = function()
		{
			PlayState.SONG.bpm = bpmStepper.value;
			adaptNotesToNewTimes();
		};

		scrollSpeedStepper = new PsychUINumericStepper(objX + 90, objY, 0.1, 1, 0.1, 10, 2);
		scrollSpeedStepper.onValueChange = function() PlayState.SONG.speed = scrollSpeedStepper.value;

		audioOffsetStepper = new PsychUINumericStepper(objX + 180, objY, 1, 0, -86400000, 86400000, 3, 80);
		audioOffsetStepper.onValueChange = function()
		{
			PlayState.SONG.offset = audioOffsetStepper.value;
			Conductor.offset = audioOffsetStepper.value;
			updateWaveform();
		};

		tab_group.add(new FlxText(songNameInputText.x, songNameInputText.y - 15, 80, 'Song Name:'));
		tab_group.add(songNameInputText);
		tab_group.add(allowVocalsCheckBox);
		tab_group.add(reloadAudioButton);
		#if mac
		tab_group.add(reloadJsonButton);
		#end

		// Find characters
		var characters:Array<String> = [];
		//
		
		objY += 40;
		playerDropDown = new PsychUIDropDownMenu(objX, objY, [''], function(id:Int, character:String)
		{
			PlayState.SONG.player1 = character;
			updateJsonData();
			updateHeads(true);
			loadMusic();
			trace('selected $character');
		});
		stageDropDown = new PsychUIDropDownMenu(objX + 140, objY, [''], function(id:Int, stage:String)
		{
			PlayState.SONG.stage = stage;
			StageData.loadDirectory(PlayState.SONG);
			trace('selected $stage');
		});
		
		opponentDropDown = new PsychUIDropDownMenu(objX, objY + 40, [''], function(id:Int, character:String)
		{
			PlayState.SONG.player2 = character;
			updateJsonData();
			updateHeads(true);
			loadMusic();
			trace('selected $character');
		});
		
		girlfriendDropDown = new PsychUIDropDownMenu(objX, objY + 80, [''], function(id:Int, character:String)
		{
			PlayState.SONG.gfVersion = character;
			updateJsonData();
			updateHeads(true);
			loadMusic();
			trace('selected $character');
		});
		
		tab_group.add(new FlxText(bpmStepper.x, bpmStepper.y - 15, 50, 'BPM:'));
		tab_group.add(new FlxText(scrollSpeedStepper.x, scrollSpeedStepper.y - 15, 80, 'Scroll Speed:'));
		tab_group.add(new FlxText(audioOffsetStepper.x, audioOffsetStepper.y - 15, 100, 'Audio Offset (ms):'));
		tab_group.add(bpmStepper);
		tab_group.add(scrollSpeedStepper);
		tab_group.add(audioOffsetStepper);

		//dropdowns
		tab_group.add(new FlxText(stageDropDown.x, stageDropDown.y - 15, 80, 'Stage:'));
		tab_group.add(new FlxText(playerDropDown.x, playerDropDown.y - 15, 80, 'Player:'));
		tab_group.add(new FlxText(opponentDropDown.x, opponentDropDown.y - 15, 80, 'Opponent:'));
		tab_group.add(new FlxText(girlfriendDropDown.x, girlfriendDropDown.y - 15, 80, 'Girlfriend:'));
		tab_group.add(stageDropDown);
		tab_group.add(girlfriendDropDown);
		tab_group.add(opponentDropDown);
		tab_group.add(playerDropDown);
		tab_group.add(new FlxText(10, 244, 280, 'Vocal layout (saved with chart):', 11));
		audioModeDropDown = new PsychUIDropDownMenu(10, 262, ['Auto detect', 'Mixed vocals', 'Separate voices'], function(index:Int, label:String) {
			Reflect.setField(PlayState.SONG, 'audioMode', ['auto', 'mixed', 'split'][index]);
			loadMusic();
		}, 166);
		tab_group.add(audioModeDropDown);
		tab_group.add(new PsychUIButton(190, 260, 'Import audio...', function() {
			setAdvancedMode(false); mainBox.selectedName = 'Song';
			showOutput('Choose Inst or a vocal role in the left panel. OGG files are imported into this song.');
		}, 116, 26));
		tab_group.add(new FlxText(10, 300, 300, 'Mixed = one Vocals track. Separate = BF, GF and Opponent. Missing roles stay silent.', 11));
	}

	function addFileTab()
	{
		var tab = upperBox.getTab('File');
		var tab_group = tab.menu;
		var btnX = tab.x - upperBox.x;
		var btnY = 1;
		var btnWid = Std.int(tab.width);

		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  New', function()
		{
			var func:Void->Void = function()
			{
				openNewChart();
				reloadNotesDropdowns();
				prepareReload();
			}

			if(!ignoreProgressCheckBox.checked) openSubState(new Prompt('Are you sure you want to start over?', func));
			else func();
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Open Chart...', function()
		{
			if(!fileDialog.completed || isMovingNotes || labDragging) return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			fileDialog.open(function()
			{
				try
				{
					var filePath:String = fileDialog.path.replace('\\', '/');
					var loadedChart:SwagSong = Song.parseJSON(fileDialog.data, filePath.substr(filePath.lastIndexOf('/')));
					if (!canOpenChart(loadedChart)) return;

					var func:Void->Void = function()
					{
						loadChart(loadedChart);
						Song.chartPath = fileDialog.path;
						reloadNotesDropdowns();
						prepareReload();
						showOutput('Opened chart "${Song.chartPath}" successfully!');
					}
					
					if(!ignoreProgressCheckBox.checked) openSubState(new Prompt('Warning: Any unsaved progress\nwill be lost.', func));
					else func();
				}
				catch(e:Exception)
				{
					showOutput('Error: ${e.message}', true);
					trace(e.stack);
				}
			});
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Open Autosave...', function()
		{
			if(!fileDialog.completed || isMovingNotes || labDragging) return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			var fileList:Array<String>;
			try { fileList = ChartBackups.list(); }
			catch (error:Dynamic)
			{
				showOutput('Cannot open backups. ' + Std.string(error), true);
				return;
			}
			if (fileList.length == 0)
			{
				showOutput('No autosave files found.', true);
				return;
			}

			var maxItems:Int = Std.int(Math.min(5, fileList.length));
			var radioGrp:PsychUIRadioGroup = new PsychUIRadioGroup(0, 0, fileList, 25, maxItems, false, 240);
			radioGrp.checked = 0;

			var hei:Float = radioGrp.height + 160;
			openSubState(new BasePrompt(420, hei, 'Choose an Autosave',
				function(state:BasePrompt) {
					upperBox.isMinimized = true;
					upperBox.bg.visible = false;

					var btn:PsychUIButton = new PsychUIButton(state.bg.x + state.bg.width - 40, state.bg.y, 'X', state.close, 40);
					btn.cameras = state.cameras;
					state.add(btn);

					radioGrp.screenCenter(X);
					radioGrp.y = state.bg.y + 80;
					radioGrp.cameras = state.cameras;
					state.add(radioGrp);

					var btn:PsychUIButton = new PsychUIButton(0, radioGrp.y + radioGrp.height + 20, 'Load', function()
					{
						var autosaveName:String = fileList[radioGrp.checked];
						var path:String = 'backups/$autosaveName';
						state.close();

						if(FileSystem.exists(path))
						{
							try
							{
								var loadedChart:SwagSong = Song.parseJSON(File.getContent(path), autosaveName, null);
								if(loadedChart == null || !Reflect.hasField(loadedChart, '__original_path'))
								{
									showOutput('Error: File loaded is not a valid Psych Engine autosave.', true);
									return;
	
								}
	
								if (!canOpenChart(loadedChart)) return;
								Reflect.deleteField(loadedChart, '__original_path');
								var func:Void->Void = function()
								{
									// A restored document is an unsaved copy. The path in a
									// backup can be null, stale, or point to a newer chart.
									Song.chartPath = null;
									loadChart(loadedChart);
									reloadNotesDropdowns();
									prepareReload();
	
									cleanChartSnapshot = '';
									showOutput('Recovered "$autosaveName". Save a copy to keep your changes.');
								}
								
								if(!ignoreProgressCheckBox.checked) openSubState(new Prompt('Warning: Any unsaved progress\nwill be lost.', func));
								else func();
							}
							catch(e:Exception)
							{
								showOutput('Error on loading autosave: ${e.message}', true);
							}
						}
						else showOutput('Error! Autosave file selected could not be found, huh??', true);
					});
					btn.cameras = state.cameras;
					btn.screenCenter(X);
					state.add(btn);
				}
			));
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		if(SHOW_EVENT_COLUMN)
		{
			btnY += 20;
			var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Open Events...', function()
			{
				if (lockedEvents || isMovingNotes) { showOutput('Unlock events and finish moving notes first.', true); return; }
				if(!fileDialog.completed || isMovingNotes || labDragging) return;
				upperBox.isMinimized = true;
				upperBox.bg.visible = false;
	
				fileDialog.open(function()
				{
					try
					{
						var filePath:String = fileDialog.path.replace('\\', '/');
						var eventsFile:SwagSong = Song.parseJSON(fileDialog.data, filePath.substr(filePath.lastIndexOf('/')));
						if(eventsFile == null || Reflect.hasField(eventsFile, 'scrollSpeed') || eventsFile.events == null)
						{
							showOutput('Error: File loaded is not a Psych Engine chart/events file.', true);
							return;
						}
	
						var loadedEvents:Array<Dynamic> = eventsFile.events;
						if(loadedEvents.length < 1)
						{
							showOutput('Events file loaded is empty.', true);
							return;
						}
	
						openSubState(new BasePrompt('Events Found! Choose an action.',
							function(state:BasePrompt)
							{
								var btnY = 390;
								var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Replace All', function()
								{
									if (importEventRows(loadedEvents, true)) state.close();
								});
								btn.normalStyle.bgColor = FlxColor.RED;
								btn.normalStyle.textColor = FlxColor.WHITE;
								btn.screenCenter(X);
								btn.x -= 125;
								btn.cameras = state.cameras;
								state.add(btn);
								
								var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Add', function()
								{
									if (importEventRows(loadedEvents, false)) state.close();
								});
								btn.screenCenter(X);
								btn.cameras = state.cameras;
								state.add(btn);
						
								var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Cancel', state.close);
								btn.screenCenter(X);
								btn.x += 125;
								btn.cameras = state.cameras;
								state.add(btn);
							}
						));
					}
					catch(e:Exception)
					{
						showOutput('Error: ${e.message}', true);
						trace(e.stack);
					}
				});
			}, btnWid);
			btn.text.alignment = LEFT;
			tab_group.add(btn);
		}

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Save', function()
		{
			if(!fileDialog.completed || isMovingNotes || labDragging) return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			saveChart();
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Save as...', function()
		{
			if(!fileDialog.completed || isMovingNotes || labDragging) return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			saveChart(false);
		},btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		if(SHOW_EVENT_COLUMN)
		{
			btnY += 20;
			var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Save Events...', function()
			{
				if(!fileDialog.completed || isMovingNotes || labDragging) return;
				upperBox.isMinimized = true;
	
				updateChartData();
				fileDialog.save('events.json', PsychJsonPrinter.print({events: PlayState.SONG.events, format: 'psych_v1'}, ['events']),
					function() { Song.clearChartCache(); showOutput('Events saved successfully to: ${fileDialog.path}'); }, null,
					function() showOutput('Error on saving events!', true));
			}, btnWid);
			btn.text.alignment = LEFT;
			tab_group.add(btn);
		}

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Reload Chart', function()
		{
			if (!fileDialog.completed || isMovingNotes || labDragging) return;
			var func:Void->Void = function()
			{
				if(Song.chartPath == null)
				{
					showOutput('You must save/load a Chart first to Reload it!', true);
					return;
				}
	
				if(FileSystem.exists(Song.chartPath))
				{
					try
					{
						var reloadedChart:SwagSong = Song.parseJSON(File.getContent(Song.chartPath));
						if (!canOpenChart(reloadedChart)) return;
						Song.clearChartCache();
						loadChart(reloadedChart);
						reloadNotesDropdowns();
						prepareReload();
						showOutput('Chart reloaded successfully!');
					}
					catch(e:Exception)
					{
						showOutput('Error: ${e.message}', true);
						trace(e.stack);
					}
				}
				else showOutput('You must save/load a Chart first to Reload it!', true);
			}

			if(!ignoreProgressCheckBox.checked) openSubState(new Prompt('Warning: Any unsaved progress will be lost', func));
			else func();
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);
		
		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Save (V-Slice)...', function()
		{
			if(!fileDialog.completed || isMovingNotes || labDragging) return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			fileDialog.openDirectory('Save V-Slice Chart/Metadata JSONs', function()
			{
				try
				{
					var path:String = fileDialog.path.replace('\\', '/');

					var chartName:String = Paths.formatToSongPath(PlayState.SONG.song) + '.json';
					chartName = chartName.substring(chartName.lastIndexOf('/')+1, chartName.lastIndexOf('.'));

					var chartFile:String = '$path/$chartName-chart.json';
					var metadataFile:String = '$path/$chartName-metadata.json';

					updateChartData();
					var pack:VSlicePackage = VSlice.export(PlayState.SONG);

					ClientPrefs.toggleVolumeKeys(false);
					openSubState(new BasePrompt('Metadata',
						function(state:BasePrompt)
						{
							var btnX = 640;
							var btnY = 400;
							var btn:PsychUIButton = new PsychUIButton(btnX, btnY, 'Save', function()
							{
								overwriteSavedSomething = false;
								overwriteCheck(chartFile, '$chartName-chart.json', PsychJsonPrinter.print(pack.chart, ['events', 'notes', 'scrollSpeed']), function()
								{
									overwriteCheck(metadataFile, '$chartName-metadata.json', PsychJsonPrinter.print(pack.metadata, ['characters', 'difficulties', 'timeChanges']), function()
									{
										if(overwriteSavedSomething)
											showOutput('Files saved successfully to: $path!');
									});
								});
								state.close();
							});
							btn.normalStyle.bgColor = FlxColor.GREEN;
							btn.normalStyle.textColor = FlxColor.WHITE;
							btn.cameras = state.cameras;
							state.add(btn);
							
							var btn:PsychUIButton = new PsychUIButton(btnX + 100, btnY, 'Cancel', state.close);
							btn.cameras = state.cameras;
							state.add(btn);
							
							var textX = FlxG.width/2 - 155;
							var textY = 360;
							var artistInput:PsychUIInputText = new PsychUIInputText(textX, textY, 120, pack.metadata.artist, 8);
							artistInput.cameras = state.cameras;
							artistInput.onChange = function(old:String, cur:String) pack.metadata.artist = cur;

							var charterInput:PsychUIInputText = new PsychUIInputText(textX + 190, textY, 120, pack.metadata.charter, 8);
							charterInput.cameras = state.cameras;
							charterInput.onChange = function(old:String, cur:String) pack.metadata.charter = cur;
							
							var artistTxt:FlxText = new FlxText(artistInput.x, artistInput.y - 15, 100, 'Artist/Composer:');
							artistTxt.cameras = state.cameras;
							var charterTxt:FlxText = new FlxText(charterInput.x, charterInput.y - 15, 100, 'Charter:');
							charterTxt.cameras = state.cameras;
							state.add(artistTxt);
							state.add(charterTxt);
							state.add(artistInput);
							state.add(charterInput);
						}
					));

					//trace(pack.chart);
					//trace(pack.metadata);
					//trace(chartName, chartFile, metadataFile);
				}
				catch(e:Exception)
				{
					showOutput('Error: ${e.message}', true);
					trace(e.stack);
				}
			});
		},btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Psych to V-Slice...', function()
		{
			if(!fileDialog.completed || isMovingNotes || labDragging) return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			fileDialog.open('song.json', 'Open a Psych Engine Chart JSON', function()
			{
				var filePath:String = fileDialog.path.replace('\\', '/');
				var loadedChart:SwagSong = Song.parseJSON(fileDialog.data, filePath.substr(filePath.lastIndexOf('/')));
				if(loadedChart == null || !Reflect.hasField(loadedChart, 'song')) //Check if chart is ACTUALLY a chart and valid
				{
					showOutput('Error: File loaded is not a Psych Engine 0.x.x/FNF 0.2.x.x chart.', true);
					return;
				}

				var selectedName = haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(filePath));
				var baseName = Paths.formatToSongPath(loadedChart.song);
				var sourceDiff = selectedName.startsWith(baseName + '-') ? selectedName.substr(baseName.length+1) : Difficulty.getDefault();
				sourceDiff = Paths.formatToSongPath(sourceDiff);
				var pack:VSlicePackage = VSlice.export(loadedChart,sourceDiff);
				for (choice in Difficulty.list) {
					var candidate = Paths.formatToSongPath(choice);
					if (candidate != '' && !pack.metadata.playData.difficulties.contains(candidate))
						pack.metadata.playData.difficulties.push(candidate);
				}
				if(pack.chart == null || pack.metadata == null)
				{
					showOutput('Error: Chart loaded is invalid.', true);
					return;
				}

				ClientPrefs.toggleVolumeKeys(false);
				openSubState(new BasePrompt('Metadata',
					function(state:BasePrompt)
					{
						var songName:String = Paths.formatToSongPath(pack.metadata.songName);
						if (songName=='' || songName.indexOf('/')>=0 || songName.indexOf('\\')>=0) {
							showOutput('Invalid chart filename',true);
							state.close();
							return;
						}
						var parentFolder:String = filePath.substring(0, filePath.lastIndexOf('/')+1);
						var artistInput, charterInput, difficultiesInput:PsychUIInputText = null;

						var btnX = 640;
						var btnY = 400;
						var btn:PsychUIButton = new PsychUIButton(btnX, btnY, 'Save', function()
						{
							try
							{
								var diffs:Array<String> = pack.metadata.playData.difficulties;
								if(diffs != null && diffs.length > 0)
								{
									var diffsFound:Array<String> = [];
									var speeds:Map<String,Float> = [];
									var notesByDiff:Map<String,Array<VSliceNote>> = [];
									var defaultDiff:String = Paths.formatToSongPath(Difficulty.getDefault());
									for (diff in diffs)
									{
										if (diffsFound.contains(diff) || !~/^[A-Za-z0-9_-]+$/.match(diff)) continue;
										if (diff == sourceDiff) {
											speeds.set(diff,pack.chart.scrollSpeed.get(diff));
											notesByDiff.set(diff,pack.chart.notes.get(diff));
											diffsFound.push(diff);
											continue;
										}
										var diffPostfix:String = (diff != defaultDiff) ? '-$diff' : '';
										var chartToFind:String = parentFolder + songName + diffPostfix + '.json';
										if(FileSystem.exists(chartToFind))
										{
											var diffChart:SwagSong = Song.parseJSON(File.getContent(chartToFind), songName + diffPostfix);
											if(diffChart != null)
											{
												var subpack:VSlicePackage = VSlice.export(diffChart,diff);
												var	diffSpeed:Null<Float> = subpack.chart.scrollSpeed.get(diff);
												var diffNotes:Array<VSliceNote> = subpack.chart.notes.get(diff);
												if(diffSpeed != null && diffNotes != null)
												{
													speeds.set(diff, diffSpeed);
													notesByDiff.set(diff, diffNotes);
													diffsFound.push(diff);
												}
												//trace(diff, diffSpeed, diffNotes.length);
											}
										}
										else trace('File not found: $chartToFind');
									}
									
									if (diffsFound.length==0) throw 'No requested difficulty is present';
									pack.metadata.playData.difficulties = diffsFound;
									pack.chart.scrollSpeed = speeds;
									pack.chart.notes = notesByDiff;
									var chartToFind:String = parentFolder + 'events.json';
									if(FileSystem.exists(chartToFind))
									{
										var eventsChart:SwagSong = Song.parseJSON(File.getContent(chartToFind), 'events');
										if(eventsChart != null)
										{
											var external = serein.converter.ChartEventCodec.exportRows(eventsChart.events);
											if (external.length > 0)
											{
												// Authored camera moves replace only the automatic section fallback.
												if (Lambda.exists(external,v -> v.e=='FocusCamera') &&
													!Lambda.exists(serein.converter.ChartEventCodec.exportRows(loadedChart.events),v -> v.e=='FocusCamera'))
													pack.chart.events = pack.chart.events.filter(v -> v.e!='FocusCamera');
												for (event in external)
												{
													if(event == null) continue;
													pack.chart.events.push(event);
												}
											}
											haxe.ds.ArraySort.sort(pack.chart.events,(a,b)->Reflect.compare(a.t,b.t));
										}
									}

									fileDialog.openDirectory('Save V-Slice Chart/Metadata JSONs', function()
									{
										overwriteSavedSomething = false;
										var path:String = fileDialog.path.replace('\\', '/');
										if(path.endsWith('/')) path = path.substr(0, path.length-1);
										overwriteCheck('$path/$songName-chart.json', '$songName-chart.json', PsychJsonPrinter.print(pack.chart, ['events', 'notes', 'scrollSpeed']), function()
										{
											overwriteCheck('$path/$songName-metadata.json', '$songName-metadata.json', PsychJsonPrinter.print(pack.metadata, ['characters', 'difficulties', 'timeChanges']), function()
											{
												if(overwriteSavedSomething)
													showOutput('Files saved successfully to: $path!');
											});
										});
									});
								}
								else showOutput('Error: You need atleast one difficulty to export.', true);
							}
							catch(e:Exception)
							{
								showOutput('Error: ${e.message}', true);
								trace(e.stack);
							}
							state.close();
						});
						btn.normalStyle.bgColor = FlxColor.GREEN;
						btn.normalStyle.textColor = FlxColor.WHITE;
						btn.cameras = state.cameras;
						state.add(btn);
						
						var btn:PsychUIButton = new PsychUIButton(btnX + 100, btnY, 'Cancel', state.close);
						btn.cameras = state.cameras;
						state.add(btn);
						
						var textX = FlxG.width/2 - 180;
						var textY = 360;
						artistInput = new PsychUIInputText(textX, textY, 120, pack.metadata.artist, 8);
						artistInput.cameras = state.cameras;
						artistInput.onChange = function(old:String, cur:String) pack.metadata.artist = cur;
	
						charterInput = new PsychUIInputText(textX + 150, textY, 120, pack.metadata.charter, 8);
						charterInput.cameras = state.cameras;
						charterInput.onChange = function(old:String, cur:String) pack.metadata.charter = cur;

						var diffs:Array<String> = pack.metadata.playData.difficulties;
						if(diffs == null || diffs.length == 0) pack.metadata.playData.difficulties = diffs = ['easy', 'normal', 'hard'];
						difficultiesInput = new PsychUIInputText(textX, textY + 42, 160, diffs.join(', '), 8);
						difficultiesInput.cameras = state.cameras;
						difficultiesInput.forceCase = LOWER_CASE;
						difficultiesInput.onChange = function(old:String, cur:String)
						{
							pack.metadata.playData.difficulties = cur.split(',');

							var diffs:Array<String> = pack.metadata.playData.difficulties;
							for (num => diff in diffs)
								diffs[num] = Paths.formatToSongPath(StringTools.trim(diff));

							while(diffs.contains('')) //Clear invalids cuz people might be stupid
								diffs.remove('');
						}
						
						var artistTxt:FlxText = new FlxText(artistInput.x, artistInput.y - 15, 100, 'Artist/Composer:');
						artistTxt.cameras = state.cameras;
						var charterTxt:FlxText = new FlxText(charterInput.x, charterInput.y - 15, 100, 'Charter:');
						charterTxt.cameras = state.cameras;
						var difficultiesTxt:FlxText = new FlxText(difficultiesInput.x, difficultiesInput.y - 15, 100, 'Difficulties:');
						difficultiesTxt.cameras = state.cameras;
						state.add(artistTxt);
						state.add(charterTxt);
						state.add(difficultiesTxt);
						state.add(artistInput);
						state.add(charterInput);
						state.add(difficultiesInput);
					}
				));
			});
		},btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  V-Slice to Psych...', function()
		{
			if(!fileDialog.completed || isMovingNotes || labDragging) return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			fileDialog.open('chart.json', 'Open a V-Slice Chart file', function()
			{
				var chart:VSliceChart = cast Json.parse(fileDialog.data);
				if(chart == null || chart.version == null || chart.notes == null || chart.scrollSpeed == null)
				{
					showOutput('Error: File loaded is not a valid FNF V-Slice chart.', true);
					return;
				}

				fileDialog.open('metadata.json', 'Open a V-Slice Metadata file', function()
				{
					var metadata:VSliceMetadata = cast Json.parse(fileDialog.data);
					if(metadata == null || metadata.version == null || metadata.playData == null || metadata.songName == null ||
						metadata.playData.difficulties == null || metadata.timeChanges == null || metadata.timeChanges.length < 1)
					{
						showOutput('Error: File loaded is not a valid FNF V-Slice metadata.', true);
						return;
					}

					try
					{
						var pack:PsychPackage = VSlice.convertToPsych(chart, metadata);
						if(pack.difficulties != null)
						{
							fileDialog.openDirectory('Save Converted Psych JSONs', function()
							{
								var path:String = fileDialog.path.replace('\\', '/');
								if(!path.endsWith('/')) path += '/';

								var diffs:Array<String> = metadata.playData.difficulties.copy();
								var defaultDiff:String = Paths.formatToSongPath(Difficulty.getDefault());
								function nextChart()
								{
									while(diffs.length > 0)
									{
										var diffName:String = diffs[0];
										diffs.remove(diffName);
										if(!pack.difficulties.exists(diffName)) continue;
		
										var diffPostfix:String = (diffName != defaultDiff) ? '-$diffName' : '';
										var chartData:SwagSong = pack.difficulties.get(diffName);
										var chartName:String = Paths.formatToSongPath(chartData.song) + diffPostfix + '.json';
										overwriteCheck(path + chartName, chartName, PsychJsonPrinter.print(chartData, ['sectionNotes', 'events']), nextChart, true);
										return;
									}
	
									if(pack.events != null)
									{
										overwriteCheck(path + 'events.json', 'events.json', PsychJsonPrinter.print(pack.events, ['events']), function()
										{
											if(overwriteSavedSomething)
												showOutput('Files saved successfully to: ${fileDialog.path}!');
										}, true);
									}
									else if(overwriteSavedSomething)
										showOutput('Files saved successfully to: ${fileDialog.path}!');
								}
								
								overwriteSavedSomething = false;
								nextChart();
							});
						}
						else showOutput('Error: No difficulties found.');
					}
					catch(e:Exception)
					{
						showOutput('Error: ${e.message}', true);
						trace(e.stack);
					}
				});
			});
		},btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);
		
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Update (Legacy)...', function()
		{
			if(!fileDialog.completed || isMovingNotes || labDragging) return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			fileDialog.open(function()
			{
				var oldSong = PlayState.SONG;
				try
				{
					var filePath:String = fileDialog.path.replace('\\', '/');
					filePath = filePath.substring(filePath.lastIndexOf('/')+1, filePath.lastIndexOf('.'));

					var loadedChart:SwagSong = Song.parseJSON(fileDialog.data, filePath, '');
					if(loadedChart == null || !Reflect.hasField(loadedChart, 'song')) //Check if chart is ACTUALLY a chart and valid
					{
						showOutput('Error: File loaded is not a Psych Engine 0.x.x/FNF 0.2.x.x chart.', true);
						return;
					}

					var fmt:String = loadedChart.format;
					if(fmt == null || fmt.length < 1)
						fmt = loadedChart.format = 'unknown';

					if(!fmt.startsWith('psych_v1'))
					{
						loadedChart.format = 'psych_v1_convert';
						Song.convert(loadedChart);
						var converted = PsychJsonPrinter.print(loadedChart, ['sectionNotes', 'events']);
						#if android
						// SAF imports are temporary cache copies; export the converted bytes
						// through the picker instead of reporting a cache overwrite as saved.
						fileDialog.save(filePath + '.json', converted, function() {
							showOutput('Updated "' + filePath + '" to psych_v1 and saved successfully.');
						}, null, function() showOutput('Could not save the converted chart.', true));
						#else
						var written = RecoverableChartWriter.save(fileDialog.path, converted);
						if (written.recoveryPath != null) showOutput('Converted; previous copy retained at: ' + written.recoveryPath);
						else showOutput('Updated "$filePath" from format "$fmt" to "psych_v1" successfully!');
						#end
					}
					else showOutput('Chart is already up-to-date! Format: "$fmt"', true);
				}
				catch(e:Exception)
				{
					showOutput('Error: ${e.message}', true);
					trace(e.stack);
				}
			});
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Preview (F12)', openEditorPlayState, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);
		
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Playtest (Enter)', () -> goToPlayState(), btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Exit', requestEditorExit, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);
	}

	var lockedEvents:Bool = false;
	function addEditTab()
	{
		var tab = upperBox.getTab('Edit');
		var tab_group = tab.menu;
		var btnX = tab.x - upperBox.x;
		var btnY = 1;
		var btnWid = Std.int(tab.width);

		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Undo', undo, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Redo', redo, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Select All', function()
		{
			var sel = selectedNotes.copy();
			selectedNotes = curRenderedNotes.members.filter(n -> n != null && (!lockedEvents || !n.isEvent));
			addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
			onSelectNote();
			trace('Notes selected: ' + selectedNotes.length);
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		if(SHOW_EVENT_COLUMN)
		{
			btnY++;
			btnY += 20;
			var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Lock Events', btnWid);
			btn.onClick = function()
			{
				if (isMovingNotes || labDragging) return;
				lockedEvents = !lockedEvents;
				if(lockedEvents) btn.text.text = '  Unlock Events';
				else btn.text.text = '  Lock Events';
				eventLockOverlay.visible = lockedEvents;
	
				if(lockedEvents && selectedNotes.length >= 1)
				{
					var onlyNotes = selectedNotes.filter((note:MetaNote) -> !note.isEvent);
					resetSelectedNotes();
					selectedNotes = onlyNotes;
					onSelectNote();
				}
				softReloadNotes();
			};
			btn.text.alignment = LEFT;
			tab_group.add(btn);
		}
		
		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Autosave Settings...', btnWid);
		btn.onClick = function()
		{
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;
			openSubState(new BasePrompt(400, 160, 'Autosave Settings',
				function(state:BasePrompt)
				{
					var btn:PsychUIButton = new PsychUIButton(state.bg.x + state.bg.width - 40, state.bg.y, 'X', state.close, 40);
					btn.cameras = state.cameras;
					state.add(btn);

					var checkbox:PsychUICheckBox = null;
					var timeStepper:PsychUINumericStepper = null;

					timeStepper = new PsychUINumericStepper(state.bg.x + 50, state.bg.y + 90, 1, autoSaveCap, 1, 30, 0);
					timeStepper.onValueChange = function() {
						autoSaveTime = 0;
						checkbox.checked = true;
						autoSaveCap = chartEditorSave.data.autoSave = Std.int(timeStepper.value);
					};
					timeStepper.cameras = state.cameras;

					checkbox = new PsychUICheckBox(timeStepper.x + 80, timeStepper.y, 'Enabled', 60, function() {
						autoSaveTime = 0;
						autoSaveCap = chartEditorSave.data.autoSave = checkbox.checked ? Std.int(timeStepper.value) : 0;
					});
					checkbox.checked = (autoSaveCap > 0);
					checkbox.cameras = state.cameras;
					
					var maxFileStepper:PsychUINumericStepper = new PsychUINumericStepper(checkbox.x + 140, checkbox.y, 1, backupLimit, 0, 50, 0);
					maxFileStepper.onValueChange = function() {
						autoSaveTime = 0;
						checkbox.checked = true;
						chartEditorSave.data.backupLimit = backupLimit = Std.int(maxFileStepper.value);
					};
					maxFileStepper.cameras = state.cameras;

					var txt1:FlxText = new FlxText(timeStepper.x, timeStepper.y - 15, 100, 'Time (in minutes):');
					txt1.cameras = state.cameras;
					var txt2:FlxText = new FlxText(maxFileStepper.x, maxFileStepper.y - 15, 100, 'Per chart limit:');
					txt2.cameras = state.cameras;

					state.add(txt1);
					state.add(txt2);
					state.add(checkbox);
					state.add(timeStepper);
					state.add(maxFileStepper);
				}
			));

		};
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Clear All Notes', function()
		{
			var func:Void->Void = function()
			{
				resetSelectedNotes();
				addUndoAction(DELETE_NOTE, {notes: notes.copy()});
				notes = [];
				loadSection();
			}

			if(!ignoreProgressCheckBox.checked) openSubState(new Prompt('Delete all Notes in the song?', func));
			else func();
		}, btnWid);
		btn.normalStyle.bgColor = FlxColor.RED;
		btn.normalStyle.textColor = FlxColor.WHITE;
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		if(SHOW_EVENT_COLUMN)
		{
			btnY += 20;
			var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Clear All Events', function()
			{
				if (lockedEvents || isMovingNotes) { showOutput('Unlock events and finish moving notes first.', true); return; }
				var func:Void->Void = function()
				{
					resetSelectedNotes();
					addUndoAction(DELETE_NOTE, {events: events.copy()});
					events = [];
					loadSection();
				}
	
				if(!ignoreProgressCheckBox.checked) openSubState(new Prompt('Delete all Events in the song?', func));
				else func();
			}, btnWid);
			btn.normalStyle.bgColor = FlxColor.RED;
			btn.normalStyle.textColor = FlxColor.WHITE;
			btn.text.alignment = LEFT;
			tab_group.add(btn);
		}
	}

	var showLastGridButton:PsychUIButton;
	var showNextGridButton:PsychUIButton;
	var noteTypeLabelsButton:PsychUIButton;
	var vortexEditorButton:PsychUIButton;
	function addViewTab()
	{
		var tab = upperBox.getTab('View');
		var tab_group = tab.menu;
		var btnX = tab.x - upperBox.x;
		var btnY = 1;
		var btnWid = Std.int(tab.width);

		if(chartEditorSave.data.waveformEnabled != null)
			waveformEnabled = chartEditorSave.data.waveformEnabled;
		if(chartEditorSave.data.waveformTarget != null)
			waveformTarget = chartEditorSave.data.waveformTarget;
		if(chartEditorSave.data.waveformColor != null)
			waveformSprite.color = CoolUtil.colorFromString(chartEditorSave.data.waveformColor);

		showLastGridButton = new PsychUIButton(btnX, btnY, '', function()
		{
			showPreviousSection = !showPreviousSection;
			updateGridVisibility();
		}, btnWid);
		showLastGridButton.text.alignment = LEFT;
		tab_group.add(showLastGridButton);

		btnY += 20;
		showNextGridButton = new PsychUIButton(btnX, btnY, '', function()
		{
			showNextSection = !showNextSection;
			updateGridVisibility();
		}, btnWid);
		showNextGridButton.text.alignment = LEFT;
		tab_group.add(showNextGridButton);

		btnY++;
		btnY += 20;
		noteTypeLabelsButton = new PsychUIButton(btnX, btnY, '', function()
		{
			showNoteTypeLabels = !showNoteTypeLabels;
			updateGridVisibility();
		}, btnWid);
		noteTypeLabelsButton.text.alignment = LEFT;
		tab_group.add(noteTypeLabelsButton);

		btnY++;
		btnY += 20;
		vortexEditorButton = new PsychUIButton(btnX, btnY, vortexEnabled ? '  Vortex Editor ON' : '  Vortex Editor OFF', function()
		{
			vortexEnabled = !vortexEnabled;
			chartEditorSave.data.vortex = vortexEnabled;
			vortexIndicator.visible = strumLineNotes.visible = strumLineNotes.active = vortexEnabled;
			vortexEditorButton.text.text = vortexEnabled ? '  Vortex Editor ON' : '  Vortex Editor OFF';

			for (note in strumLineNotes)
			{
				note.playAnim('static');
				note.resetAnim = 0;
			}
			prevGridBg.vortexLineEnabled = gridBg.vortexLineEnabled = nextGridBg.vortexLineEnabled = vortexEnabled;
		}, btnWid);
		vortexEditorButton.text.alignment = LEFT;
		tab_group.add(vortexEditorButton);
		
		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Waveform...', function()
		{
			ClientPrefs.toggleVolumeKeys(false);
			openSubState(new BasePrompt(320, 200, 'Waveform Settings',
				function(state:BasePrompt) {
					upperBox.isMinimized = true;
					upperBox.bg.visible = false;

					var btn:PsychUIButton = new PsychUIButton(state.bg.x + state.bg.width - 40, state.bg.y, 'X', state.close, 40);
					btn.cameras = state.cameras;
					state.add(btn);

					var check:PsychUICheckBox = new PsychUICheckBox(state.bg.x + 40, state.bg.y + 80, 'Enabled', 60);
					check.onClick = function()
					{
						chartEditorSave.data.waveformEnabled = waveformEnabled = check.checked;
						updateWaveform();
					};
					check.cameras = state.cameras;
					check.checked = waveformEnabled;
					state.add(check);

					var waveformC:String = '0000FF';
					if(chartEditorSave.data.waveformColor != null)
						waveformC = chartEditorSave.data.waveformColor;

					var input:PsychUIInputText = new PsychUIInputText(check.x, check.y + 50, 60, waveformC, 10);
					input.onChange = function(old:String, cur:String)
					{
						chartEditorSave.data.waveformColor = cur;
						waveformSprite.color = CoolUtil.colorFromString(cur);
					}
					input.maxLength = 6;
					input.filterMode = ONLY_HEXADECIMAL;
					input.cameras = state.cameras;
					input.forceCase = UPPER_CASE;

					var options:Array<WaveformTarget> = [INST, PLAYER, OPPONENT, GIRLFRIEND];
					var radioGrp:PsychUIRadioGroup = new PsychUIRadioGroup(check.x + 120, check.y, ['Instrumental', 'Main / BF Vocals', 'Opponent Vocals', 'GF Vocals']);
					radioGrp.cameras = state.cameras;
					radioGrp.onClick = function()
					{
						waveformTarget = chartEditorSave.data.waveformTarget = options[radioGrp.checked];
						updateWaveform();
					};
					radioGrp.checked = options.indexOf(waveformTarget);
					state.add(radioGrp);

					var txt1:FlxText = new FlxText(input.x, input.y - 15, 80, 'Color (Hex):');
					txt1.cameras = state.cameras;
					state.add(txt1);
					state.add(input);
				}
			));
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Go to...', function()
		{
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;
			openSubState(new BasePrompt(420, 200, 'Go to Time/Section:',
				function(state:BasePrompt)
				{
					var curTime:Float = Conductor.songPosition;
					var currentSec:Int = curSec;

					var timeStepper:PsychUINumericStepper = new PsychUINumericStepper(state.bg.x + 100, state.bg.y + 90, 1, Math.floor(curTime)/1000, 0, FlxG.sound.music.length/1000 - 0.01, 2, 80);
					timeStepper.cameras = state.cameras;
					var sectionStepper:PsychUINumericStepper = new PsychUINumericStepper(timeStepper.x + 160, timeStepper.y, 1, currentSec, 0, PlayState.SONG.notes.length - 1, 0);
					sectionStepper.cameras = state.cameras;

					var txt1:FlxText = new FlxText(timeStepper.x, timeStepper.y - 15, 100, 'Time (in seconds):');
					var txt2:FlxText = new FlxText(sectionStepper.x, sectionStepper.y - 15, 100, 'Section:');
					txt1.cameras = state.cameras;
					txt2.cameras = state.cameras;
					state.add(txt1);
					state.add(txt2);
					state.add(timeStepper);
					state.add(sectionStepper);

					var timeTxt:FlxText = new FlxText(15, state.bg.y + state.bg.height - 75, 230, '', 16);
					timeTxt.alignment = CENTER;
					timeTxt.screenCenter(X);
					timeTxt.cameras = state.cameras;
					state.add(timeTxt);
					function updateTime()
					{
						var tm:String = FlxStringUtil.formatTime(curTime / 1000, true);
						var ln:String = FlxStringUtil.formatTime(FlxG.sound.music.length / 1000, true);
						timeTxt.text = '$tm / $ln';
					}
					updateTime();

					timeStepper.onValueChange = function()
					{
						curTime = timeStepper.value * 1000;
						for (i => time in cachedSectionTimes)
						{
							if(time <= curTime)
								currentSec = i;
							else break;
						}
						updateTime();
					};
					sectionStepper.onValueChange = function()
					{
						currentSec = Std.int(sectionStepper.value);
						curTime = cachedSectionTimes[currentSec] + 0.000001;
						updateTime();
					};

					var btn:PsychUIButton = new PsychUIButton(0, timeTxt.y + 30, 'Go To', function()
					{
						curSec = currentSec;
						seekChartTime(curTime);
						loadSection();
						state.close();
					});
					btn.cameras = state.cameras;
					btn.screenCenter(X);
					btn.x -= 60;
					state.add(btn);

					var btn:PsychUIButton = new PsychUIButton(0, btn.y, 'Cancel', state.close);
					btn.cameras = state.cameras;
					btn.screenCenter(X);
					btn.x += 60;
					state.add(btn);
				}
			));
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Theme...', function()
		{
			if(!fileDialog.completed || isMovingNotes || labDragging) return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			openSubState(new BasePrompt(500, 260, 'Chart Editor Theme',
				function(state:BasePrompt)
				{
					var btn:PsychUIButton = new PsychUIButton(state.bg.x + state.bg.width - 40, state.bg.y, 'X', state.close, 40);
					btn.cameras = state.cameras;
					state.add(btn);

					var btnY = 320;
					var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Light', changeTheme.bind(LIGHT));
					btn.screenCenter(X);
					btn.x -= 180;
					btn.cameras = state.cameras;
					state.add(btn);
			
					var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Dark', changeTheme.bind(DARK));
					btn.screenCenter(X);
					btn.x -= 60;
					btn.cameras = state.cameras;
					state.add(btn);
					
					var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Serein', changeTheme.bind(DEFAULT));
					btn.screenCenter(X);
					btn.cameras = state.cameras;
					btn.x += 60;
					state.add(btn);
			
					var btn:PsychUIButton = new PsychUIButton(0, btnY, 'V-Slice', changeTheme.bind(VSLICE));
					btn.screenCenter(X);
					btn.x += 180;
					btn.cameras = state.cameras;
					state.add(btn);

					btnY += 60;
					var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Custom', changeTheme.bind(CUSTOM));
					btn.screenCenter(X);
					btn.x -= 180;
					btn.cameras = state.cameras;
					state.add(btn);

					var customBgC:String = '303030';
					if(chartEditorSave.data.customBgColor != null)
						customBgC = chartEditorSave.data.customBgColor;

					var input:PsychUIInputText = new PsychUIInputText(0, btnY, 80, customBgC, 10);
					input.maxLength = 6;
					input.filterMode = ONLY_HEXADECIMAL;
					input.forceCase = UPPER_CASE;
					input.screenCenter(X);
					input.x -= 60;
					input.cameras = state.cameras;
					input.onChange = function(old:String, cur:String)
					{
						chartEditorSave.data.customBgColor = cur;
						changeTheme(CUSTOM);
					}

					var txt:FlxText = new FlxText(input.x, input.y - 15, 120, 'BG Color:');
					txt.cameras = state.cameras;
					state.add(txt);
					state.add(input);

					var customGridC:Array<String> = ['DFDFDF', 'BFBFBF'];
					if(chartEditorSave.data.customGridColors != null && chartEditorSave.data.customGridColors.length > 1)
						customGridC = chartEditorSave.data.customGridColors;

					var input:PsychUIInputText = new PsychUIInputText(0, btnY, 80, customGridC[0], 10);
					input.maxLength = 6;
					input.filterMode = ONLY_HEXADECIMAL;
					input.forceCase = UPPER_CASE;
					input.screenCenter(X);
					input.x += 60;
					input.cameras = state.cameras;
					input.onChange = function(old:String, cur:String)
					{
						chartEditorSave.data.customGridColors[0] = cur;
						changeTheme(CUSTOM);
					}

					var txt:FlxText = new FlxText(input.x, input.y - 15, 120, 'Grid Colors:');
					txt.cameras = state.cameras;
					state.add(txt);
					state.add(input);

					var input:PsychUIInputText = new PsychUIInputText(0, btnY + 30, 80, customGridC[1], 10);
					input.maxLength = 6;
					input.filterMode = ONLY_HEXADECIMAL;
					input.forceCase = UPPER_CASE;
					input.screenCenter(X);
					input.x += 60;
					input.cameras = state.cameras;
					input.onChange = function(old:String, cur:String)
					{
						chartEditorSave.data.customGridColors[1] = cur;
						changeTheme(CUSTOM);
					}
					state.add(input);

					var customGridOtherC:Array<String> = ['5F5F5F', '4A4A4A'];
					if(chartEditorSave.data.customNextGridColors != null && chartEditorSave.data.customNextGridColors.length > 1)
						customGridOtherC = chartEditorSave.data.customNextGridColors;

					var input:PsychUIInputText = new PsychUIInputText(0, btnY, 80, customGridOtherC[0], 10);
					input.maxLength = 6;
					input.filterMode = ONLY_HEXADECIMAL;
					input.forceCase = UPPER_CASE;
					input.screenCenter(X);
					input.x += 180;
					input.cameras = state.cameras;
					input.onChange = function(old:String, cur:String)
					{
						chartEditorSave.data.customNextGridColors[0] = cur;
						changeTheme(CUSTOM);
					}

					var txt:FlxText = new FlxText(input.x, input.y - 15, 120, 'Next Grid Colors:');
					txt.cameras = state.cameras;
					state.add(txt);
					state.add(input);

					var input:PsychUIInputText = new PsychUIInputText(0, btnY + 30, 80, customGridOtherC[1], 10);
					input.maxLength = 6;
					input.filterMode = ONLY_HEXADECIMAL;
					input.forceCase = UPPER_CASE;
					input.screenCenter(X);
					input.x += 180;
					input.cameras = state.cameras;
					input.onChange = function(old:String, cur:String)
					{
						chartEditorSave.data.customNextGridColors[1] = cur;
						changeTheme(CUSTOM);
					}
					state.add(input);
				}
			));
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, '  Reset UI Boxes', function()
		{
			mainBox.setPosition(mainBoxPosition.x, mainBoxPosition.y);
			infoBox.setPosition(infoBoxPosition.x, infoBoxPosition.y);
			UIEvent(PsychUIBox.DROP_EVENT, btn); //to force a save
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);
	}

	function updateChartData()
	{
		// A save or playtest can be initiated before the next editor frame.
		if (timingDirty && !isMovingNotes && !labDragging) refreshChartTiming();
		else writeChartData();
	}

	function writeChartData():Void
	{
		haxe.ds.ArraySort.sort(notes, PlayState.sortByTime);
		groupNotesBySection();
		haxe.ds.ArraySort.sort(events, compareEvents);
		PlayState.SONG.events = [for (event in events) event.songData];
	}

	function groupNotesBySection():Void
	{
		for (section in PlayState.SONG.notes) section.sectionNotes = [];
		var noteSec = 0;
		for (note in notes)
		{
			if (note == null) continue;
			while (noteSec + 1 < PlayState.SONG.notes.length && cachedSectionTimes[noteSec + 1] <= note.strumTime)
				noteSec++;
			PlayState.SONG.notes[noteSec].sectionNotes.push(note.songData);
		}
	}

	function saveChart(canQuickSave:Bool = true)
	{
		if(!fileDialog.completed || (audioPicker != null && audioPicker.busy)) return;
		if (isMovingNotes || labDragging) { showOutput('Finish moving notes or events before saving.', true); return; }
		PsychUIInputText.focusOn = null;
		updateChartData();
		var chartData:String = PsychJsonPrinter.print(PlayState.SONG, ['sectionNotes', 'events']);
		if(canQuickSave && Song.chartPath != null && Song.chartPath.indexOf('://') < 0 #if android && false #end)
		{
			try
			{
				var written = RecoverableChartWriter.save(Song.chartPath, chartData);
				Song.clearChartCache();
				cleanChartSnapshot = haxe.Json.stringify(PlayState.SONG);
				showOutput(written.recoveryPath == null ? 'Chart saved successfully to: ${Song.chartPath}'
					: 'Chart saved. Previous copy retained at: ' + written.recoveryPath);
			}
			catch(error:Dynamic) showOutput('Could not save chart: ' + Std.string(error), true);
		}
		else
		{
			var chartName:String = Paths.formatToSongPath(PlayState.SONG.song) + '.json';
			if(Song.chartPath != null && Song.chartPath.indexOf('://') < 0)
				chartName = haxe.io.Path.withoutDirectory(Song.chartPath.replace('\\', '/')).trim();
			fileDialog.save(chartName, chartData,
				function()
				{
					var newPath:String = fileDialog.path;
					Song.chartPath = newPath.replace('\\', '/');
					Song.clearChartCache();
					reloadNotesDropdowns();
					cleanChartSnapshot = haxe.Json.stringify(PlayState.SONG);
					showOutput('Chart saved successfully to: $newPath');

				}, null, function() showOutput('Error on saving chart!', true));
		}
	}
	
	inline function getCurChartSection()
	{
		return PlayState.SONG.notes != null ? PlayState.SONG.notes[curSec] : null;
	}

	function updateNotesRGB()
	{
		PlayState.SONG.disableNoteRGB = noRGBCheckBox.checked;

		for (note in notes)
		{
			if(note == null) continue;

			note.rgbShader.enabled = !noRGBCheckBox.checked;
			if(note.rgbShader.enabled)
			{
				var data = backend.NoteTypesConfig.loadNoteTypeData(note.noteType);
				if(data == null || data.length < 1) continue;

				for (line in data)
				{
					var prop:String = line.property.join('.');
					if(prop == 'rgbShader.enabled')
						note.rgbShader.enabled = line.value;
				}
			}
		}

		for (note in strumLineNotes)
			note.rgbShader.enabled = !noRGBCheckBox.checked;
	}

	function updateGridVisibility()
	{
		showLastGridButton.text.text = showPreviousSection	? '  Hide Last Section' :  '  Show Last Section';
		showNextGridButton.text.text = showNextSection		? '  Hide Next Section' :  '  Show Next Section';

		prevGridBg.visible = (curSec > 0 && showPreviousSection);
		nextGridBg.visible = (curSec < PlayState.SONG.notes.length - 1 && showNextSection);
		
		noteTypeLabelsButton.text.text = showNoteTypeLabels ? '  Hide Note Labels' : '  Show Note Labels';
		for (num => text in MetaNote.noteTypeTexts)
			text.visible = showNoteTypeLabels;
		softReloadNotes();
	}

	function adaptNotesToNewTimes():Void
	{
		resetEditorHistory();
		setSongPlaying(false);
		var oldRows = cachedSectionRow;
		var oldMap = Conductor.bpmChangeMap;
		var oldBpm = Conductor.getBPMFromSeconds(Math.NEGATIVE_INFINITY).bpm;
		var playhead = Conductor.songPosition;
		writeChartData();
		// Extend only after retiming. The old song length may be much longer.
		_cacheSections(false);

		function retime(time:Float):Float
		{
			if (time <= 0) return time;
			var step = backend.SongTiming.stepAt(oldMap, time, oldBpm);
			var next = timeAtRow(backend.SongTiming.remapSectionStep(step, oldRows, cachedSectionRow));
			return Math.isFinite(next) && Math.abs(next - time) > 0.0000001 ? next : time;
		}

		for (note in notes)
		{
			if (note == null) continue;
			var start = retime(note.strumTime);
			// A hold can cross both section boundaries and absolute-time BPM events.
			if (note.hasSustain)
			{
				var length = retime(note.strumTime + note.sustainLength) - start;
				if (Math.isFinite(length) && length > 0 && Math.abs(length - note.sustainLength) > 0.0000001)
					note.songData[2] = note.sustainLength = length;
			}
			note.setStrumTime(start);
		}
		// Commands, including Change BPM, remain anchored to authored milliseconds.
		seekChartTime(retime(playhead));
		refreshChartTiming();
		onSelectNote();
	}

	public function UIEvent(id:String, sender:Dynamic)
	{
		//trace(id, sender);
		switch(id)
		{
			case PsychUIButton.CLICK_EVENT, PsychUIDropDownMenu.CLICK_EVENT:
				ignoreClickForThisFrame = true;

			case PsychUIBox.CLICK_EVENT:
				ignoreClickForThisFrame = true;
				if(sender == upperBox) updateUpperBoxBg();

			case PsychUIBox.MINIMIZE_EVENT:
				if(sender == upperBox)
				{
					upperBox.bg.visible = !upperBox.isMinimized;
					updateUpperBoxBg();
				}

			case PsychUIBox.DROP_EVENT:
				chartEditorSave.data.mainBoxPosition = [mainBox.x, mainBox.y];
				chartEditorSave.data.infoBoxPosition = [infoBox.x, infoBox.y];
		}
	}

	function updateUpperBoxBg()
	{
		if(upperBox.selectedTab != null)
		{
			var menu = upperBox.selectedTab.menu;
			upperBox.bg.x = upperBox.x + upperBox.selectedIndex * (upperBox.width/upperBox.tabs.length);
			upperBox.bg.setGraphicSize(menu.width, menu.height + 21);
			upperBox.bg.updateHitbox();
		}
	}

	function openEditorPlayState()
	{
		if (isMovingNotes || labDragging) return;
		if(!audioReady || FlxG.sound.music == null)
		{
			showOutput('Load a valid song to preview!', true);
			return;
		}
		// The compact two-side preview cannot represent independent lanes or stage cameras.
		if(backend.ChartStrumlines.list(PlayState.SONG).length>0 || backend.codename.CodenameCompat.active || notes.filter(n->n!=null && n.songData[1]>=8).length>0 || PlayState.SONG.jsliceBeatZoom!=null || events.filter(e->e.events.filter(item->StringTools.startsWith(item[0],'V-Slice ')).length>0).length>0)
		{PlayState.startOnTime=Math.max(0,Conductor.songPosition);goToPlayState();return;}

		setSongPlaying(false);
		chartEditorSave.flush(); //just in case a random crash happens before loading

		openSubState(new EditorPlayState(cast notes, vocalTracks(), audioSelection != null ? audioSelection.mode : 'mixed'));
		upperBox.isMinimized = true;
		upperBox.visible = mainBox.visible = infoBox.visible = false;
		toolbar.visible = workflow.visible = false;
	}

	function goToPlayState(stagePreview:Bool=false)
	{
		if(!audioReady) { showOutput('Load an instrumental before starting a playtest.', true); return; }
		if(isMovingNotes||labDragging){showOutput('Finish moving notes/events before preview.',true);return;}
		persistentUpdate = false;
		FlxG.mouse.visible = false;
		chartEditorSave.flush();

		setSongPlaying(false);
		updateChartData();
		if(stagePreview){
			var previewSong:SwagSong = cast Json.parse(Json.stringify(PlayState.SONG));
			stagePreviewReturn={chart:PlayState.SONG,path:Song.chartPath,clean:cleanChartSnapshot,time:Conductor.songPosition};
			NativeSong.switchEditorSnapshot(PlayState.SONG,previewSong);
			PlayState.SONG=previewSong;
			PlayState.startOnTime=0;
			PlayState.chartingMode=true;
		}
		StageData.loadDirectory(PlayState.SONG);
		var preview=new PlayState();preview.stagePreviewMode=stagePreview;
		LoadingState.loadAndSwitchState(preview);
		ClientPrefs.toggleVolumeKeys(true);
	}
	
	override function openSubState(SubState:FlxSubState)
	{
		if(!persistentUpdate) setSongPlaying(false);
		super.openSubState(SubState);
	}

	override function closeSubState()
	{
		ClientPrefs.toggleVolumeKeys(true);
		super.closeSubState();
		upperBox.isMinimized = true;
		mainBox.visible = infoBox.visible = toolbar.visible = true;
		upperBox.visible = advancedMode;
		workflow.visible = !advancedMode;
		upperBox.bg.visible = false;
		updateAudioVolume();
	}

	override function destroy()
	{
		disposeExtraVocals();
		Note.globalRgbShaders = [];
		backend.NoteTypesConfig.clearNoteTypesData();

		for (num => text in MetaNote.noteTypeTexts)
			text.destroy();

		MetaNote.noteTypeTexts = [];
		super.destroy();
	}

	function loadFileList(mainFolder:String, ?optionalList:String = null, ?fileTypes:Array<String> = null)
	{
		if(fileTypes == null) fileTypes = ['.json'];

		var fileList:Array<String> = [];
		if(optionalList != null)
		{
			for (file in Mods.mergeAllTextsNamed(optionalList))
			{
				file = file.trim();
				if(file.length > 0 && !fileList.contains(file))
					fileList.push(file);
			}
		}

		for (directory in Mods.directoriesWithFile(Paths.getSharedPath(), mainFolder))
		{
			for (file in FileSystem.readDirectory(directory))
			{
				var path = haxe.io.Path.join([directory, file.trim()]);
				if (!FileSystem.isDirectory(path) && !file.startsWith('readme.'))
				{
					for (fileType in fileTypes)
					{
						var fileToCheck:String = file.substr(0, file.length - fileType.length);
						if(fileToCheck.length > 0 && path.endsWith(fileType) && !fileList.contains(fileToCheck))
						{
							fileList.push(fileToCheck);
							break;
						}
					}
				}
			}
		}
		return fileList;
	}
	
	function loadCharacterFile(char:String):CharacterFile
	{
		if(char != null)
		{
			try
			{
				var path:String = Paths.getPath('characters/' + char + '.json', TEXT);
				#if MODS_ALLOWED
				var unparsedJson = File.getContent(path);
				#else
				var unparsedJson = Assets.getText(path);
				#end
				return cast Json.parse(unparsedJson);
			}
			catch (e:Dynamic) {}
		}
		return null;
	}
	
	var overwriteSavedSomething:Bool = false;
	function overwriteCheck(savePath:String, overwriteName:String, saveData:String, continueFunc:Void->Void = null, ?continueOnCancel:Bool = false)
	{
		var write = function()
		{
			try
			{
				var written = RecoverableChartWriter.save(savePath, saveData);
				overwriteSavedSomething = true;
				if (written.recoveryPath != null) showOutput('Previous copy retained at: ' + written.recoveryPath);
			}
			catch (error:Dynamic)
			{
				showOutput('Could not export ' + overwriteName + ': ' + Std.string(error), true);
				return;
			}
			if(continueFunc != null) continueFunc();
		};
		if(FileSystem.exists(savePath))
			openSubState(new Prompt('Overwrite: "$overwriteName"?', write,
				continueOnCancel ? (function() if(continueFunc != null) continueFunc()) : null));
		else write();
	}

	// Undo/Redo stuff
	var undoActions:Array<UndoStruct> = [];
	var currentUndo:Int = 0;
	function addUndoAction(action:UndoAction, data:Dynamic)
	{
		finishEventTyping();
		labLast = -1;
		if (action == EDIT_EVENT || (action != SELECT_NOTE &&
			((data.events != null && data.events.length > 0) || (data.originalEvents != null && data.originalEvents.length > 0)
				|| (data.movedEvents != null && data.movedEvents.length > 0)))) timingDirty = true;
		function destroyFromArr(arr:Array<MetaNote>)
		{
			if(arr == null || arr.length < 1) return;

			for (note in arr)
				if(note != null)
					note.destroy();
		}

		//trace('pushed action: $action');
		if(currentUndo > 0) undoActions = undoActions.slice(currentUndo);
		currentUndo = 0;
		undoActions.insert(0, {action: action, data: data});
		while(undoActions.length > 15)
		{
			var lastAction:UndoStruct = undoActions.pop();
			if(lastAction != null)
			{
				switch(lastAction.action)
				{
					case DELETE_NOTE:
						destroyFromArr(lastAction.data.notes);
						destroyFromArr(lastAction.data.events);
					case MOVE_NOTE:
						destroyFromArr(lastAction.data.originalNotes);
						destroyFromArr(lastAction.data.originalEvents);
					default:
				}
			}
		}
	}

	function undo()
	{
		if(isMovingNotes || labDragging || currentUndo >= undoActions.length)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
			return;
		}

		PsychUIInputText.focusOn = null;
		finishEventTyping();
		var action:UndoStruct = undoActions[currentUndo];
		switch(action.action)
		{
			case EDIT_EVENT:
				restoreEventEdit(action.data, false);
			case ADD_NOTE:
				actionRemoveNotes(action.data.notes, action.data.events);

			case DELETE_NOTE:
				actionPushNotes(action.data.notes, action.data.events);

			case MOVE_NOTE:
				actionRemoveNotes(action.data.movedNotes, action.data.movedEvents);
				actionPushNotes(action.data.originalNotes, action.data.originalEvents);
				onSelectNote();

			case SELECT_NOTE:
				resetSelectedNotes();
				selectedNotes = action.data.old.copy();
				if(lockedEvents) selectedNotes = selectedNotes.filter((note:MetaNote) -> !note.isEvent);
				onSelectNote();
		}
		syncEventHistory();
		showOutput('Undo #${currentUndo+1}: ${action.action}');
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		currentUndo++;
	}
	function redo()
	{
		if(isMovingNotes || labDragging || currentUndo < 1)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
			return;
		}

		PsychUIInputText.focusOn = null;
		finishEventTyping();
		currentUndo--;
		var action:UndoStruct = undoActions[currentUndo];
		switch(action.action)
		{
			case EDIT_EVENT:
				restoreEventEdit(action.data, true);
			case ADD_NOTE:
				actionPushNotes(action.data.notes, action.data.events);

			case DELETE_NOTE:
				actionRemoveNotes(action.data.notes, action.data.events);

			case MOVE_NOTE:
				actionRemoveNotes(action.data.originalNotes, action.data.originalEvents);
				actionPushNotes(action.data.movedNotes, action.data.movedEvents);
				onSelectNote();

			case SELECT_NOTE:
				resetSelectedNotes();
				selectedNotes = action.data.current.copy();
				if(lockedEvents) selectedNotes = selectedNotes.filter((note:MetaNote) -> !note.isEvent);
				onSelectNote();
		}
		syncEventHistory();
		showOutput('Redo #${currentUndo+1}: ${action.action}');
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}

	function syncEventHistory():Void
	{
		if (lockedEvents) selectedNotes = selectedNotes.filter(n -> !n.isEvent);
		onSelectNote();
		labLast = -1;
		timingDirty = true;
		labDragging = false;
		labNote = selectedNotes.length == 1 && selectedNotes[0].isEvent ? cast selectedNotes[0] : null;
		if (labNote != null)
		{
			labSub = curEventSelected;
			loadLab();
		}
		else if (labStatus != null) labStatus.text = 'Choose an event.';
	}

	function actionPushNotes(dataNotes:Array<MetaNote>, dataEvents:Array<EventMetaNote>)
	{
		resetSelectedNotes();
		if(dataNotes != null && dataNotes.length > 0)
		{
			for (note in dataNotes)
			{
				if(note != null)
				{
					notes.push(note);
					selectedNotes.push(note);
					note.songData[0] = note.strumTime;
					note.songData[1] = note.chartNoteData;
				}
			}
			notes.sort(PlayState.sortByTime);
		}
		if(dataEvents != null && dataEvents.length > 0)
		{
			for (event in dataEvents)
			{
				if(event != null)
				{
					events.push(event);
					selectedNotes.push(event);
					event.songData[0] = event.strumTime;
				}
			}
			haxe.ds.ArraySort.sort(events, compareEvents);
		}
		softReloadNotes();
	}

	function actionRemoveNotes(dataNotes:Array<MetaNote>, dataEvents:Array<EventMetaNote>)
	{
		if(dataNotes != null && dataNotes.length > 0)
		{
			for (note in dataNotes)
			{
				if(note != null)
				{
					notes.remove(note);
					selectedNotes.remove(note);

					if(note.exists)
					{
						note.colorTransform.redMultiplier = note.colorTransform.greenMultiplier = note.colorTransform.blueMultiplier = 1;
						if(note.animation.curAnim != null) note.animation.curAnim.curFrame = 0;
					}
				}

			}
		}
		if(dataEvents != null && dataEvents.length > 0)
		{
			for (event in dataEvents)
			{
				if(event != null)
				{
					events.remove(event);
					selectedNotes.remove(event);

					if(event.exists)
					{
						event.colorTransform.redMultiplier = event.colorTransform.greenMultiplier = event.colorTransform.blueMultiplier = 1;
						if(event.animation.curAnim != null) event.animation.curAnim.curFrame = 0;
					}
				}
			}
		}
		softReloadNotes();
	}

	function actionReplaceNotes(oldNote:MetaNote, newNote:MetaNote)
	{
		for (act in undoActions)
		{
			if (act.action == EDIT_EVENT) continue;
			for (field in Reflect.fields(act.data))
			{
				var fld:Array<MetaNote> = cast Reflect.field(act.data, field);
				if(fld != null && fld.length > 0)
					for (num => actNote in fld)
						if(actNote == oldNote)
							fld[num] = newNote;
			}
		}
	}

	// Ported from the old chart editor
	var wavData:Array<Array<Array<Float>>> = [[[0], [0]], [[0], [0]]];
	function updateWaveform() {
		#if (lime_cffi && !macro)
		if(curSec < 0 || curSec >= cachedSectionTimes.length || !waveformEnabled)
		{
			waveformSprite.visible = false;
			return;
		}

		waveformSprite.visible = true;
		waveformSprite.y = gridBg.y;
		var width:Int = Std.int(GRID_SIZE * GRID_COLUMNS_PER_PLAYER * GRID_PLAYERS);
		var height:Int = Std.int(gridBg.height);
		if(Std.int(waveformSprite.height) != height && waveformSprite.pixels != null)
		{
			waveformSprite.pixels.dispose();
			waveformSprite.pixels.disposeImage();
			waveformSprite.makeGraphic(width, height, 0x00FFFFFF);
		}
		waveformSprite.pixels.fillRect(new Rectangle(0, 0, width, height), 0x00FFFFFF);

		wavData[0][0].resize(0);
		wavData[0][1].resize(0);
		wavData[1][0].resize(0);
		wavData[1][1].resize(0);

		var sound:FlxSound = switch(waveformTarget)
		{
			case INST:
				FlxG.sound.music;
			case PLAYER:
				vocals;
			case OPPONENT:
				opponentVocals;
			case GIRLFRIEND:
				girlfriendVocals;
			default:
				null;
		}
		
		@:privateAccess
		if (sound != null && sound._sound != null && sound._sound.__buffer != null && sound._sound.__buffer.data != null)
		{
			var bytes:Bytes = sound._sound.__buffer.data.toBytes();
			wavData = waveformData(sound._sound.__buffer, bytes, cachedSectionTimes[curSec] - Conductor.offset, cachedSectionTimes[curSec+1] - Conductor.offset, 1, wavData, height);
		}

		// Draws
		var gSize:Int = Std.int(GRID_SIZE * 8);
		var hSize:Int = Std.int(gSize / 2);
		var size:Float = 1;

		var leftLength:Int = (wavData[0][0].length > wavData[0][1].length ? wavData[0][0].length : wavData[0][1].length);
		var rightLength:Int = (wavData[1][0].length > wavData[1][1].length ? wavData[1][0].length : wavData[1][1].length);

		var length:Int = leftLength > rightLength ? leftLength : rightLength;

		for (index in 0...length)
		{
			var lmin:Float = FlxMath.bound(((index < wavData[0][0].length && index >= 0) ? wavData[0][0][index] : 0) * (gSize / 1.12), -hSize, hSize) / 2;
			var lmax:Float = FlxMath.bound(((index < wavData[0][1].length && index >= 0) ? wavData[0][1][index] : 0) * (gSize / 1.12), -hSize, hSize) / 2;

			var rmin:Float = FlxMath.bound(((index < wavData[1][0].length && index >= 0) ? wavData[1][0][index] : 0) * (gSize / 1.12), -hSize, hSize) / 2;
			var rmax:Float = FlxMath.bound(((index < wavData[1][1].length && index >= 0) ? wavData[1][1][index] : 0) * (gSize / 1.12), -hSize, hSize) / 2;

			waveformSprite.pixels.fillRect(new Rectangle(hSize - (lmin + rmin), index * size, (lmin + rmin) + (lmax + rmax), size), FlxColor.WHITE);
		}
		#else
		waveformSprite.visible = false;
		#end
	}

	function waveformData(buffer:AudioBuffer, bytes:Bytes, time:Float, endTime:Float, multiply:Float = 1, ?array:Array<Array<Array<Float>>>, ?steps:Float):Array<Array<Array<Float>>>
	{
		#if (lime_cffi && !macro)
		if (buffer == null || buffer.data == null) return [[[0], [0]], [[0], [0]]];

		var khz:Float = (buffer.sampleRate / 1000);
		var channels:Int = buffer.channels;

		var index:Int = Std.int(time * khz);

		var samples:Float = ((endTime - time) * khz);

		if (steps == null) steps = 1280;

		var samplesPerRow:Float = samples / steps;
		var samplesPerRowI:Int = Std.int(samplesPerRow);

		var gotIndex:Int = 0;

		var lmin:Float = 0;
		var lmax:Float = 0;

		var rmin:Float = 0;
		var rmax:Float = 0;

		var rows:Float = 0;

		var simpleSample:Bool = true;//samples > 17200;
		var v1:Bool = false;

		if (array == null) array = [[[0], [0]], [[0], [0]]];

		while (index < (bytes.length - 1)) {
			if (index >= 0) {
				var byte:Int = bytes.getUInt16(index * channels * 2);

				if (byte > 65535 / 2) byte -= 65535;

				var sample:Float = (byte / 65535);

				if (sample > 0)
					if (sample > lmax) lmax = sample;
				else if (sample < 0)
					if (sample < lmin) lmin = sample;

				if (channels >= 2) {
					byte = bytes.getUInt16((index * channels * 2) + 2);

					if (byte > 65535 / 2) byte -= 65535;

					sample = (byte / 65535);

					if (sample > 0) {
						if (sample > rmax) rmax = sample;
					} else if (sample < 0) {
						if (sample < rmin) rmin = sample;
					}
				}
			}

			v1 = samplesPerRowI > 0 ? (index % samplesPerRowI == 0) : false;
			while (simpleSample ? v1 : rows >= samplesPerRow) {
				v1 = false;
				rows -= samplesPerRow;

				gotIndex++;

				var lRMin:Float = Math.abs(lmin) * multiply;
				var lRMax:Float = lmax * multiply;

				var rRMin:Float = Math.abs(rmin) * multiply;
				var rRMax:Float = rmax * multiply;

				if (gotIndex > array[0][0].length) array[0][0].push(lRMin);
					else array[0][0][gotIndex - 1] = array[0][0][gotIndex - 1] + lRMin;

				if (gotIndex > array[0][1].length) array[0][1].push(lRMax);
					else array[0][1][gotIndex - 1] = array[0][1][gotIndex - 1] + lRMax;

				if (channels >= 2)
				{
					if (gotIndex > array[1][0].length) array[1][0].push(rRMin);
						else array[1][0][gotIndex - 1] = array[1][0][gotIndex - 1] + rRMin;

					if (gotIndex > array[1][1].length) array[1][1].push(rRMax);
						else array[1][1][gotIndex - 1] = array[1][1][gotIndex - 1] + rRMax;
				}
				else
				{
					if (gotIndex > array[1][0].length) array[1][0].push(lRMin);
						else array[1][0][gotIndex - 1] = array[1][0][gotIndex - 1] + lRMin;

					if (gotIndex > array[1][1].length) array[1][1].push(lRMax);
						else array[1][1][gotIndex - 1] = array[1][1][gotIndex - 1] + lRMax;
				}

				lmin = 0;
				lmax = 0;

				rmin = 0;
				rmax = 0;
			}

			index++;
			rows++;
			if(gotIndex > steps) break;
		}

		return array;
		#else
		return [[[0], [0]], [[0], [0]]];
		#end
	}
}
