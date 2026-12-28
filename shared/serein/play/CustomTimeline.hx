package serein.play;

import serein.converter.VSliceEventPayload;

typedef CustomFrame = {
	var name:String;
	var eventData:Dynamic;
	var startMs:Float;
	var durationMs:Float;
	var elapsedMs:Float;
	var progress:Float;
	var eased:Float;
	var isFirst:Bool;
	var isLast:Bool;
	var isReplay:Bool;
}

private typedef RunningCue = {
	var data:Dynamic;
	var start:Float;
	var duration:Float;
	var ease:String;
	var previous:Null<Float>;
}

/** Runs in song milliseconds. A lagged frame still delivers the final sample exactly once. */
class CustomTimeline {
	final active:Array<RunningCue> = [];
	final easing:(String,Float)->Float;
	final notify:CustomFrame->Void;

	public function new(easing:(String,Float)->Float, notify:CustomFrame->Void) {
		this.easing = easing;
		this.notify = notify;
	}

	public function clear():Void active.resize(0);

	public function start(data:Dynamic, time:Float, duration:Float, ease:String):Void {
		if (VSliceEventPayload.customName(data)==null || !Math.isFinite(time) || !Math.isFinite(duration)) return;
		active.push({data:data,start:time,duration:Math.max(0,duration),ease:ease,previous:null});
	}

	public function advance(now:Float, replay:Bool = false):Void {
		if (active.length == 0 || !Math.isFinite(now)) return;
		// Callbacks can append a cue or tear down the state. New entries wait for the next sample.
		for (cue in active.copy()) {
			if (active.indexOf(cue)<0 || now<cue.start || cue.previous==now) continue;
			var p = VSliceEventPayload.fraction(now,cue.start,cue.duration);
			var first = cue.previous == null;
			cue.previous = now;
			if (p>=1) active.remove(cue);
			notify({name:cue.data.name,eventData:{e:'CustomEvent',t:cue.start,v:cue.data,value:cue.data,eventKind:'CustomEvent'},
				startMs:cue.start,durationMs:cue.duration,elapsedMs:now-cue.start,progress:p,
				eased:p>=1 ? 1 : easing(cue.ease,p),isFirst:first,isLast:p>=1,isReplay:replay});
		}
	}
}
