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
    public var profiling:Bool = false;
    public var errors(default, null):Array<ScriptDiagnostic> = [];
    public var timings(default, null):Map<String, ScriptTiming> = [];
    public function new() {}

    public function report(runtime:String, file:String, callback:String, error:Dynamic, ?line:Int):Void {
        errors.push({runtime:runtime, file:file, line:line, callback:callback, message:Std.string(error)});
        if (errors.length > 256) errors.shift();
    }

    public function begin():Float return profiling ? haxe.Timer.stamp() : -1;

    public function finish(runtime:String, file:String, callback:String, start:Float):Void {
        if (start < 0 || !profiling) return;
        var ms = (haxe.Timer.stamp() - start) * 1000;
        if (!Math.isFinite(ms) || ms < 0) return;
        var key = haxe.Json.stringify([runtime,file,callback]);
        var entry = timings.get(key);
        if (entry == null) {
            var count = 0;
            for (_ in timings.keys()) count++;
            if (count >= 2048) return;
            entry = {calls:0,totalMs:0,maxMs:0};
            timings.set(key,entry);
        }
        entry.calls++;
        entry.totalMs += ms;
        entry.maxMs = Math.max(entry.maxMs,ms);
    }

    /** Snapshot for a throttled debug UI; never call from each script callback. */
    public function hottest(?limit:Int = 10):Array<ScriptTimingSnapshot> {
        var rows:Array<ScriptTimingSnapshot> = [];
        for (key => entry in timings) {
            var parts:Array<String>;
            try { parts = haxe.Json.parse(key); } catch (e:Dynamic) { continue; }
            if (parts == null || parts.length != 3 || entry.calls <= 0) continue;
            rows.push({runtime:parts[0],file:parts[1],callback:parts[2],
                calls:entry.calls,totalMs:entry.totalMs,
                averageMs:entry.totalMs / entry.calls,maxMs:entry.maxMs});
        }
        rows.sort(function(a,b) {
            if (a.totalMs != b.totalMs) return a.totalMs > b.totalMs ? -1 : 1;
            return Reflect.compare(a.file + ":" + a.callback, b.file + ":" + b.callback);
        });
        return rows.slice(0, Std.int(Math.max(0, Math.min(limit, rows.length))));
    }

    public function clear():Void {
        errors.resize(0);
        timings.clear();
    }
}
