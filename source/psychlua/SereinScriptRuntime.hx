package psychlua;

#if HSCRIPT_ALLOWED
/**
 * File-extension router. Ordinary Psych .hx/.hscript files remain on Iris,
 * .sscript remains on legacy Tea, and Codename paths are handled before this
 * router by CodenameScripting. New interpreters are opt-in only.
 */
class SereinScriptRuntime
{
    public static function engineFor(path:String):String
    {
        if (path == null) return 'psych-iris';
        var name = path.toLowerCase();
        if (StringTools.endsWith(name, '.sscript24')) return 'sscript24';
        if (StringTools.endsWith(name, '.hscript270')) return 'hscript270';
        if (StringTools.endsWith(name, '.sscript')) return 'tea77';
        return 'psych-iris';
    }

    public static function create(file:String):HScript
    {
        if (file == null || StringTools.trim(file).length == 0)
            throw 'Cannot create script runtime without a script path';
        return switch (engineFor(file))
        {
            case 'tea77': new SScriptAdapter(file);
            case 'sscript24':
                #if SEREIN_SSCRIPT24
                new SScript24Adapter(file);
                #else
                throw 'SScript 24 not installed; run tools/serein_restore_dependencies.py for: ' + file;
                #end
            case 'hscript270':
                #if SEREIN_HSCRIPT270
                new HScript270Adapter(file);
                #else
                throw 'hscript 2.7.0 not installed; run tools/serein_restore_dependencies.py for: ' + file;
                #end
            default: new HScript(null, file);
        };
    }
}
#end
