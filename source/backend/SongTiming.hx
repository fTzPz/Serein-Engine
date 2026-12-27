package backend;

import backend.Song.SwagSection;

typedef TimingPoint =
{
	var stepTime:Float;
	var songTime:Float;
	var bpm:Float;
	var stepCrochet:Float;
}

private typedef TimedTempo = { var time:Float; var bpm:Float; var order:Int; }
private typedef SectionTempo = { var step:Float; var bpm:Float; }

/** One piecewise tempo map for section BPMs and absolute-time BPM events. */
class SongTiming
{
	public static function validBpm(value:Dynamic):Bool
		return (Std.isOfType(value, Float) || Std.isOfType(value, Int)) && Math.isFinite(value) && value > 0
			&& Math.isFinite(15000 / value) && 15000 / value > 0;

	public static function requireBpm(value:Dynamic):Float
	{
		if (!validBpm(value)) throw 'Chart BPM must be a finite number greater than zero';
		return value;
	}

	public static function requireTime(value:Dynamic):Float
	{
		if ((!Std.isOfType(value, Float) && !Std.isOfType(value, Int)) || !Math.isFinite(value))
			throw 'Chart time must be a finite number';
		return value;
	}

	public static function build(initialBpm:Float, sections:Array<SwagSection>, events:Array<Dynamic>):Array<TimingPoint>
	{
		requireBpm(initialBpm);
		var bySection:Array<SectionTempo> = [];
		var sectionStep:Float = 0;
		if (sections != null) for (section in sections)
		{
			if (section == null) continue;
			if (section.changeBPM == true) bySection.push({step:sectionStep, bpm:requireBpm(section.bpm)});
			var authoredBeats:Null<Float> = section.sectionBeats;
			var beats:Float = authoredBeats == null ? 4 : authoredBeats;
			if (!Math.isFinite(beats) || beats <= 0) throw 'Section length must be a finite number greater than zero';
			sectionStep += beats * 4;
			if (!Math.isFinite(sectionStep)) throw 'Chart section timing overflow';
		}

		var byTime:Array<TimedTempo> = [];
		if (events != null) for (event in events)
		{
			if (event == null || event.length < 2 || event[1] == null) continue;
			var entries:Array<Dynamic> = event[1];
			for (entry in entries)
			{
				if (entry == null || entry.length < 2 || entry[0] != 'Change BPM') continue;
				var value = Std.parseFloat(Std.string(entry[1]));
				// Invalid legacy event values have always been ignored by the runtime.
				if (!validBpm(value)) continue;
				byTime.push({time:requireTime(event[0]), bpm:value, order:byTime.length});
			}
		}
		byTime.sort(function(a, b) return a.time < b.time ? -1 : a.time > b.time ? 1 : a.order - b.order);

		var points:Array<TimingPoint> = [];
		function put(time:Float, step:Float, tempo:Float):Void
		{
			if (!Math.isFinite(time) || !Math.isFinite(step)) throw 'Chart tempo timing overflow';
			var point:TimingPoint = {songTime:time, stepTime:step, bpm:tempo, stepCrochet:15000 / tempo};
			if (points.length > 0 && points[points.length - 1].songTime == time) points[points.length - 1] = point;
			else points.push(point);
		}

		var atTime = 0;
		var tempo = initialBpm;
		var time:Float = byTime.length > 0 && byTime[0].time < 0 ? byTime[0].time : 0;
		var step:Float = 0;
		// Keep pre-roll events too, then anchor musical step zero at time zero.
		while (atTime < byTime.length && byTime[atTime].time < 0)
		{
			var event = byTime[atTime++];
			step += (event.time - time) * tempo / 15000;
			time = event.time;
			tempo = event.bpm;
			put(time, step, tempo);
		}
		var origin = step + (0 - time) * tempo / 15000;
		for (point in points) point.stepTime -= origin;
		time = step = 0;
		put(0, 0, tempo);

		var atSection = 0;
		while (atSection < bySection.length || atTime < byTime.length)
		{
			var sectionTime = atSection < bySection.length
				? time + Math.max(0, bySection[atSection].step - step) * 15000 / tempo : Math.POSITIVE_INFINITY;
			var eventTime = atTime < byTime.length ? byTime[atTime].time : Math.POSITIVE_INFINITY;
			if (sectionTime <= eventTime)
			{
				var change = bySection[atSection++];
				time = sectionTime;
				step = change.step;
				tempo = change.bpm;
			}
			else
			{
				var change = byTime[atTime++];
				step += (change.time - time) * tempo / 15000;
				time = change.time;
				tempo = change.bpm;
			}
			// At a shared boundary the explicit event follows the section change,
			// matching normal section callbacks followed by event dispatch.
			put(time, step, tempo);
		}
		return points;
	}

	public static function atTime(points:Array<TimingPoint>, time:Float, initialBpm:Float):TimingPoint
	{
		var low = 0, high = points.length;
		while (low < high)
		{
			var middle = (low + high) >> 1;
			if (points[middle].songTime <= time) low = middle + 1; else high = middle;
		}
		return low > 0 ? points[low - 1] : beforeFirst(points, initialBpm);
	}

	public static function atStep(points:Array<TimingPoint>, step:Float, initialBpm:Float):TimingPoint
	{
		var low = 0, high = points.length;
		while (low < high)
		{
			var middle = (low + high) >> 1;
			if (points[middle].stepTime <= step) low = middle + 1; else high = middle;
		}
		return low > 0 ? points[low - 1] : beforeFirst(points, initialBpm);
	}

	static function beforeFirst(points:Array<TimingPoint>, initialBpm:Float):TimingPoint
	{
		return {songTime:points.length > 0 ? points[0].songTime : 0,
			stepTime:points.length > 0 ? points[0].stepTime : 0, bpm:initialBpm, stepCrochet:15000 / initialBpm};
	}

	public static function stepAt(points:Array<TimingPoint>, time:Float, initialBpm:Float):Float
	{
		var point = atTime(points, time, initialBpm);
		return point.stepTime + (time - point.songTime) / point.stepCrochet;
	}

	public static function timeAtStep(points:Array<TimingPoint>, step:Float, initialBpm:Float):Float
	{
		var point = atStep(points, step, initialBpm);
		return point.songTime + (step - point.stepTime) * point.stepCrochet;
	}

	/** Preserve the fractional position in a section when its beat count changes.
	 * Both tables end with a boundary after the last section. Beyond the common
	 * range keep the distance from that boundary rather than dropping the tail. */
	public static function remapSectionStep(step:Float, previous:Array<Float>, current:Array<Float>):Float
	{
		var last = Std.int(Math.min(previous.length, current.length)) - 1;
		if (last < 1 || step < previous[0]) return step;
		if (step >= previous[last]) return current[last] + (step - previous[last]);
		var low = 0, high = last;
		while (low + 1 < high)
		{
			var mid = (low + high) >> 1;
			if (previous[mid] <= step) low = mid; else high = mid;
		}
		var span = previous[high] - previous[low];
		if (span <= 0) return step;
		return current[low] + (step - previous[low]) * ((current[high] - current[low]) / span);
	}
}
