package backend;

/** Resolve both stages of a runtime shader using the same mod precedence as assets. */
class RuntimeShaderSource
{
	static function part(base:String,extension:String,codename:Bool):String {
		function read(path:String):String
		{
			var text = AssetLoader.loadText(codename ? backend.codename.CodenameCompat.assetPath(path) : path);
			if (text == null) return null;
			if (text.charCodeAt(0) == 0xFEFF) text = text.substr(1);
			return StringTools.trim(text) == '' ? null : text;
		}
		#if android
		// Prefer a device-specific stage within this mod. Never borrow another mod's vertex shader.
		var overrideSource = read(base + '.gles.' + extension);
		if (overrideSource != null) return overrideSource;
		#end
		return read(base + '.' + extension);
	}

	public static function load(name:String):Array<String>
	{
		if(name == null || StringTools.trim(name).length == 0) return null;
		name = StringTools.replace(name, '\\', '/');
		for(part in name.split('/')) if(part == '' || part == '.' || part == '..') return null;
		if(name.indexOf(':') >= 0) return null;
		if(backend.codename.CodenameCompat.active)
		{
			var fragment = part('shaders/$name','frag',true);
			var vertex = part('shaders/$name','vert',true);
			return fragment == null && vertex == null ? null : [fragment, vertex];
		}

		var folders:Array<String> = [];
		function add(folder:String):Void
		{
			if(!folders.contains(folder)) folders.push(folder);
		}
		#if MODS_ALLOWED
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
		{
			add(Paths.mods(Mods.currentModDirectory + '/shaders/'));
			add(Paths.mods(Mods.currentModDirectory + '/ui/shaders/'));
		}
		for (mod in Mods.getGlobalMods())
		{
			add(Paths.mods(mod + '/shaders/'));
			add(Paths.mods(mod + '/ui/shaders/'));
		}
		add(Paths.mods('shaders/'));
		add(Paths.mods('ui/shaders/'));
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
			var fragment = part(folder + name,'frag',false);
			var vertex = part(folder + name,'vert',false);
			if(fragment != null || vertex != null)
				return [fragment, vertex];
		}
		return null;
	}
}
