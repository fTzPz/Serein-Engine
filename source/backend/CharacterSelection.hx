package backend;

/** Only characters resolvable by the active Psych mod can be selected. */
class CharacterSelection
{
	public static function available(id:String):Bool
	{
		if(id == null || id.length == 0 || id.contains('/') || id.contains('\\') || id.contains('..')) return false;
		var path = Paths.getPath('characters/$id.json', TEXT);
		if(!FileSystem.exists(path)) return false;
		try
		{
			var json:Dynamic = tjson.TJSON.parse(File.getContent(path));
			return json != null && (json.image is String) && json.image.length > 0
				&& (json.animations is Array) && json.animations.length > 0;
		}
		catch(error:Dynamic) return false;
	}

	public static function choices():Array<String>
	{
		var result = ['auto', 'bf'];
		for(id in ['pico-playable', 'pico-player', 'pico'])
			if(available(id)) { result.push(id); break; }
		#if MODS_ALLOWED
		var extras:Array<String> = [];
		for(directory in Mods.directoriesWithFile(Paths.getSharedPath(), 'characters/'))
		{
			if(!directory.startsWith('mods/') || !FileSystem.isDirectory(directory)) continue;
			for(file in FileSystem.readDirectory(directory))
			{
				if(!file.endsWith('.json')) continue;
				var id = file.substr(0, file.length - 5);
				if(!result.contains(id) && !extras.contains(id) && !id.toLowerCase().contains('dead') && available(id)) extras.push(id);
			}
		}
		extras.sort(function(a, b) return Reflect.compare(a.toLowerCase(), b.toLowerCase()));
		result = result.concat(extras);
		#end
		return result;
	}

	public static function label(id:String):String
	{
		return switch(id)
		{
			case 'auto': 'AUTO / CHART';
			case 'bf': 'BOYFRIEND';
			case 'pico-playable', 'pico-player', 'pico': 'PICO';
			default: id.toUpperCase();
		};
	}

	public static function resolve(chartPlayer:String, story:Bool, codename:Bool):String
	{
		var selected = ClientPrefs.data.selectedPlayer;
		if(story || codename || selected == 'auto' || !available(selected)) return chartPlayer;
		return selected;
	}
}
