package serein.scripting;

private typedef VSliceListener = {
    var callback:VSliceScriptEvent->Void;
    var active:Bool;
    var runtime:String;
    var file:String;
    var method:String;
}

/** Runtime-independent dispatch foundation. Does not execute HXC source. */
class VSliceEventBus {
    var listeners:Map<String, Array<VSliceListener>> = [];
    var disposed:Bool = false;
    public final diagnostics:ScriptDiagnostics;
    public var onError:String->Dynamic->Void;

    public function new(?collector:ScriptDiagnostics) {
        diagnostics = collector == null ? new ScriptDiagnostics() : collector;
    }

    public function listening(type:String):Bool {
        var group = disposed ? null : listeners.get(type);
        return group != null && group.length != 0;
    }

    public function subscribe(type:String, callback:VSliceScriptEvent->Void, ?runtime:String, ?file:String, ?method:String):Void->Void {
        if (disposed || type == null || type.length == 0 || callback == null)
            throw 'Invalid V-Slice subscription';
        var group = listeners.get(type);
        if (group == null) {
            group = [];
            listeners.set(type, group);
        }
        var entry:VSliceListener = {callback: callback, active: true,
            runtime:runtime == null ? 'vslice-event' : runtime,
            file:file == null ? '' : file, method:method == null ? type : method};
        group.push(entry);
        return function() {
            entry.active = false;
            group.remove(entry);
            if (group.length == 0 && listeners.get(type) == group)
                listeners.remove(type);
        };
    }

    public function dispatch(event:VSliceScriptEvent):Bool {
        if (event == null) throw 'Missing V-Slice event';
        var group = listeners.get(event.type);
        if (!disposed && group != null) {
            for (entry in group.copy()) {
                if (disposed || event.propagationStopped) break;
                if (!entry.active) continue;
                var start = diagnostics.begin();
                try {
                    entry.callback(event);
                } catch (error:Dynamic) {
                    diagnostics.report(entry.runtime, entry.file, entry.method, error);
                    entry.active = false;
                    group.remove(entry);
                    if (onError != null) {
                        try onError(event.type, error) catch (failed:Dynamic) trace(failed);
                    } else trace(error);
                }
                diagnostics.finish(entry.runtime, entry.file, entry.method, start);
            }
        }
        return !event.eventCanceled;
    }

    public function destroy():Void {
        disposed = true;
        listeners.clear();
        onError = null;
    }
}
