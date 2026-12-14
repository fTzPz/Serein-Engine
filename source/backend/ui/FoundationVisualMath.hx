package backend.ui;

/** Display-only calculations shared by the HUD and menu. No rendering dependency. */
class FoundationVisualMath
{
    static function clamp(value:Float, low:Float, high:Float):Float
        return Math.max(low, Math.min(high, value));

    public static function percent(value:Float, min:Float, max:Float):Null<Float>
    {
        if (!Math.isFinite(value) || !Math.isFinite(min) || !Math.isFinite(max) || max <= min) return null;
        return clamp((value - min) / (max - min) * 100, 0, 100);
    }

    public static function smooth(current:Float, target:Float, elapsed:Float):Float
    {
        if (!Math.isFinite(elapsed) || elapsed <= 0) return current;
        return target + (current - target) * Math.pow(0.9, elapsed * 60);
    }

    public static function dividedPercent(value:Float, divisions:Int):Float
    {
        if (divisions <= 0) divisions = 100;
        return Math.floor(clamp(value, 0, 100) / 100 * divisions + 0.0000001) * 100 / divisions;
    }

    public static inline var BAND_COUNT:Int = 6;
    public static inline var BAND_DELAY:Float = 0.025;
    public static inline var BAND_DURATION:Float = 0.26;

    public static function wipeOffset(index:Int, elapsed:Float, width:Float):Float
    {
        var progress = clamp((elapsed - index * BAND_DELAY) / BAND_DURATION, 0, 1);
        return (index % 2 == 0 ? -1 : 1) * width * Math.pow(1 - progress, 3);
    }

    public static inline function wipeDuration():Float
        return (BAND_COUNT - 1) * BAND_DELAY + BAND_DURATION;

    public static function wipeComplete(elapsed:Float):Bool
        return elapsed >= wipeDuration();

    // A covering wipe ends fully opaque. Its matching reveal starts at
    // exactly that frame and plays the geometry in reverse.
    public static function menuBandOffset(index:Int, elapsed:Float, size:Float, reveal:Bool):Float
        return wipeOffset(index, reveal ? Math.max(0, wipeDuration() - elapsed) : elapsed, size);
}
