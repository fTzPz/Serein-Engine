package serein.editor;

import haxe.Json;
import sys.FileSystem;
import sys.io.File;

/** Injectable file operations keep failure/rollback scenarios testable without an editor. */
typedef ChartWriteOps = {
    var exists:String->Bool;
    var isDirectory:String->Bool;
    var read:String->String;
    var write:(String,String)->Void;
    var rename:(String,String)->Void;
    var remove:String->Void;
}

typedef ChartWriteResult = {
    /** Present only when a verified new file was saved but the previous copy could not be removed. */
    var recoveryPath:Null<String>;
}

/** Same-directory staged replacement for local JSON files.
 * The old file is never truncated. A failed promotion restores it when possible,
 * otherwise keeps a named recovery copy. Not a cross-process lock or fsync guarantee. */
class RecoverableChartWriter
{
    static var sequence:Int = 0;

    static function nativeOps():ChartWriteOps
        return {exists:FileSystem.exists, isDirectory:FileSystem.isDirectory,
            read:File.getContent, write:File.saveContent,
            rename:FileSystem.rename, remove:FileSystem.deleteFile};

    public static function save(path:String, data:String, ?ops:ChartWriteOps):ChartWriteResult
    {
        if (path == null || path.length == 0 || path.indexOf('://') >= 0)
            throw 'Expected a local file path; use the document picker for a URI.';
        if (data == null || data.length == 0 || Json.parse(data) == null)
            throw 'Refusing to replace a chart with empty or invalid JSON.';
        if (ops == null) ops = nativeOps();
        if (ops.exists(path) && ops.isDirectory(path)) throw 'Destination is a directory.';

        var suffix:String;
        var pending:String;
        var recovery:String;
        do {
            suffix = Std.string(Date.now().getTime()) + '-' + (++sequence);
            pending = path + '.serein-pending-' + suffix;
            recovery = path + '.serein-recovery-' + suffix;
        } while (ops.exists(pending) || ops.exists(recovery));

        var movedOriginal = false;
        var promoted = false;
        try
        {
            ops.write(pending, data);
            if (ops.read(pending) != data) throw 'Staged chart read-back did not match.';
            if (ops.exists(path))
            {
                if (ops.isDirectory(path)) throw 'Destination became a directory.';
                ops.rename(path, recovery);
                movedOriginal = true;
            }
            // Never deliberately overwrite a file that appeared during the replacement.
            if (ops.exists(path)) throw 'Destination changed during the save.';
            ops.rename(pending, path);
            promoted = true;
            if (ops.read(path) != data) throw 'Saved chart read-back did not match.';
        }
        catch (error:Dynamic)
        {
            var rollbackMessage = '';
            if (movedOriginal && !promoted)
            {
                try
                {
                    if (!ops.exists(path))
                    {
                        ops.rename(recovery, path);
                        movedOriginal = false;
                        rollbackMessage = ' Previous chart restored.';
                    }
                }
                catch (_:Dynamic) {}
            }
            // Do not touch the target after a failed promotion/read-back if another
            // process may have changed it. Preserve the old copy for recovery.
            if (movedOriginal) rollbackMessage = ' Previous chart preserved at: ' + recovery;
            try { if (ops.exists(pending)) ops.remove(pending); } catch (_:Dynamic) {}
            throw 'Chart save failed: ' + Std.string(error) + rollbackMessage;
        }

        // Only discard the previous copy after verification of the promoted file.
        if (movedOriginal)
        {
            try { ops.remove(recovery); }
            catch (_:Dynamic) { return {recoveryPath:recovery}; }
        }
        return {recoveryPath:null};
    }
}
