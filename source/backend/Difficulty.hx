package backend;

class Difficulty
{
	public static final defaultList:Array<String> = [
		'Easy',
		'Normal',
		'Hard'
	];
	private static final defaultDifficulty:String = 'Normal'; //The chart that has no postfix and starting difficulty on Freeplay/Story Mode

	public static var list:Array<String> = [];

	inline public static function getFilePath(num:Null<Int> = null)
	{
		if(num == null) num = PlayState.storyDifficulty;

		var filePostfix:String = list[num];
		if(filePostfix != null && Paths.formatToSongPath(filePostfix) != Paths.formatToSongPath(defaultDifficulty))
			filePostfix = '-' + filePostfix;
		else
			filePostfix = '';
		return Paths.formatToSongPath(filePostfix);
	}

	public static function loadFromWeek(week:WeekData = null, ?song:String)
	{
		// Every selection starts with its own list, even if a malformed/empty
		// declaration follows a week with custom difficulties.
		resetList();
		if(week == null) week = WeekData.getCurrentWeek();
		if(week == null) return;

		var diffStr:String = week.difficulties;
		if(diffStr != null && diffStr.length > 0)
		{
			var diffs:Array<String> = [];
			var keys:Array<String> = [];
			for(entry in diffStr.split(','))
			{
				var name = entry.trim();
				var key = Paths.formatToSongPath(name);
				if(name.length > 0 && key.length > 0 && !keys.contains(key))
				{
					diffs.push(name);
					keys.push(key);
				}
			}
			if(diffs.length > 0) list = diffs;
		}
		// A story difficulty must exist for every song; Freeplay checks its selection.
		// Mod weeks retain their own declared difficulty and path conventions.
		if(week.folder == null || week.folder.length == 0)
		{
			var names:Array<String> = song != null ? [Paths.formatToSongPath(song)] :
				[for(entry in week.songs) Paths.formatToSongPath(entry[0])];
			list = PSliceSongPaths.available(names, list, Song.chartExists);
		}
	}

	inline public static function resetList()
	{
		list = defaultList.copy();
	}

	inline public static function copyFrom(diffs:Array<String>)
	{
		list = diffs.copy();
	}

	inline public static function getString(?num:Null<Int> = null, ?canTranslate:Bool = true):String
	{
		var diffName:String = list[num == null ? PlayState.storyDifficulty : num];
		if(diffName == null) diffName = defaultDifficulty;
		return canTranslate ? Language.getPhrase('difficulty_$diffName', diffName) : diffName;
	}

	inline public static function getDefault():String
	{
		return defaultDifficulty;
	}
}
