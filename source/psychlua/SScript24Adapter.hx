package psychlua;

#if (HSCRIPT_ALLOWED && SEREIN_SSCRIPT24)
import crowplexus.iris.Iris.IrisCall;
import serein.sscript24.SScript;

/** Modern SScript 24, relocated under serein.* so it cannot shadow Codename. */
class SScript24Adapter extends HScript
{
    public var modern(default, null):SScript;
    var failed:Map<String, Bool> = [];

    public function new(file:String)
    {
        super(null, '', null, true); // Reuse Psych globals without executing under Iris
        filePath = origin = file;
        try
        {
            modern = new SScript(file, false, false);
            // Keep legacy callback behavior stable: VM is opt-in only.
            #if cpp
            modern.useVM = false;
            #end
            for (name => value in interp.variables)
                if (name != null && name != '' && name != 'this') modern.set(name, value);
            modern.set('this', FlxG.state);
            modern.setSpecialObject(FlxG.state);
            modern.execute();
            if (modern.parsingException != null) throw modern.parsingException;
            returnValue = modern.returnValue;
        }
        catch (error:Dynamic)
        {
            destroy();
            throw error;
        }
    }

    override function get_variables():Map<String, Dynamic>
        return modern == null ? super.get_variables() : modern.variables;
    override public function exists(name:String):Bool
        return modern == null ? super.exists(name) : modern.exists(name);
    override public function get(name:String):Dynamic
        return modern == null ? super.get(name) : modern.get(name);
    override public function set(name:String, value:Dynamic, allowOverride:Bool = true):Void
    {
        if (modern == null) super.set(name, value, allowOverride);
        else if (allowOverride || !modern.exists(name)) modern.set(name, value);
    }
    override public function call(name:String, ?args:Array<Dynamic>):IrisCall
    {
        if (modern == null || name == null || !modern.exists(name) || failed.exists(name)) return null;
        var started = HScript.scriptDiagnostics.begin();
        var result = try modern.call(name, args == null ? [] : args) catch (error:Dynamic) {
            HScript.scriptDiagnostics.finish('sscript24', filePath, name, started);
            if (ClientPrefs.data.isolateScriptErrors) failed.set(name, true);
            HScript.scriptDiagnostics.report('sscript24', filePath, name, error);
            trace('[sscript24] ' + filePath + ' / ' + name + ': ' + Std.string(error));
            return null;
        }
        HScript.scriptDiagnostics.finish('sscript24', filePath, name, started);
        if (!result.succeeded)
        {
            if (ClientPrefs.data.isolateScriptErrors) failed.set(name, true);
            HScript.scriptDiagnostics.report('sscript24', filePath, name, result.exceptions);
            trace('[SScript24] ' + filePath + ' / ' + name + ': ' + Std.string(result.exceptions));
            return null;
        }
        return {funName:name, signature:modern.get(name), returnValue:result.returnValue};
    }
    override public function destroy():Void
    {
        if (modern != null) {modern.destroy(); modern = null;}
        super.destroy();
    }
}
#end
