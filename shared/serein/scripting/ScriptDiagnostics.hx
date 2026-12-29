package serein.scripting;

typedef ScriptDiagnostic = {
    var runtime:String;
    var file:String;
    var line:Null<Int>;
    var callback:String;
    var message:String;
}

typedef ScriptTiming = {
    var calls:Int;
    var totalMs:Float;
    var maxMs:Float;
}

typedef ScriptTimingSnapshot = {
    var runtime:String;
    var file:String;
    var callback:String;
    var calls:Int;
    var totalMs:Float;
    var averageMs:Float;
    var maxMs:Float;
}

/** Shared diagnostics; adapters must explicitly report errors and timings. */
class ScriptDiagnostics {
    // A single, song-scoped ranking, even when a mod combines interpreters.
    public static final session = new ScriptDiagnostics();
    var keyCache:Map<String, Map<String, Map<String, ScriptTiming>>> = [];
    var count:Int = 0;
    public var overflow(default, null):Bool = false;
    public var profiling:Bool = false;
    public var errors(default, null):Array<ScriptDiagnostic> = [];
    public var errorCount(default, null):Int = 0;
    public var timings(default, null):Map<String, ScriptTiming> = [];
    public function new() {}

    public function report(runtime:String, file:String, callback:String, error:Dynamic, ?line:Int):Void {
        errorCount++;
        var message = try Std.string(error) catch (_:Dynamic) '<unprintable error>';
        if (message == null) message = '<missing error>';
        if (message.length > 2048) message = message.substr(0,2045) + '...';
        if (file == null) file = '<script>';
        if (callback == null) callback = '<anonymous>';
        if (line == null) {
            var location = ~/:(\d{1,8}):/;
            if (location.match(message)) line = Std.parseInt(location.matched(1));
        }
        // Repeated frame callbacks should not evict earlier distinct failures.
        if (errors.length > 0) {
            var prev = errors[errors.length-1];
            if (prev.runtime == runtime && prev.file == file && prev.callback == callback
                && prev.line == line && prev.message == message) return;
        }
        errors.push({runtime:runtime, file:file, line:line, callback:callback, message:message});
        if (errors.length > 256) errors.shift();
    }

    public function begin():Float return profiling ? haxe.Timer.stamp() : -1;

    public function finish(runtime:String, file:String, callback:String, start:Float):Void {
        if (start < 0 || !profiling) return;
        var ms = (haxe.Timer.stamp() - start) * 1000;
        if (!Math.isFinite(ms) || ms < 0) return;
        // The steady state needs three lookups, no JSON encoding and no enumeration.
        if (file == null) file = '<script>';
        if (callback == null) callback = '<anonymous>';
        var files = keyCache.get(runtime);
        var functions = files == null ? null : files.get(file);
        var entry = functions == null ? null : functions.get(callback);
        if (entry == null) {
            if (count >= 2048) { overflow = true; return; }
            if (files == null) { files = new Map(); keyCache.set(runtime, files); }
            if (functions == null) { functions = new Map(); files.set(file, functions); }
            entry = {calls:0,totalMs:0,maxMs:0};
            functions.set(callback, entry);
            timings.set(haxe.Json.stringify([runtime,file,callback]), entry);
            count++;
        }
        entry.calls++;
        entry.totalMs += ms;
        entry.maxMs = Math.max(entry.maxMs,ms);
    }

    /** Snapshot for a throttled debug UI; never call from each script callback. */
    public function hottest(?limit:Int = 10):Array<ScriptTimingSnapshot> {
        var rows:Array<ScriptTimingSnapshot> = [];
        for (runtime => files in keyCache) for (file => functions in files) for (callback => entry in functions) {
            if (entry.calls <= 0) continue;
            rows.push({runtime:runtime,file:file,callback:callback,
                calls:entry.calls,totalMs:entry.totalMs,
                averageMs:entry.totalMs / entry.calls,maxMs:entry.maxMs});
        }
        rows.sort(function(a,b) {
            if (a.totalMs != b.totalMs) return a.totalMs > b.totalMs ? -1 : 1;
            if (a.file != b.file) return Reflect.compare(a.file,b.file);
            if (a.callback != b.callback) return Reflect.compare(a.callback,b.callback);
            return Reflect.compare(a.runtime,b.runtime);
        });
        return rows.slice(0, Std.int(Math.max(0, Math.min(limit, rows.length))));
    }

    /** Called only by the throttled Extended Debug view. */
    public function summary():String {
        var text = 'Callback errors: ' + errorCount + (overflow ? ' (timing table full)' : '');
        if (errors.length > 0) {
            var last = errors[errors.length-1];
            var shortFile = haxe.io.Path.withoutDirectory(StringTools.replace(last.file, '\\', '/'));
            text += '\n' + last.runtime + ' ' + shortFile.substr(0,25)
                + (last.line == null ? '' : ':' + last.line) + ' ' + last.callback.substr(0,22);
        }
        for (row in hottest(2)) {
            var name = haxe.io.Path.withoutDirectory(StringTools.replace(row.file, '\\', '/'));
            if (name.length > 22) name = '...' + name.substr(-19);
            text += '\n' + row.runtime + ' ' + name + ' ' + row.callback.substr(0, 25)
                + '\n' + row.calls + ' calls, avg ' + Math.round(row.averageMs * 100) / 100
                + ' ms, max ' + Math.round(row.maxMs * 100) / 100 + ' ms';
        }
        return text;
    }

    public function clear():Void {
        errorCount = 0;
        errors.resize(0);
        timings.clear();
        keyCache.clear();
        count = 0;
        overflow = false;
    }
}
