package options;

/** Opt-in gameplay script runtimes. Applies when loading the next song. */
class ScriptCompatibilitySubState extends BaseOptionsMenu
{
    public function new()
    {
        title = 'Script Compatibility';
        rpcTitle = 'Serein Script Compatibility';

        var mode = new Option('Script runtime',
            'Both runs HX / SScript and Lua. Change applies when you reload a song. Other Psych Extended script formats are still being ported.',
            'scriptRuntime',
            STRING,
            ['Both', 'HX / SScript', 'Lua', 'Off']);
        addOption(mode);

        super();
    }
}
