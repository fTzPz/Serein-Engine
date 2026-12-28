package serein.editor;

/** A retention limit is per known document, never a global quota across songs.
 * Unsaved documents and URI paths do not have a durable filesystem identity. */
class ChartBackupPolicy
{
    static function localPath(value:Dynamic):Null<String>
    {
        if (!Std.isOfType(value,String)) return null;
        var path:String = cast value;
        if (path.length == 0 || path.indexOf('://') >= 0) return null;
        // Conservative comparison: slash normalization only; do not merge
        // different case-sensitive paths or try to resolve stale external files.
        return StringTools.replace(path,'\\','/');
    }

    public static function canRotate(original:String, song:String):Bool
        return localPath(original) != null && song != null && song.length > 0;

    public static function sameDocument(original:String, song:String, old:Dynamic):Bool
    {
        if (!canRotate(original,song) || old == null || !Reflect.hasField(old,'__original_path')) return false;
        var oldPath = localPath(Reflect.field(old,'__original_path'));
        return oldPath != null && oldPath == localPath(original)
            && Reflect.field(old,'song') == song
            && Std.isOfType(Reflect.field(old,'notes'),Array);
    }
}
