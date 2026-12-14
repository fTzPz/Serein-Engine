package backend;

import states.PlayState;

/** Compatibility at the old API boundary; original mod files are left intact. */
class LegacyCompat
{
	public static final SCRIPT_EXTENSIONS:Array<String> = ['.hx', '.hscript', '.hxs', '.hsc', '.hxc', '.sscript', '.sscript24', '.hscript270'];
	public static function isHScript(path:String):Bool
	{
		if(path == null) return false;
		for(extension in SCRIPT_EXTENSIONS) if(StringTools.endsWith(path.toLowerCase(), extension)) return true;
		return false;
	}
	public static function findHScript(path:String):String
	{
		#if sys
		if(path == null) return null;
		if(FileSystem.exists(path) && !FileSystem.isDirectory(path)) return path;
		var base = path;
		for(extension in SCRIPT_EXTENSIONS)
			if(StringTools.endsWith(path.toLowerCase(), extension)) { base = path.substr(0, path.length - extension.length); break; }
		for(extension in SCRIPT_EXTENSIONS)
		{
			var candidate = base + extension;
			if(FileSystem.exists(candidate) && !FileSystem.isDirectory(candidate)) return candidate;
		}
		#end
		return null;
	}

	#if HSCRIPT_ALLOWED
	/** Initialize SScript without reading or deleting defines.cocoa in the user profile. */
	@:access(tea.SScript)
	public static function prepareSScript():Void
	{
		if(tea.SScript.defines != null) return;
		tea.SScript.defines = ['true'=>'1', 'haxe'=>'1', 'sys'=>'1', 'HSCRIPT_ALLOWED'=>'1'];
		#if windows tea.SScript.defines.set('windows','1'); #end
		#if linux tea.SScript.defines.set('linux','1'); #end
		#if mac tea.SScript.defines.set('mac','1'); #end
		#if desktop tea.SScript.defines.set('desktop','1'); #end
		#if android tea.SScript.defines.set('android','1'); #end
		#if mobile tea.SScript.defines.set('mobile','1'); #end
		#if cpp tea.SScript.defines.set('cpp','1'); #end
		#if LUA_ALLOWED tea.SScript.defines.set('LUA_ALLOWED','1'); #end
		#if VIDEOS_ALLOWED tea.SScript.defines.set('VIDEOS_ALLOWED','1'); #end
		#if debug tea.SScript.defines.set('debug','1'); #end
		#if flixel tea.SScript.defines.set('flixel','5.6.1'); #end
	}
	#end

	public static function resolveClass(name:String):Dynamic
	{
		#if HSCRIPT_ALLOWED
		if(name == 'SScript' || name == 'tea.SScript') return tea.SScript;
		#end
		#if VIDEOS_ALLOWED
		if(ClientPrefs.data.legacyModCompatibility)
		{
			switch(name)
			{
				case 'hxcodec.flixel.FlxVideoSprite', 'hxCodec.VideoSprite', 'hxcodec.VideoSprite': return hxcodec.flixel.FlxVideoSprite;
				case 'hxcodec.openfl.Video', 'hxcodec.VideoHandler', 'hxCodec.VideoHandler', 'VideoHandler': return hxcodec.openfl.Video;
				default:
			}
		}
		#end
		var cls:Dynamic = Type.resolveClass(name);
		if(cls != null || !ClientPrefs.data.legacyModCompatibility || name.indexOf('.') >= 0) return cls;
		for(prefix in ['backend', 'states', 'objects', 'substates', 'options', 'psychlua', 'cutscenes', 'shaders'])
		{
			cls = Type.resolveClass(prefix + '.' + name);
			if(cls != null) return cls;
		}
		return null;
	}

	public static function preferencePath(className:String, path:String):String
	{
		if(ClientPrefs.data.legacyModCompatibility && (className == 'ClientPrefs' || className == 'backend.ClientPrefs'))
		{
			if(path == 'globalAntialiasing') return 'data.antialiasing';
			var first:String = path.split('.')[0];
			if(Reflect.hasField(ClientPrefs.data, first)) return 'data.' + path;
		}
		return path;
	}

	public static function shouldLoadScript(path:String):Bool
	{
		if(ClientPrefs.data.modcharts) return true;
		var normalized = StringTools.replace(path.toLowerCase(), '\\', '/');
		var base = normalized.split('/').pop();
		return base != 'modchart.lua' && !(isHScript(base) && base.substr(0, base.lastIndexOf('.')) == 'modchart') && normalized.indexOf('/modcharts/') < 0;
	}

	#if LUA_ALLOWED
	public static var colorSignature:String = '';
	public static function syncLegacyColors():Void
	{
		var hsv = ClientPrefs.data.legacyArrowHSV;
		var signature = Std.string(hsv) + ClientPrefs.data.legacyModCompatibility;
		if(signature == colorSignature) return;
		var previous = colorSignature;
		colorSignature = signature;
		var active = false;
		if(ClientPrefs.data.legacyModCompatibility && hsv != null)
			for(row in hsv) if(row != null) for(value in row) if(value != 0) active = true;
		if(!active && previous == '') return;
		var base = PlayState.isPixelStage ? ClientPrefs.data.arrowRGBPixel : ClientPrefs.data.arrowRGB;
		for(lane in 0...4)
		{
			if(base == null || lane >= base.length || base[lane] == null || base[lane].length < 3) continue;
			var row = active && lane < hsv.length ? hsv[lane] : [0, 0, 0];
			if(row == null || row.length < 3) continue;
			var shader = objects.Note.initializeGlobalRGBShader(lane);
			var colors:Array<flixel.util.FlxColor> = [];
			for(index in 0...3)
			{
				var color:flixel.util.FlxColor = base[lane][index];
				var hue = (color.hue + row[0]) % 360;
				if(hue < 0) hue += 360;
				colors.push(flixel.util.FlxColor.fromHSB(hue,
					flixel.math.FlxMath.bound(color.saturation + row[1] / 100, 0, 1),
					flixel.math.FlxMath.bound(color.brightness + row[2] / 100, 0, 1), color.alphaFloat));
			}
			shader.r = colors[0]; shader.g = colors[1]; shader.b = colors[2];
		}
	}

	public static function implement(funk:psychlua.FunkinLua):Void
	{
		if(!ClientPrefs.data.legacyModCompatibility) return;
		funk.addLocalCallback('getScore', function() return PlayState.instance.songScore);
		funk.addLocalCallback('getHits', function() return PlayState.instance.songHits);
		funk.addLocalCallback('getMisses', function() return PlayState.instance.songMisses);
		funk.addLocalCallback('getGlobalFromScript', function(file:String, name:String):Dynamic
		{
			var target = findScript(file);
			if(target == null || target.lua == null || target.closed) return null;
			llua.Lua.getglobal(target.lua, name);
			var value:Dynamic = llua.Convert.fromLua(target.lua, -1);
			llua.Lua.pop(target.lua, 1);
			return value;
		});
		funk.addLocalCallback('setGlobalFromScript', function(file:String, name:String, value:Dynamic)
		{
			var target = findScript(file);
			if(target != null && !target.closed) target.set(name, value);
		});
		var camera = PlayState.instance == null ? null : PlayState.instance.camFollow;
		funk.set('cameraX', camera == null ? 0 : camera.x);
		funk.set('cameraY', camera == null ? 0 : camera.y);
		funk.set('psychBaseVersion', EngineInfo.UPSTREAM_VERSION);
		funk.set('legacyPsychCompatibility', true);
		funk.set('cursing', ClientPrefs.data.cursing);
		funk.set('violence', ClientPrefs.data.violence);
		funk.set('noteSplashes', ClientPrefs.noteSplashes);
	}

	static function findScript(file:String):psychlua.FunkinLua
	{
		if(file == null || PlayState.instance == null) return null;
		var normalized = StringTools.replace(file, '\\', '/');
		if(!StringTools.endsWith(normalized.toLowerCase(), '.lua')) normalized += '.lua';
		var candidate:psychlua.FunkinLua = null;
		for(script in PlayState.instance.luaArray)
		{
			var path = StringTools.replace(script.scriptName, '\\', '/');
			if(path == normalized) return script;
			if(StringTools.endsWith(path, '/' + normalized))
			{
				if(candidate != null) return null; // Don't silently select a different script with the same name.
				candidate = script;
			}
		}
		return candidate;
	}
	#end
}
