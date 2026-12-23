package backend;

/**
 * Deliberate runtime selection for the existing Serein gameplay script loaders.
 * HX and SScript are currently served by SereinScriptRuntime; Lua uses FunkinLua.
 * This does not claim to port unsupported third-party APIs or .hsc runtimes.
 */
class ScriptRuntimeProfile
{
    public static function mode():String
    {
        var selected = ClientPrefs.data.scriptRuntime;
        return switch (selected) {
            case 'Both', 'HX / SScript', 'Lua', 'Off', 'Auto': selected;
            default: 'Both';
        };
    }

    public static function allowLua():Bool
    {
        #if LUA_ALLOWED
        return mode() == 'Auto' || mode() == 'Both' || mode() == 'Lua';
        #else
        return false;
        #end
    }

    public static function allowHaxe():Bool
    {
        #if HSCRIPT_ALLOWED
        return mode() == 'Auto' || mode() == 'Both' || mode() == 'HX / SScript';
        #else
        return false;
        #end
    }
}
