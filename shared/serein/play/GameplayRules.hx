package serein.play;

/** Timing and scoring for head notes. Constants checked against the public
 * playtest 04e3778 (Scoring.hx, Constants.hx) and Psych 0.6.3 / 0.7.3 / Continued 1.0.6.
 * The fifth Serein rating slot (index zero, Flawless) stays available to scripts. */
class GameplayRules {
	public static inline var SLICE = "V-Slice";
	public static inline var LEGACY = "Psych Legacy";
	public static inline var MODERN = "Psych Modern";
	public static inline var NATIVE = "Serein Native";
	public static final choices = ["Auto", SLICE, LEGACY, MODERN, NATIVE];

	public static function select(request:String, pack:Dynamic, nativeMix:Bool, codename:Bool):String {
		if (choices.indexOf(request)>0) return request;
		if (nativeMix) return SLICE;
		if (codename || pack == null) return NATIVE;
		var explicit = Reflect.field(pack,'sereinProfile');
		if (choices.indexOf(explicit)>0) return explicit;
		var version = Reflect.field(pack,'psychEngineVersion');
		return switch(version) {
			case '0.6.3': LEGACY;
			case '0.7.3','1.0.6': MODERN;
			default: NATIVE;
		}
	}

	public static function points(errorMs:Float):Int {
		var d = Math.abs(errorMs);
		if (!Math.isFinite(d) || d > 160) return -100;
		if (d < 5) return 500;
		return Std.int(9 + 500 * (1 - 1 / (1 + Math.exp(0.080 * (54.99 - d)))));
	}

	public static function tier(errorMs:Float, sick:Float = 45, good:Float = 90, bad:Float = 135):Int {
		var d = Math.abs(errorMs);
		if (!Math.isFinite(d) || d > 160) return -1;
		return d <= sick ? 1 : d <= good ? 2 : d <= bad ? 3 : 4;
	}

	public static function health(index:Int):Float return switch(index) {
		case 1: 0.03; case 2: 0.015; case 3: 0; case 4: -0.02; default: -0.08;
	}

	public static function weight(profile:String, index:Int):Float return switch(index) {
		case 1: 1;
		case 2: profile == LEGACY ? 0.7 : 0.67;
		case 3: profile == LEGACY ? 0.4 : 0.34;
		default: 0;
	}

	public static function completion(sick:Int, good:Int, missed:Int, count:Int):Float
		return count <= 0 ? 0 : Math.min(1,Math.max(0,(sick+good-missed)/count));

	public static function rank(sick:Int, good:Int, missed:Int, count:Int):String {
		if (count <= 0) return '?';
		if (sick == count) return 'PERFECT GOLD';
		var value = completion(sick,good,missed,count);
		return value == 1 ? 'PERFECT' : value >= 0.90 ? 'EXCELLENT' : value >= 0.80 ? 'GREAT' : value >= 0.60 ? 'GOOD' : 'SHIT';
	}
}

/** Credit wall-clock time once per held lane, including the fractional last frame.
 * Chart time determines the remaining drop penalty. Seeking discards active holds. */
class HoldScoring {
	var active:Array<{lane:Int,at:Float,end:Float}> = [];
	public var remainder:Float = 0;
	public var health:Float = 0;
	public var breaks:Int = 0;
	public function new() {}
	public function start(lane:Int, now:Float, end:Float):Void {
		if (end > now) active.push({lane:lane,at:now,end:end});
	}
	public function clear():Void active.resize(0);
	public function holding():Bool return active.length > 0;
	public function advance(now:Float, held:Array<Bool>, rate:Float):Int {
		health = 0;
		breaks = 0;
		if (!Math.isFinite(now) || !Math.isFinite(rate) || rate <= 0) return 0;
		var i = active.length;
		while (i > 0) {
			var h = active[--i];
			if (now < h.at) continue;
			if (!held[h.lane]) {
				var remaining = h.end - now;
				if (remaining > 160) { remainder -= remaining * 0.125; breaks++; }
				active.splice(i,1);
				continue;
			}
			var ms = (Math.min(now,h.end) - h.at) / rate;
			remainder += ms * 0.25;
			health += ms * 0.00012;
			h.at = now;
			if (now >= h.end) active.splice(i,1);
		}
		var points = Std.int(remainder);
		remainder -= points;
		return points;
	}
}
