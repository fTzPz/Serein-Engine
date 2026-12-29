package psychlua;

#if (HSCRIPT_ALLOWED && SEREIN_HSCRIPT270)
import crowplexus.iris.Iris.IrisCall;
import serein.hscript270.Parser;
import serein.hscript270.Interp;
import openfl.utils.Assets as OpenFlAssets;

/** Standard hscript 2.7, opt-in and independent of Codename hscript-improved. */
class HScript270Adapter extends HScript
{
    public var modernInterp(default, null):Interp;
    var failed:Map<String, Bool> = [];

    public function new(file:String)
    {
        super(null, '', null, true);
        filePath = origin = file;
        try
        {
            var source:String = null;
            #if sys
            if (sys.FileSystem.exists(file) && !sys.FileSystem.isDirectory(file))
                source = sys.io.File.getContent(file);
            #end
            if (source == null && OpenFlAssets.exists(file)) source = OpenFlAssets.getText(file);
            if (source == null) throw 'Missing hscript 2.7 file: ' + file;
            var parser = new Parser();
            parser.allowTypes = true;
            parser.allowMetadata = true;
            var program = parser.parseString(source, file);
            modernInterp = new Interp();
            for (name => value in interp.variables) modernInterp.variables.set(name, value);
            modernInterp.variables.set('this', FlxG.state);
            returnValue = modernInterp.execute(program);
        }
        catch (error:Dynamic) {destroy(); throw error;}
    }
    override function get_variables():Map<String, Dynamic>
        return modernInterp == null ? super.get_variables() : modernInterp.variables;
    override public function exists(name:String):Bool
        return modernInterp == null ? super.exists(name) : modernInterp.variables.exists(name);
    override public function get(name:String):Dynamic
        return modernInterp == null ? super.get(name) : modernInterp.variables.get(name);
    override public function set(name:String, value:Dynamic, allowOverride:Bool = true):Void
    {
        if (modernInterp == null) super.set(name, value, allowOverride);
        else if (allowOverride || !modernInterp.variables.exists(name)) modernInterp.variables.set(name, value);
    }
    override public function call(name:String, ?args:Array<Dynamic>):IrisCall
    {
        if (modernInterp == null || name == null || failed.exists(name)) return null;
        var method:Dynamic = modernInterp.variables.get(name);
        if (method == null || !Reflect.isFunction(method)) return null;
        var started = HScript.scriptDiagnostics.begin();
        try {
            var value = Reflect.callMethod(null, method, args == null ? [] : args);
            HScript.scriptDiagnostics.finish('hscript270', filePath, name, started);
            return {funName:name, signature:method, returnValue:value};
        }
        catch (error:Dynamic)
        {
            if (ClientPrefs.data.isolateScriptErrors) failed.set(name, true);
            HScript.scriptDiagnostics.finish('hscript270', filePath, name, started);
            HScript.scriptDiagnostics.report('hscript270', filePath, name, error);
            trace('[hscript270] ' + filePath + ' / ' + name + ': ' + Std.string(error));
            return null;
        }
    }
    override public function destroy():Void
    {
        if (modernInterp != null) {modernInterp.variables.clear(); modernInterp = null;}
        super.destroy();
    }
}
#end
