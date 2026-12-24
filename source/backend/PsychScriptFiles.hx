package backend;

using StringTools;

/** File formats actually routed by the Psych script runtime. Codename has its own loader. */
class PsychScriptFiles
{
    static final extensions = ['.hx', '.hscript', '.sscript', '.sscript24', '.hscript270'];

    public static function available(path:String):Bool
    {
        if (!supported(path)) return false;
        #if !HSCRIPT_ALLOWED
        return false;
        #else
        var lower = path.toLowerCase();
        if (lower.endsWith('.sscript24')) {
            #if SEREIN_SSCRIPT24
            return true;
            #else
            return false;
            #end
        }
        if (lower.endsWith('.hscript270')) {
            #if SEREIN_HSCRIPT270
            return true;
            #else
            return false;
            #end
        }
        return true;
        #end
    }

    public static function supported(path:String):Bool
    {
        if (path == null) return false;
        var lower = path.toLowerCase();
        for (extension in extensions)
            if (lower.endsWith(extension)) return true;
        return false;
    }

    /** Legacy named events and characters request .hx implicitly. Do not substitute
        a different interpreter when a caller explicitly requests another format. */
    public static function alternatives(path:String):Array<String>
    {
        if (path == null || !path.toLowerCase().endsWith('.hx')) return [];
        var base = path.substr(0, path.length - 3);
        return [for (extension in extensions) if (extension != '.hx' && available(base + extension)) base + extension];
    }
}
