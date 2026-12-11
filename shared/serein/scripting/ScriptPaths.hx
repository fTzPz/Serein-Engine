package serein.scripting;

/** Gameplay discovery only. Codename has its own script loader. */
class ScriptPaths {
    static final extensions = ['.hx', '.hscript', '.sscript'];

    public static function supported(path:String):Bool {
        if (path == null) return false;
        var lower = path.toLowerCase();
        for (extension in extensions)
            if (StringTools.endsWith(lower, extension)) return true;
        return false;
    }

    /** Keep an existing Psych .hx as the first choice, never run two named hooks. */
    public static function candidates(path:String):Array<String> {
        if (!StringTools.endsWith(path, '.hx')) return [path];
        var base = path.substr(0, path.length - 3);
        return [for (extension in extensions) base + extension];
    }
}
