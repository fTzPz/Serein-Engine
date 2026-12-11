package debug;

/** Rolling frame durations and GC memory; frame duration is not input latency. */
class PerformanceStats
{
	public var frames(default,null):Array<Float> = [];
	public var stutters(default,null):Int = 0;
	public var memory(default,null):Float = 0;
	public var memoryPeak(default,null):Float = 0;
	public function new() {}
	public function recordFrame(ms:Float):Void
	{
		if(!Math.isFinite(ms) || ms <= 0) return;
		frames.push(ms); if(frames.length > 240) frames.shift();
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
		var sum:Float = 0; for(ms in frames) sum += ms; return sum / frames.length;
	}
	public function maxMs():Float
	{
		var max:Float = 0; for(ms in frames) max = Math.max(max, ms); return max;
	}
	public function lowFps():Int
	{
		if(frames.length == 0) return 0;
		var sorted=frames.copy(); sorted.sort(function(a,b) return a>b ? -1 : a<b ? 1 : 0);
		var count=Std.int(Math.ceil(sorted.length*0.01)); var sum:Float=0;
		for(i in 0...count) sum+=sorted[i]; return Std.int(1000/(sum/count));
	}
	public static inline function rounded(value:Float):Float return Math.round(value*10)/10;
}
