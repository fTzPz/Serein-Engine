package serein.scripting;

/** Serein-side event envelope. Not a replacement for Polymod's typed events.
 * Cancellation must be explicitly honored by the gameplay integration.
 */
@:keep
class VSliceScriptEvent {
    public var elapsed(default, null):Float = 0;
    public var beat(default, null):Int = 0;
    public var step(default, null):Int = 0;
    public var note(default, null):Dynamic;
    public var isOpponent(default, null):Bool = false;
    public var name(default,null):String;
    public var eventData(default,null):Dynamic;
    public var durationMs(default,null):Float = 0;
    public var elapsedMs(default,null):Float = 0;
    public var progress(default,null):Float = 0;
    public var eased(default,null):Float = 0;
    public var isFirst(default,null):Bool = false;
    public var isLast(default,null):Bool = false;
    public var isReplay(default,null):Bool = false;
    public var type(default, null):String;
    public var cancelable(default, null):Bool;
    public var eventCanceled(default, null):Bool = false;
    public var propagationStopped(default, null):Bool = false;
    public var payload(default, null):Dynamic;

    public function new(type:String, cancelable:Bool = false, ?payload:Dynamic) {
        if (type == null || StringTools.trim(type).length == 0)
            throw 'Missing V-Slice event type';
        this.type = type;
        this.cancelable = cancelable;
        this.payload = payload;
        if (payload != null && Reflect.isObject(payload)) {
            if (type=='CUSTOM_EVENT' && Reflect.hasField(payload,'eventData')) {
                name=payload.name;
                eventData=payload.eventData;
                durationMs=payload.durationMs;
                elapsedMs=payload.elapsedMs;
                progress=payload.progress;
                eased=payload.eased;
                isFirst=payload.isFirst;
                isLast=payload.isLast;
                isReplay=payload.isReplay;
            }
            if (Reflect.hasField(payload,'elapsed')) elapsed = payload.elapsed;
            if (Reflect.hasField(payload,'beat')) beat = payload.beat;
            if (Reflect.hasField(payload,'step')) step = payload.step;
            if (Reflect.hasField(payload,'note')) note = payload.note;
            isOpponent = Reflect.field(payload,'isOpponent') == true;
        }
    }

    public function cancelEvent():Void {
        if (cancelable) eventCanceled = true;
    }

    public function stopPropagation():Void {
        propagationStopped = true;
    }
}
