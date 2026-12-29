package options;

/** Gameplay runtime families; interpreter selection remains extension-based. */
class ScriptCompatibilitySubState extends BaseOptionsMenu
{
    public function new()
    {
        title = 'Script Compatibility';
        rpcTitle = 'Serein Script Compatibility';

        var available:Array<String> = [];
        #if LUA_ALLOWED
        available.push('LuaJIT (.lua)');
        #end
        #if HSCRIPT_ALLOWED
        available.push('Iris (.hx/.hscript)');
        available.push('Tea 7.7 (.sscript)');
        #if SEREIN_SSCRIPT24
        available.push('SScript 24 (.sscript24)');
        #end
        #if SEREIN_HSCRIPT270
        available.push('HScript 2.7 (.hscript270)');
        #end
        #end
        var description = 'Compiled runtimes: ' + available.join(', ') +
            '. Auto enables compiled gameplay runtimes; Both enables Lua and Haxe-family gameplay scripts. Files select their interpreter. Reload the song after changing this setting. Codename uses a separate loader.';
        var mode = new Option('Script runtime', description,
            'scriptRuntime', STRING, ['Both', 'Auto', 'HX / SScript', 'Lua', 'Off']);
        addOption(mode);
        addOption(new Option('Isolate Script Errors', 'Stop repeating a failing Lua, Iris, SScript or HScript callback. A reload enables it again. Other scripts and callbacks continue.', 'isolateScriptErrors', BOOL));
        #if (HSCRIPT_ALLOWED && MODS_ALLOWED)
        addOption(new Option('HXC Song Classes', 'Experimental. Runs code from enabled native song packs. Use only with trusted mods. Supports selected Song events. Lua-only and Off disable it. Reload the song after changing this setting.', 'trustedSongClasses', BOOL));
        #end

        super();
    }
}
