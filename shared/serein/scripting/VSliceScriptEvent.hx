package serein.scripting;

/** Serein-side event envelope. Not a replacement for Polymod's typed events.
 * Cancellation must be explicitly honored by the gameplay integration.
 */
class VSliceScriptEvent {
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
    }

    public function cancelEvent():Void {
        if (cancelable) eventCanceled = true;
    }

    public function stopPropagation():Void {
        propagationStopped = true;
    }
}
