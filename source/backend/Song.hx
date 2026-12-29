package backend;

import haxe.Json;
import lime.utils.Assets;
import backend.AssetLoader;
import backend.codename.CodenameCompat;
import openfl.utils.AssetType;

import objects.Note;

#if MODS_ALLOWED
import sys.io.File;
import sys.FileSystem;
#end

typedef SwagSong =
{
	var song:String;
	var notes:Array<SwagSection>;
	var events:Array<Dynamic>;
	var bpm:Float;
	var needsVoices:Bool;
	@:optional var audioMode:String;
	@:optional var sereinVocalOffsets:{player:Float, opponent:Float};
	var speed:Float;
	var offset:Float;

	var player1:String;
	var player2:String;
	var gfVersion:String;
	var stage:String;
	var format:String;

	@:optional var gameOverChar:String;
	@:optional var gameOverSound:String;
	@:optional var gameOverLoop:String;
	@:optional var gameOverEnd:String;
	
	@:optional var disableNoteRGB:Bool;

	@:optional var arrowSkin:String;
	@:optional var splashSkin:String;
	@:optional var isAnimated:Bool; // Support for animated icons in the chart
	@:optional var useModcharts:Bool;
	@:optional var jsliceStrumLines:Array<Dynamic>;
	@:optional var jsliceBeatZoom:Dynamic;
}

typedef SwagSection =
{
	var sectionNotes:Array<Dynamic>;
	var sectionBeats:Float;
	var mustHitSection:Bool;
	@:optional var altAnim:Bool;
	@:optional var gfSection:Bool;
	@:optional var bpm:Float;
	@:optional var changeBPM:Bool;
}

// ── psych_v2 typedefs ────────────────────────────────────────────────────────

/** Flat note entry used in the psych_v2 format. */
typedef SongNoteV2 =
{
	var t:Float;               // strumTime (ms)
	var d:Int;                 // 0-3 = player, 4-7 = opponent (absolute, no mustHitSection)
	var l:Float;               // sustainLength in ms (0 = tap note)
	@:optional var type:String; // note type string; omit for default
}

/** Flat event entry used in the psych_v2 format. */
typedef SongEventV2 =
{
	var t:Float;               // time in ms
	var name:String;           // event name
	var v:Dynamic;             // arbitrary value payload
}

/** BPM change entry used in the psych_v2 format. */
typedef BpmChangeV2 =
{
	var time:Float;            // time in ms at which the new BPM takes effect
	var bpm:Float;
}

/** Character names used in the psych_v2 format. */
typedef SongCharactersV2 =
{
	var player:String;
	var opponent:String;
	var girlfriend:String;
}

class Song
{
	public static var chartCache:Map<String, String> = new Map();
	public var song:String;
	public var notes:Array<SwagSection>;
	public var events:Array<Dynamic>;
	public var bpm:Float;
	public var needsVoices:Bool = true;
	public var audioMode:String = 'auto';
	public var arrowSkin:String;
	public var splashSkin:String;
	public var gameOverChar:String;
	public var gameOverSound:String;
	public var gameOverLoop:String;
	public var gameOverEnd:String;
	public var disableNoteRGB:Bool = false;
	public var speed:Float = 1;
	public var stage:String;
	public var player1:String = 'bf';
	public var player2:String = 'dad';
	public var gfVersion:String = 'gf';
	public var format:String = 'psych_v1';

	public static function convert(songJson:Dynamic) // Convert old charts to psych_v1 format
	{
		if(songJson.gfVersion == null)
		{
			songJson.gfVersion = songJson.player3;
			if(Reflect.hasField(songJson, 'player3')) Reflect.deleteField(songJson, 'player3');
		}

		if(songJson.events == null) songJson.events = [];
		if(songJson.notes == null) songJson.notes = [];
		// Legacy event notes can coexist with an explicit events array. Extract
		// them before lane conversion so a negative event lane never becomes a note.
		for (secNum in 0...songJson.notes.length)
		{
			var sec:SwagSection = songJson.notes[secNum];
			if(sec.sectionNotes == null) sec.sectionNotes = [];

			var i:Int = 0;
			var notes:Array<Dynamic> = sec.sectionNotes;
			while(i < notes.length)
			{
				var note:Array<Dynamic> = notes[i];
				if(note[1] < 0)
				{
					songJson.events.push([note[0], [[note[2], note[3], note[4]]]]);
					notes.splice(i, 1);
				}
				else i++;
			}
		}

		var sectionsData:Array<SwagSection> = songJson.notes;
		if(sectionsData == null) return;

		for (section in sectionsData)
		{
			var beats:Null<Float> = cast section.sectionBeats;
			if (beats == null || !Math.isFinite(beats) || beats <= 0)
			{
				var legacySteps:Null<Float> = Reflect.field(section, 'lengthInSteps');
				section.sectionBeats = legacySteps != null && Math.isFinite(legacySteps) && legacySteps > 0 ? legacySteps / 4 : 4;
				if(Reflect.hasField(section, 'lengthInSteps')) Reflect.deleteField(section, 'lengthInSteps');
			}

			for (note in section.sectionNotes)
			{
				// Independent GF columns are already absolute, but their note types
				// still need the same legacy conversion as the other columns.
				if(note[1] < 8)
				{
					var gottaHitNote:Bool = (note[1] < 4) ? section.mustHitSection : !section.mustHitSection;
					note[1] = (note[1] % 4) + (gottaHitNote ? 0 : 4);
				}

				var kind:Dynamic = note[3];
				if(Std.isOfType(kind, Bool))
					note[3] = kind == true ? 'Alt Animation' : '';
				else if(!Std.isOfType(kind, String))
				{
					var index = Std.isOfType(kind, Int) || Std.isOfType(kind, Float) ? Std.int(kind) : -1;
					note[3] = index >= 0 && index < Note.defaultNoteTypes.length ? Note.defaultNoteTypes[index] : '';
				}
			}
		}
	}

	public static var chartPath:String;
	public static var loadedSongName:String;
	public static var lastDetectedSourceFormat:String = '';

	public static function reloadDifficulty(difficulty:Int, ?songFolder:String):SwagSong
	{
		if (difficulty < 0 || difficulty >= Difficulty.list.length) return null;
		var difficultyName = Difficulty.getString(difficulty, false);
		if (CodenameCompat.active)
			return CodenameCompat.openChart(CodenameCompat.packFolder, CodenameCompat.songFolder, difficultyName);

		// The chart title can name a remix. The menu selected the original song key.
		var name = songFolder == null ? loadedSongName : songFolder;
		if (name == null || name.length == 0) name = PlayState.SONG.song;
		var key = Paths.formatToSongPath(name);
		#if MODS_ALLOWED
		if (PlayState.customAudioPath != null)
		{
			var filename = Paths.formatToSongPath(difficultyName) + '.json';
			var path = haxe.io.Path.join([PlayState.customAudioPath, filename]);
			var raw = AssetLoader.loadText(path);
			var chart = raw == null ? null : parseJSON(raw, key);
			if (chart == null) return null;
			StageData.loadDirectory(chart);
			PlayState.SONG = chart;
			loadedSongName = key;
			chartPath = path;
			return chart;
		}
		#end
		return loadFromJson(key + Difficulty.getFilePath(difficulty), key);
	}

	/** Keep the record key intact while routing bundled remix resources to their chart folder. */
	public static function resourceName(chart:SwagSong):String
	{
		if (chart != PlayState.SONG || chartPath == null || loadedSongName == null) return chart.song;
		var path = StringTools.replace(chartPath, '\\', '/');
		var base = Paths.formatToSongPath(loadedSongName);
		if (StringTools.startsWith(path, 'assets/') && Paths.formatToSongPath(chart.song) == base &&
			path.indexOf('/data/' + base + '-erect/') >= 0) return base + '-erect';
		return chart.song;
	}

	/** Keep custom folders, including chart overrides, and use the resolved Erect folder for built-ins. */
	public static function resourceFolder(chart:SwagSong):String
	{
		var base = Paths.formatToSongPath(loadedSongName ?? chart.song);
		var resource = Paths.formatToSongPath(resourceName(chart));
		return resource == base + '-erect' ? resource : base;
	}

	public static function loadFromJson(jsonInput:String, ?folder:String):SwagSong
	{
		if(CodenameCompat.active) return CodenameCompat.reloadChart();
		if(folder == null) folder = jsonInput;
		PlayState.SONG = getChart(jsonInput, folder);
		loadedSongName = folder;
		chartPath = _lastPath;
		if (PlayState.SONG == null)
		{
			trace('Failed to load chart "$jsonInput" from folder "$folder"');
			return null;
		}
		#if windows
		// prevent any saving errors by fixing the path on Windows (being the only OS to ever use backslashes instead of forward slashes for paths)
		chartPath = chartPath.replace('/', '\\');
		#end
		StageData.loadDirectory(PlayState.SONG);
		
		// Format conversion belongs to the in-memory song. Playing or previewing a
		// chart must never replace the author's file; the chart editor owns saving.
		
		return PlayState.SONG;
	}

	static var _lastPath:String;
	public static function getChart(jsonInput:String, ?folder:String):SwagSong
	{
		if(CodenameCompat.active)
		{
			if(jsonInput == 'events') return null; // Native events have already been merged once.
			return CodenameCompat.reloadChart();
		}
		if(folder == null) folder = jsonInput;
		
		var formattedFolder:String = Paths.formatToSongPath(folder);
		var formattedSong:String = Paths.formatToSongPath(jsonInput);
		var usePSlice:Bool = true;
		var modChartPath:String = null;
		#if MODS_ALLOWED
		usePSlice = Mods.currentModDirectory == null || Mods.currentModDirectory.length == 0;
		if (formattedSong != 'events')
		{
			var normalAlias = PSliceSongPaths.normalAlias(formattedFolder, formattedSong);
			if (normalAlias != null)
			{
				// Check both names within each mod before looking in lower-priority roots.
				var path = Paths.modFolders('data/$formattedFolder/$formattedSong.json', 'data/$formattedFolder/$normalAlias.json');
				if (AssetLoader.exists(path, TEXT)) modChartPath = path;
			}
		}
		#end
		if (modChartPath == null && formattedSong != 'events')
		{
			var resolved = PSliceSongPaths.resolve(formattedFolder, formattedSong, chartExists, usePSlice);
			formattedFolder = resolved.folder;
			formattedSong = resolved.chart;
		}
		_lastPath = modChartPath != null ? modChartPath : Paths.json('$formattedFolder/$formattedSong');
		var rawData:String = chartCache.get(_lastPath);
		if(rawData == null)
		{
			rawData = AssetLoader.loadText(_lastPath);
			if(rawData != null)
				chartCache.set(_lastPath, rawData);
		}

		if(rawData == null) return null;
		var chart = parseJSON(rawData, jsonInput);
		if(chart == null) return null;
		if(usePSlice && _lastPath.startsWith('assets/') && jsonInput != 'events')
			chart.stage = PSliceSongPaths.psychStage(chart.stage);
		return chart;
	}

	public static function chartExists(key:String):Bool
	{
		var path = Paths.json(key);
		#if MODS_ALLOWED
		if(FileSystem.exists(path)) return true;
		#end
		return Assets.exists(path);
	}

	public static function clearChartCache():Void
	{
		chartCache.clear();
	}

	public static function parseJSON(rawData:String, ?nameForError:String = null, ?convertTo:String = 'psych_v1'):SwagSong
	{
		lastDetectedSourceFormat = '';
		if (rawData == null || rawData.length == 0)
			return null;

		var songJson:SwagSong = null;
		try
		{
			songJson = cast Json.parse(rawData);
		}
		catch (e:Dynamic)
		{
			trace('Failed to parse chart ${nameForError != null ? nameForError : ""}: $e');
			return null;
		}

		if (songJson == null)
			return null;

		if(Reflect.hasField(songJson, 'song'))
		{
			var subSong:SwagSong = Reflect.field(songJson, 'song');
			if(subSong != null && Type.typeof(subSong) == TObject)
				songJson = subSong;
		}

		if (songJson == null || Type.typeof(songJson) != TObject) return null;
		if (songJson.format != null && !Std.isOfType(songJson.format, String)) return null;

		// Detect if the chart is not formatted (single line with no line breaks)
		var fmt:String = songJson.format;
		if(fmt == null || fmt.length == 0)
		{
			// Check if the raw data has no line breaks (single line = unformatted)
			var lineCount:Int = rawData.split('\n').length;
			if(lineCount <= 2) // Allow 1-2 lines for very compact JSON
			{
				fmt = 'non_formatted';
				trace('Detected non-formatted chart (single line): $nameForError');
			}
			else
			{
				fmt = 'unknown';
			}
		}
		lastDetectedSourceFormat = fmt;

		// Auto-detect and convert psych_v2 -> psych_v1
		if(fmt.startsWith('psych_v2'))
		{
			trace('Converting chart $nameForError from psych_v2 -> psych_v1 format...');
			try
			{
				songJson = downgradeFromV2(songJson);
				songJson.format = 'psych_v1';
				return songJson;
			}
			catch (error:Dynamic)
			{
				trace('Invalid psych_v2 chart $nameForError: $error');
				return null;
			}
		}

		try
		{
			if (songJson.events != null && !Std.isOfType(songJson.events, Array))
				throw 'Expected an array of events';
			if (fmt == 'non_formatted' || (convertTo == 'psych_v1' && !fmt.startsWith('psych_v1')))
			{
				songJson.format = fmt == 'non_formatted' ? 'psych_v1' : 'psych_v1_convert';
				convert(songJson);
			}
			// Include legacy negative-lane events before validating all groups.
			if (songJson.notes == null) songJson.notes = [];
			songJson.events = serein.chart.ChartEvents.normalize(songJson.events);
		}
		catch (error:Dynamic)
		{
			trace('Invalid chart $nameForError: $error');
			return null;
		}
		return songJson;
	}

	/** Check the incoming chart before the editor replaces its live song,
	 * tears down its notes or changes the save destination. Event-only files
	 * intentionally use parseJSON without this editor-specific check. */
	public static function editorError(song:SwagSong):String
	{
		if (song == null || !Std.isOfType(song.song, String) || song.song.trim().length == 0)
			return 'Missing song name or invalid chart data';
		if (!Std.isOfType(song.notes, Array)) return 'Missing chart sections';
		if (!SongTiming.validBpm(song.bpm)) return 'Invalid song BPM';
		for (index => section in song.notes)
		{
			var label = 'Section ' + (index + 1);
			if (section == null || !Std.isOfType(section.sectionNotes, Array)) return label + ' has no notes array';
			if (section.changeBPM == true && !SongTiming.validBpm(section.bpm)) return label + ' has invalid BPM';
			for (i => note in section.sectionNotes)
			{
				if (!Std.isOfType(note, Array) || note.length < 2 || !serein.chart.ChartEvents.validTime(note[0])
					|| !serein.chart.ChartEvents.validTime(note[1]) || note[1] < 0 || note[1] != Std.int(note[1])
					|| (note[2] != null && !serein.chart.ChartEvents.validTime(note[2])))
					return label + ', invalid note ' + (i + 1);
			}
		}
		try { SongTiming.build(song.bpm, song.notes, song.events); }
		catch (error:Dynamic) { return Std.string(error); }
		return null;
	}

	/**
	 * Saves a SwagSong to disk as psych_v1 JSON
	 */
	private static function saveChart(song:SwagSong, filePath:String):Void
	{
		#if MODS_ALLOWED
		try
		{
			var jsonStr:String = haxe.Json.stringify(song);
			// Pretty-print the JSON
			var obj:Dynamic = haxe.Json.parse(jsonStr);
			var prettyJson:String = formatJson(obj, 0);
			
			sys.io.File.saveContent(filePath, prettyJson);
			trace('Chart saved: $filePath');
		}
		catch (e:Dynamic)
		{
			trace('Error saving chart: $e');
		}
		#end
	}

	/**
	 * Format JSON object as pretty-printed string
	 */
	private static function formatJson(obj:Dynamic, indent:Int = 0):String
	{
		var indentStr:String = '';
		for (i in 0...indent) indentStr += '\t';
		var nextIndentStr:String = '';
		for (i in 0...indent + 1) nextIndentStr += '\t';

		if (obj == null)
			return 'null';
		
		var type = Type.typeof(obj);

		switch (type)
		{
			case TInt | TFloat | TBool:
				return Std.string(obj);
		
			case TClass(String):
				return haxe.Json.stringify(Std.string(obj));
		
			case TObject:
				var fields:Array<String> = Reflect.fields(obj);
				if (fields.length == 0)
					return '{}';

				var result:String = '{\n';
				for (i in 0...fields.length)
				{
					var field:String = fields[i];
					var value:Dynamic = Reflect.field(obj, field);
					result += nextIndentStr + '"' + field + '": ' + formatJson(value, indent + 1);
					if (i < fields.length - 1)
						result += ',';
					result += '\n';
				}
				result += indentStr + '}';
				return result;
			
			default:
		}
		
		if (Std.isOfType(obj, Array))
		{
			var arr:Array<Dynamic> = cast obj;
			if (arr.length == 0)
				return '[]';
			
			var result:String = '[\n';
			for (i in 0...arr.length)
			{
				result += nextIndentStr + formatJson(arr[i], indent + 1);
				if (i < arr.length - 1)
					result += ',';
				result += '\n';
			}
			result += indentStr + ']';
			return result;
		}
		
		if (type == TObject)
		{
			var fields:Array<String> = Reflect.fields(obj);
			if (fields.length == 0)
				return '{}';
			
			var result:String = '{\n';
			for (i in 0...fields.length)
			{
				var field:String = fields[i];
				var value:Dynamic = Reflect.field(obj, field);
				result += nextIndentStr + '"' + field + '": ' + formatJson(value, indent + 1);
				if (i < fields.length - 1)
					result += ',';
				result += '\n';
			}
			result += indentStr + '}';
			return result;
		}
		
		return haxe.Json.stringify(obj);
	}

	/**
	 * Converts a psych_v2 JSON object back to a runtime SwagSong with sections.
	 * Called automatically by parseJSON when it detects format = "psych_v2".
	 */
	private static function downgradeFromV2(v2:Dynamic):SwagSong
	{
		var baseBpm = SongTiming.requireBpm(v2.bpm == null ? 100.0 : v2.bpm);
		var rawChanges:Array<Dynamic> = v2.bpmChanges == null ? [] : cast v2.bpmChanges;
		var flatNotes:Array<Dynamic> = v2.notes == null ? [] : cast v2.notes;
		var flatEvents:Array<Dynamic> = v2.events == null ? [] : cast v2.events;
		var entries:Array<Dynamic> = [];
		var lastTime:Float = 0;
		function event(time:Float, name:String, value1:String, value2:String):Void
		{
			entries.push({time:time, name:name, value1:value1, value2:value2, order:entries.length});
			lastTime = Math.max(lastTime, time);
		}
		// Preserve authored times as events; four-beat sections are only an index
		// for notes and camera defaults, not a quantizer for tempo or focus changes.
		for (change in rawChanges)
			event(SongTiming.requireTime(change.time), 'Change BPM', Std.string(SongTiming.requireBpm(change.bpm)), '');
		for (entry in flatEvents)
		{
			if (entry == null || !Std.isOfType(entry.name, String)) throw 'Invalid psych_v2 event name';
			var time = SongTiming.requireTime(entry.t);
			var value:Dynamic = entry.v;
			if (entry.name == 'Camera Focus')
			{
				var target = ChartCameraFocus.normalize(value == null ? null : value.target);
				if (target == null) throw 'Camera Focus needs a player, opponent or girlfriend target';
				event(time, entry.name, target, '');
			}
			else
			{
				var pair = value != null && Reflect.isObject(value) &&
					(Reflect.hasField(value, 'val1') || Reflect.hasField(value, 'val2'));
				event(time, entry.name, serein.chart.ChartEvents.text(pair ? value.val1 : value),
					pair ? serein.chart.ChartEvents.text(value.val2) : '');
			}
		}
		entries.sort(function(a, b) return a.time < b.time ? -1 : a.time > b.time ? 1 : a.order - b.order);
		var builtEvents:Array<Dynamic> = [];
		for (entry in entries)
		{
			if (builtEvents.length == 0 || builtEvents[builtEvents.length - 1][0] != entry.time)
				builtEvents.push([entry.time, []]);
			var group:Array<Dynamic> = builtEvents[builtEvents.length - 1][1];
			group.push([entry.name, entry.value1, entry.value2]);
		}
		var timing = SongTiming.build(baseBpm, [], builtEvents);
		for (note in flatNotes)
		{
			var time = SongTiming.requireTime(note.t);
			var length = note.l == null ? 0.0 : SongTiming.requireTime(note.l);
			lastTime = Math.max(lastTime, time + Math.max(0, length));
		}
		var lastStep = SongTiming.stepAt(timing, lastTime, baseBpm);
		if (!Math.isFinite(lastStep) || lastStep > 16000000) throw 'Chart contains too many four-beat sections';
		var sectionCount = Std.int(Math.floor(Math.max(0, lastStep) / 16)) + 1;
		var sections:Array<SwagSection> = [];
		var cameras = entries.filter(function(entry) return entry.name == 'Camera Focus');
		var cameraIndex = 0;
		var focus = 'opponent';
		var mustHit = false;
		for (index in 0...sectionCount)
		{
			var time = SongTiming.timeAtStep(timing, index * 16.0, baseBpm);
			while (cameraIndex < cameras.length && cameras[cameraIndex].time <= time)
			{
				focus = cameras[cameraIndex++].value1;
				if (focus != 'girlfriend') mustHit = focus == 'player';
			}
			sections.push({sectionNotes:[], sectionBeats:4.0, mustHitSection:mustHit, gfSection:focus == 'girlfriend'});
		}
		for (note in flatNotes)
		{
			var index = Std.int(Math.floor(SongTiming.stepAt(timing, note.t, baseBpm) / 16));
			if (index < 0) index = 0;
			var value:Array<Dynamic> = [note.t, note.d, note.l != null ? note.l : 0.0];
			if (note.type != null && Std.string(note.type).length > 0) value.push(Std.string(note.type));
			sections[index].sectionNotes.push(value);
		}

		var chars:Dynamic = v2.characters != null ? v2.characters : {};
		var song:SwagSong = {
			song:        v2.song,
			notes:       sections,
			events:      builtEvents,
			bpm:         baseBpm,
			needsVoices: v2.needsVoices != null  ? v2.needsVoices : true,
			audioMode: v2.audioMode,
			sereinVocalOffsets: v2.sereinVocalOffsets,
			speed:       v2.speed != null        ? v2.speed       : 1.0,
			offset:      v2.offset != null       ? v2.offset      : 0.0,
			player1:     chars.player   != null  ? chars.player    : 'bf',
			player2:     chars.opponent != null  ? chars.opponent  : 'dad',
			gfVersion:   chars.girlfriend != null ? chars.girlfriend : 'gf',
			stage:       v2.stage != null        ? v2.stage       : 'stage',
			format:      'psych_v1'
		};

		if (v2.arrowSkin  != null) song.arrowSkin  = v2.arrowSkin;
		if (v2.splashSkin != null) song.splashSkin = v2.splashSkin;
		if (v2.disableNoteRGB == true) song.disableNoteRGB = true;
		if (v2.gameOverChar  != null) song.gameOverChar  = v2.gameOverChar;
		if (v2.gameOverSound != null) song.gameOverSound = v2.gameOverSound;
		if (v2.gameOverLoop  != null) song.gameOverLoop  = v2.gameOverLoop;
		if (v2.gameOverEnd   != null) song.gameOverEnd   = v2.gameOverEnd;
		if (v2.useModcharts  == true) song.useModcharts  = true;

		return song;
	}
}

