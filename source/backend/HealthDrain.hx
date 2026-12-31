package backend;

/** Per-song opponent damage. Time is chart time, independent of FPS and playback speed. */
class HealthDrain
{
	public static inline var MIN_FLOOR:Float = 0.01;
	public static inline var MAX_FLOOR:Float = 0.50;
	public static inline var MAX_STRENGTH:Float = 3.0;

	var chords:Map<Int, Float> = [];

	public function new() {}

	public function reset():Void
	{
		chords.clear();
	}

	public static function setting(value:Dynamic, fallback:Float, min:Float, max:Float):Float
	{
		if ((!Std.isOfType(value, Float) && !Std.isOfType(value, Int)) || !Math.isFinite(value))
			return Math.max(min, Math.min(max, fallback));
		return Math.max(min, Math.min(max, value));
	}

	// Floor is expressed in PlayState health units (full bar = 2). Keep script overrides.
	public function apply(health:Float, floor:Float, hit:Float, loss:Float, strength:Float,
		time:Float, singleChord:Bool):Float
	{
		if (!Math.isFinite(health) || !Math.isFinite(time) || !Math.isFinite(hit) || hit <= 0
			|| !Math.isFinite(loss) || loss <= 0 || !Math.isFinite(strength) || strength <= 0)
			return health;

		var limit = Math.isFinite(floor) && floor > 0 ? Math.max(0.00001, floor) : 0.2;
		var damage = hit * loss * Math.min(strength, MAX_STRENGTH);
		if (!Math.isFinite(damage)) return health;
		if (singleChord)
		{
			// Only the strongest note in the same chart millisecond counts, even out of order.
			var key = Math.round(time);
			var previous = chords.get(key);
			if (previous != null && previous >= damage) return health;
			chords.set(key, damage);
			if (previous != null) damage -= previous;
		}
		return health <= limit ? health : Math.max(limit, health - damage);
	}
}
