package psychlua;

#if HSCRIPT_ALLOWED
import crowplexus.iris.Iris.IrisCall;
import tea.SScript;

/** Legacy .sscript files use Tea 7.7; modern scripts use SScript24Adapter. */
class SScriptAdapter extends HScript
{
	public var runtime(default, null):SScript;
	var failed:Map<String,Bool> = [];
	public function new(file:String)
	{
		super(null, '', null, true);
		filePath = origin = file;
		#if MODS_ALLOWED
		var folders = file.replace('\\', '/').split('/');
		if(folders[0] + '/' == Paths.mods() && (Mods.currentModDirectory == folders[1] || Mods.getGlobalMods().contains(folders[1])))
			modFolder = folders[1];
		#end
		try
		{
			runtime = new SScript(file, false, false);
			for(name => value in interp.variables)
				if(!hscriptBase.Tools.keys.contains(name)) runtime.set(name, value);
			runtime.set('this', runtime);
			runtime.setSpecialObject(FlxG.state);
			runtime.execute();
			if(runtime.parsingException != null) throw runtime.parsingException;
			returnValue = runtime.returnValue;
		}
		catch(error:Dynamic) { destroy(); throw error; }
	}
	override function get_variables():Map<String,Dynamic> return runtime == null ? super.get_variables() : runtime.variables;
	override public function exists(name:String):Bool return runtime == null ? super.exists(name) : runtime.exists(name);
	override public function get(name:String):Dynamic return runtime == null ? super.get(name) : runtime.get(name);
	override public function set(name:String, value:Dynamic, allowOverride:Bool = true):Void
	{
		if(runtime == null) super.set(name, value, allowOverride);
		else if(allowOverride || !runtime.exists(name)) runtime.set(name, value);
	}
	override public function call(name:String, ?args:Array<Dynamic>):IrisCall
	{
		if(runtime == null || name == null || !runtime.exists(name) || failed.exists(name)) return null;
		var started = HScript.scriptDiagnostics.begin();
		var result = try runtime.call(name, args == null ? [] : args) catch (error:Dynamic) {
		    HScript.scriptDiagnostics.finish('sscript77', filePath, name, started);
		    if (ClientPrefs.data.isolateScriptErrors) failed.set(name, true);
		    HScript.scriptDiagnostics.report('sscript77', filePath, name, error);
		    trace('[sscript77] ' + filePath + ' / ' + name + ': ' + Std.string(error));
		    return null;
		}
		HScript.scriptDiagnostics.finish('sscript77', filePath, name, started);
		if(!result.succeeded)
		{
			if (ClientPrefs.data.isolateScriptErrors) failed.set(name, true);
			HScript.scriptDiagnostics.report('sscript77', filePath, name, result.exceptions);
			var message = '[SScript] ' + filePath + ' / ' + name + ': ' + Std.string(result.exceptions);
			if(PlayState.instance != null) PlayState.instance.addTextToDebug(message, FlxColor.RED); else trace(message);
			return null;
		}
		return {funName:name, signature:runtime.get(name), returnValue:result.returnValue};
	}
	override public function destroy():Void
	{
		if(runtime != null) { runtime.destroy(); runtime = null; }
		super.destroy();
	}
}
#end
