package mobile.input;

typedef ShortTap = {var lane:Int;var time:Float;}

/** Only replays touches that both began and ended between two Flixel samples.
 * Long touches and swipes belong exclusively to the ordinary hitbox tracker. */
class QuickTapQueue {
	var pending:Map<Int,ShortTap> = [];
	var completed:Array<ShortTap> = [];
	public var droppedOverflow(default, null):Int = 0;
	public var droppedExpired(default, null):Int = 0;
	public function new() {}
	public function begin(id:Int, lane:Int, seconds:Float):Void {
		if (lane >= 0 && lane < 4 && Math.isFinite(seconds)) {
			if (!pending.exists(id)) pending.set(id,{lane:lane,time:seconds});
		}
		else pending.remove(id);
	}
	public function end(id:Int):Void {
		var tap = pending.get(id);
		pending.remove(id);
		if (tap != null) {
			if (completed.length < 64) completed.push(tap);
			else droppedOverflow++;
		}
	}
	public function clear():Void {
		pending.clear();
		completed.resize(0);
	}
	public function flush(now:Float, dispatch:(Int,Float)->Void):Void {
		// Once a frame has sampled a down event, the normal touch handler owns it.
		pending.clear();
		if (!Math.isFinite(now) || dispatch == null) {
			completed.resize(0);
			return;
		}
		if (completed.length == 0) return;
		var batch = completed;
		completed = [];
		haxe.ds.ArraySort.sort(batch,(a,b) -> Reflect.compare(a.time,b.time));
		for (press in batch) {
			var age = now-press.time;
			if (age >= 0 && age <= 0.16) dispatch(press.lane,age*1000);
			else droppedExpired++;
		}
	}
}
