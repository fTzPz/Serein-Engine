package backend;

/** Read optional offsets without replacing any finite, authored component. */
class CoordinatePair
{
	public static function read(value:Dynamic, defaultX:Float = 0, defaultY:Float = 0):Array<Float>
	{
		var result = [defaultX, defaultY];
		if(!Std.isOfType(value, Array)) return result;
		var values:Array<Dynamic> = cast value;
		for(i in 0...2)
		{
			if(i >= values.length) continue;
			var item:Dynamic = values[i];
			if(Std.isOfType(item, Int) || Std.isOfType(item, Float))
			{
				var number:Float = item;
				if(Math.isFinite(number)) result[i] = number;
			}
		}
		return result;
	}
}
