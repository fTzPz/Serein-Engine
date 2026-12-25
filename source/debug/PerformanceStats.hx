package debug;

/** Rolling frame durations and GC memory; frame duration is not input latency. */
class PerformanceStats
{
	public var frames(default,null):Array<Float> = [];
	private var cursor:Int = 0;
	private var totalMs:Float = 0;
	public var stutters(default,null):Int = 0;
	public var memory(default,null):Float = 0;
	public var memoryPeak(default,null):Float = 0;
	public function new() {}
	public function recordFrame(ms:Float):Void
	{
		if(!Math.isFinite(ms) || ms <= 0) return;
		if(frames.length < 240) { frames.push(ms); totalMs += ms; }
		else { totalMs += ms - frames[cursor]; frames[cursor] = ms; cursor = (cursor + 1) % 240; }
		if(ms > 50) stutters++;
	}
	public function recordMemory(bytes:Float):Void
	{
		if(!Math.isFinite(bytes) || bytes < 0) return;
		memory = bytes; memoryPeak = Math.max(memoryPeak, bytes);
	}
	public function averageMs():Float
	{
		if(frames.length == 0) return 0;
		return totalMs / frames.length;
	}
	public function maxMs():Float
	{
		var max:Float = 0; for(ms in frames) max = Math.max(max, ms); return max;
	}
	public function lowFps():Int
	{
		if(frames.length == 0) return 0;
		// A 240-frame window needs at most three slowest samples.
		var first:Float = 0, second:Float = 0, third:Float = 0;
		for (ms in frames) {
			if (ms >= first) { third = second; second = first; first = ms; }
			else if (ms >= second) { third = second; second = ms; }
			else if (ms > third) third = ms;
		}
		var count = Std.int(Math.ceil(frames.length * 0.01));
		var sum = first + (count >= 2 ? second : 0) + (count >= 3 ? third : 0);
		return Std.int(1000 / (sum / count));
	}
	public static inline function rounded(value:Float):Float return Math.round(value*10)/10;
}
