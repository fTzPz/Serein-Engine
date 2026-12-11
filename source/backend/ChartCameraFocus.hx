package backend;

/** Character targets used by the psych_v2 Camera Focus event. */
class ChartCameraFocus
{
	public static function normalize(value:Dynamic):String
	{
		if (!Std.isOfType(value, String)) return null;
		return switch (StringTools.trim(cast value).toLowerCase())
		{
			case 'player', 'boyfriend', 'bf': 'player';
			case 'opponent', 'dad': 'opponent';
			case 'girlfriend', 'gf': 'girlfriend';
			default: null;
		};
	}
}
