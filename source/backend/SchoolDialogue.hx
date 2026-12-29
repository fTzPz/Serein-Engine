package backend;

import openfl.utils.AssetType;
import serein.play.PackDialogue;
import states.PlayState;

/** Keep the mix folder for asset lookups, and the original scene for portraits and transitions. */
class SchoolDialogue
{
	public static function scene(folder:String):String
	{
		for (id in ['senpai','roses','thorns'])
			if (folder == id || folder == id + '-erect' || folder == id + '-(pico-mix)') return id;
		return folder;
	}

	public static function lines(folder:String):Array<String>
	{
		if (NativeSong.active(PlayState.SONG)) return NativeSong.schoolDialogue();
		var stem = folder + '/' + folder + 'Dialogue';
		var safe = !ClientPrefs.data.cursing && scene(folder) == 'roses';
		var locale = ClientPrefs.data.language;
		var keys = [stem];
		if (locale != null && ~/^[a-zA-Z0-9_-]+$/.match(locale)) keys.unshift(stem + '_' + locale);
		for (key in keys)
		{
			var base = safe ? key + '_safe' : key;
			for (plain in [true, false])
			{
				var file = plain ? Paths.txt(base) : Paths.json(base);
				if (!AssetLoader.exists(file, AssetType.TEXT)) continue;
				try
				{
					var pages = plain ? CoolUtil.coolTextFile(file)
						: PackDialogue.read(haxe.Json.parse(Paths.stripBOM(AssetLoader.loadText(file))));
					if (pages != null && pages.length > 0) return pages;
				}
				catch (error:Dynamic) trace('[Dialogue] ' + file + ' / ' + error);
			}
		}
		return [];
	}
}
