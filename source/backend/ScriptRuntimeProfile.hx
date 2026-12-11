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
        return (ClientPrefs.data.scriptRuntime == null) ? 'Both' : ClientPrefs.data.scriptRuntime;
    }

    public static function allowLua():Bool
    {
        return mode() == 'Both' || mode() == 'Lua';
    }

    public static function allowHaxe():Bool
    {
        return mode() == 'Both' || mode() == 'HX / SScript';
    }
}
