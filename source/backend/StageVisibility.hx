package backend;

/** Visibility bits used by stage JSON and the stage editor. */
class StageVisibility
{
	public static function allows(filters:Int, storyMode:Bool, lowQuality:Bool):Bool
	{
		// Neither mode bit means both modes. Selecting both also means both.
		var modes = filters & 12;
		if(modes != 0 && (modes & (storyMode ? 4 : 8)) == 0) return false;
		return (filters & (lowQuality ? 1 : 2)) != 0;
	}
}
