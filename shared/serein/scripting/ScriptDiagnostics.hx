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

    public function clear():Void {
        errors.resize(0);
        timings.clear();
    }
}
