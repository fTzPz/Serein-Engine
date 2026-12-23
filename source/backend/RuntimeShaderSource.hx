package backend;

/** Resolve both stages of a runtime shader using the same mod precedence as assets. */
class RuntimeShaderSource
{
	public static function load(name:String):Array<String>
	{
		if(name == null || StringTools.trim(name).length == 0) return null;
		name = StringTools.replace(name, '\\\\', '/');
		for(part in name.split('/')) if(part == '' || part == '.' || part == '..') return null;
		if(name.indexOf(':') >= 0) return null;
		if(backend.codename.CodenameCompat.active)
		{
			var fragment = AssetLoader.loadText(backend.codename.CodenameCompat.assetPath('shaders/$name.frag'));
			var vertex = AssetLoader.loadText(backend.codename.CodenameCompat.assetPath('shaders/$name.vert'));
			return fragment == null && vertex == null ? null : [fragment, vertex];
		}

		var folders:Array<String> = [];
		function add(folder:String):Void
		{
			if(!folders.contains(folder)) folders.push(folder);
		}
		#if MODS_ALLOWED
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
			add(Paths.mods(Mods.currentModDirectory + '/shaders/'));
		for(mod in Mods.getGlobalMods()) add(Paths.mods(mod + '/shaders/'));
		add(Paths.mods('shaders/'));
		#end
		if(Paths.currentLevel != null && Paths.currentLevel != 'shared')
			add(Paths.getFolderPath('shaders/', Paths.currentLevel));
		add(Paths.getSharedPath('shaders/'));
		// Base resources also ship here. Mod and level overrides keep priority.
		add('assets/shaders/');

		for(folder in folders)
		{
			// AssetLoader also reads packaged APK resources, which do not have a
			// filesystem directory. Do not gate this lookup on FileSystem.exists.
			var fragment = AssetLoader.loadText(folder + name + '.frag');
			var vertex = AssetLoader.loadText(folder + name + '.vert');
			if(fragment != null || vertex != null)
				return [fragment, vertex];
		}
		return null;
	}
}
