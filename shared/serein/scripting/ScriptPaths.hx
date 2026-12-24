package serein.scripting;

/** Gameplay discovery only. Codename has its own script loader. */
class ScriptPaths {
    static final extensions = ['.hx', '.hscript', '.sscript', '.sscript24', '.hscript270'];

    public static function supported(path:String):Bool {
        if (path == null) return false;
        var lower = path.toLowerCase();
        for (extension in extensions)
            if (StringTools.endsWith(lower, extension)) return true;
        return false;
    }

    /** Keep an existing Psych .hx as the first choice, never run two named hooks. */
    public static function candidates(path:String):Array<String> {
        if (path == null) return [];
        if (!StringTools.endsWith(path.toLowerCase(), '.hx')) return [path];
        var base = path.substr(0, path.length - 3);
        return [path].concat([for (extension in extensions) if (extension != '.hx') base + extension]);
    }
}
