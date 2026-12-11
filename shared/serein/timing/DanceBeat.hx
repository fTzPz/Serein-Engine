package serein.timing;

/** A positive whole beat interval. Zero leaves animation to the original runtime. */
class DanceBeat {
    public static function interval(value:Dynamic):Int {
        if (!Std.isOfType(value, Int) && !Std.isOfType(value, Float)) return 0;
        var n:Float = value;
        return Math.isFinite(n) && n >= 1 && n <= 2147483647 && n == Math.floor(n) ? Std.int(n) : 0;
    }

    public static function clip(beat:Int, every:Int, alternate:Bool, first:String):Null<String> {
        if (beat < 0 || every <= 0 || beat % every != 0) return null;
        if (alternate) return Std.int(beat / every) % 2 == 0 ? 'danceLeft' : 'danceRight';
        return first;
    }
}
