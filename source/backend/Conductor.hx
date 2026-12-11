package backend;

import backend.Song;
import objects.Note;

typedef BPMChangeEvent = backend.SongTiming.TimingPoint;

class Conductor
{
	public static var bpm(default, set):Float = 100;
	public static var crochet:Float = ((60 / bpm) * 1000); // beats in milliseconds
	public static var stepCrochet:Float = crochet / 4; // steps in milliseconds
	public static var songPosition:Float = 0;
	public static var offset:Float = 0;

	//public static var safeFrames:Int = 10;
	public static var safeZoneOffset:Float = 0; // is calculated in create(), is safeFrames in milliseconds

	public static var bpmChangeMap:Array<BPMChangeEvent> = [];
	static var mapInitialBpm:Float = 100;

	public static function judgeNote(arr:Array<Rating>, diff:Float=0):Rating // die
	{
		var data:Array<Rating> = arr;
		for(i in 0...data.length-1) //skips last window (Shit)
			if (diff <= data[i].hitWindow)
				return data[i];

		return data[data.length - 1];
	}

	public static function getCrotchetAtTime(time:Float){
		var lastChange = getBPMFromSeconds(time);
		return lastChange.stepCrochet*4;
	}

	public static function getBPMFromSeconds(time:Float):BPMChangeEvent {
		return SongTiming.atTime(bpmChangeMap, time, bpmChangeMap.length == 0 ? bpm : mapInitialBpm);
	}

	public static function getBPMFromStep(step:Float):BPMChangeEvent {
		return SongTiming.atStep(bpmChangeMap, step, bpmChangeMap.length == 0 ? bpm : mapInitialBpm);
	}

	public static function beatToSeconds(beat:Float): Float{
		var step = beat * 4;
		var lastChange = getBPMFromStep(step);
		var stepLength:Float = lastChange.stepCrochet;
		return lastChange.songTime + ((step - lastChange.stepTime) * stepLength);
	}

	public static function getStep(time:Float){
		var lastChange = getBPMFromSeconds(time);
		return lastChange.stepTime + (time - lastChange.songTime) / lastChange.stepCrochet;
	}

	public static function getStepRounded(time:Float):Int {
		return Math.floor(getStep(time));
	}

	public static function getBeat(time:Float){
		return getStep(time)/4;
	}

	public static function getBeatRounded(time:Float):Int{
		return Math.floor(getStepRounded(time)/4);
	}

	public static function mapBPMChanges(song:SwagSong, ?externalEvents:Array<Dynamic>):Void
	{
		var events = song.events;
		if (externalEvents != null) events = externalEvents.concat(events == null ? [] : events);
		var next = SongTiming.build(song.bpm, song.notes, events);
		bpmChangeMap = next;
		mapInitialBpm = song.bpm;
	}

	/** Menu music uses its own live BPM after the gameplay timeline is released. */
	public static function clearBPMChanges():Void
	{
		bpmChangeMap = [];
		mapInitialBpm = bpm;
	}

	inline public static function calculateCrochet(bpm:Float){
		return (60/bpm)*1000;
	}

	public static function set_bpm(newBPM:Float):Float {
		if (!SongTiming.validBpm(newBPM)) return bpm;
		bpm = newBPM;
		crochet = calculateCrochet(bpm);
		stepCrochet = crochet / 4;

		return bpm = newBPM;
	}
}
