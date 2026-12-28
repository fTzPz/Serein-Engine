package states.editors.content;

import backend.Song;
import backend.Difficulty;

import flixel.math.FlxMath;
import flixel.util.FlxSort;

// Chart
typedef VSliceChart =
{
	var scrollSpeed:Dynamic;	// Map<String, Float>
	var events:Array<VSliceEvent>;
	var notes:Dynamic;			// Map<String, Array<VSliceNote>>
	var generatedBy:String;
	var version:String;
}

typedef VSliceNote =
{
	var t:Float;					// Strum time
	var d:Int;						// Note data
	@:optional var l:Null<Float>;	// Sustain Length
	@:optional var k:String;		// Note type
}

typedef VSliceEvent =
{
	var t:Float;	//Strum time
	var e:String;	//Event name
	var v:Dynamic;	//Values
}

// Metadata
typedef VSliceMetadata = 
{
	var songName:String;
	var artist:String;
	var charter:String;
	var playData:VSlicePlayData;

	var timeFormat:String;
	var timeChanges:Array<VSliceTimeChange>;
	var generatedBy:String;
	var version:String;
}

typedef VSlicePlayData =
{
	var difficulties:Array<String>;
	var characters:VSliceCharacters;
	var noteStyle:String;
	var stage:String;
}

typedef VSliceCharacters =
{
	var player:String;
	var girlfriend:String;
	var opponent:String;
}

typedef VSliceTimeChange =
{
	var t:Float;
	var bpm:Float;
}

typedef PsychEventChart = {
	var events:Array<Dynamic>;
	var format:String;
}

// Package
typedef VSlicePackage =
{
	var chart:VSliceChart;
	var metadata:VSliceMetadata;
}

typedef PsychPackage =
{
	var difficulties:Map<String, SwagSong>;
	var events:PsychEventChart;
}

class VSlice
{
	public static final metadataVersion = '2.2.3';
	public static final chartVersion = '2.0.0';
	public static function convertToPsych(chart:VSliceChart, metadata:VSliceMetadata):PsychPackage
	{
		// Isolate playable difficulties before conversion. Auxiliary cue tracks must
		// never become empty selectable charts or override another difficulty.
		var input:Dynamic = Reflect.copy(chart);
		input.notes = {};
		for (diff in metadata.playData.difficulties) {
			if (!~/^[a-zA-Z0-9][a-zA-Z0-9_.-]*$/.match(diff) || diff.indexOf('..') >= 0)
				throw 'Invalid difficulty name';
			var rows = Reflect.field(chart.notes,diff);
			if (Std.isOfType(rows,Array)) Reflect.setField(input.notes,diff,rows);
		}
		var converted = serein.converter.ChartConverter.convert(input,metadata);
		var difficulties:Map<String,SwagSong> = [];
		for (id => song in converted.charts) {
			song.events = [];
			song.generatedBy = backend.EngineInfo.NAME + ' ' + backend.EngineInfo.DISPLAY_VERSION;
			difficulties.set(id,cast song);
		}
		var events = serein.converter.ChartEventCodec.importRows(cast chart.events);
		return {difficulties:difficulties,events:events.length==0 ? null : {events:events,format:'psych_v1'}};
	}

	public static function export(songData:SwagSong, ?difficultyName:String = null):VSlicePackage
	{
		var events:Array<VSliceEvent> = serein.converter.ChartEventCodec.exportRows(songData.events);
		var hasCamera = Lambda.exists(events, event -> event.e=='FocusCamera');
		var notes:Array<VSliceNote> = [];
		var generatedBy:String = '${backend.EngineInfo.NAME} ${backend.EngineInfo.DISPLAY_VERSION} - Chart Editor V-Slice Exporter';
		var timeChanges:Array<VSliceTimeChange> = [];
		
		var time:Float = 0;
		var bpm:Float = songData.bpm;
		timeChanges.push({t: 0, bpm: bpm}); //so there was first bpm issue (if the song has multiplier bpm) 
		var lastMustHit:Bool = false;
		if(songData.notes != null)
		{
			for (section in songData.notes)
			{
				// Add notes
				if(section.sectionNotes != null && section.sectionNotes.length > 0)
				{
					for (note in section.sectionNotes)
					{
						var vsliceNote:VSliceNote = {t: note[0], d: note[1]};
						if(note[2] > 0)
							vsliceNote.l = note[2];
						if(note[3] != null && note[3].length > 0)
							vsliceNote.k = note[3];
						
						notes.push(vsliceNote);
					}
				}

				// Add camera events to act like the "Must hit section" camera focus
				var beat:Float = Conductor.calculateCrochet(bpm);
				if(section.changeBPM)
				{
					bpm = section.bpm;
					beat = Conductor.calculateCrochet(bpm);
					if (time == 0) timeChanges[0].bpm = bpm; else timeChanges.push({t:time,bpm:bpm});
				}

				if(!hasCamera && lastMustHit != section.mustHitSection)
				{
					events.push({t: time, e: 'FocusCamera', v: {char: section.mustHitSection ? 0 : 1}});
					lastMustHit = section.mustHitSection;
				}

				time += beat * section.sectionBeats;
			}
		}
		haxe.ds.ArraySort.sort(events,sortByTime);
		haxe.ds.ArraySort.sort(notes,sortByTime);
		
		//try to find composer despite it not being a value on psych charts
		var composer:String = 'Unknown';
		if(Reflect.hasField(songData, 'artist')) composer = Reflect.field(songData, 'artist');
		else if(Reflect.hasField(songData, 'composer')) composer = Reflect.field(songData, 'composer');
		
		var charter:String = 'Unknown';
		if(Reflect.hasField(songData, 'charter')) charter = Reflect.field(songData, 'charter');

		var diff = Paths.formatToSongPath(difficultyName ?? Difficulty.getString(null,false));
		if (diff == '') diff = Paths.formatToSongPath(Difficulty.getDefault());
		var diffs:Array<String> = [diff];
		var scrollSpeed:Map<String,Float> = [diff => songData.speed];
		var notesMap:Map<String,Array<VSliceNote>> = [diff => notes];

		// Build package
		var chart:VSliceChart = {
			scrollSpeed: scrollSpeed,
			events: events,
			notes: notesMap,
			generatedBy: generatedBy,
			version: chartVersion //idk what "version" does on V-Slice, but it seems to break without it
		};

		var stage:String = songData.stage;
		switch(stage) //Psych and VSlice use different names for some stages
		{
			case 'stage':
				stage = 'mainStage';
			case 'spooky':
				stage = 'spookyMansion';
			case 'philly':
				stage = 'phillyTrain';
			case 'limo':
				stage = 'limoRide';
			case 'mall':
				stage = 'mallXmas';
			case 'tank':
				stage = 'tankmanBattlefield';
		}
		var metadata:VSliceMetadata = {
			songName: songData.song,
			artist: composer,
			charter: charter,
			playData: {
				difficulties: diffs,
				characters: {
					player: songData.player1,
					girlfriend: songData.gfVersion != null ? songData.gfVersion : '', //there is no problem if gf don't exist with it 
					opponent: songData.player2
				},
				noteStyle: !PlayState.isPixelStage ? 'funkin' : 'pixel',
				stage: stage
			},
			timeFormat: 'ms',
			timeChanges: timeChanges,
			generatedBy: generatedBy,
			version: metadataVersion //idk what "version" does on V-Slice, but it seems to break without it
		};
		Reflect.setField(metadata,'offsets',{instrumental:songData.offset});
		return {chart: chart, metadata: metadata};
	}

	static function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.t, Obj2.t);
}
