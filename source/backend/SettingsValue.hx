package backend;

/** Shared value operations for the quick settings dashboard. No display dependency. */
class SettingsValue
{
    public static function number(current:Float, direction:Int, step:Float,
        minimum:Float, maximum:Float, integer:Bool):Dynamic
    {
        if (!Math.isFinite(current)) current = minimum;
        var next = Math.max(minimum, Math.min(maximum, current + direction * step));
        if (integer) return Std.int(Math.round(next));
        return Math.round(next * 10000) / 10000;
    }

    public static function choice(current:String, direction:Int, values:Array<String>):String
    {
        if (values == null || values.length == 0) return current;
        var index = values.indexOf(current);
        if (index < 0) return values[0];
        index = ((index + direction) % values.length + values.length) % values.length;
        return values[index];
    }
}
