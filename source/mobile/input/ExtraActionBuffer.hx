package mobile.input;

/** Two actions, independent of lane judgments and the OS key mapping.
 * One bit per action is held for an update. Counts also retain fast repeats. */
class ExtraActionBuffer {
    public final queue = new QuickTapQueue();
    public var down(default, null):Int = 0;
    public var pressed(default, null):Int = 0;
    public var released(default, null):Int = 0;
    public var dodge(default, null):Int = 0;
    public var attack(default, null):Int = 0;
    public var recovered(default, null):Int = 0;
    public var lastAge(default, null):Float = 0;
    var held:Int = 0;

    public function new() {}

    function recover(index:Int, age:Float):Void {
        if (index < 0 || index > 1) return;
        if (index == 0) dodge++; else attack++;
        lastAge = age;
        recovered++;
    }

    public function sample(mask:Int, now:Float):Void {
        dodge = attack = 0;
        queue.flush(now, recover);
        mask &= 3;
        var entries = mask & ~held;
        if ((entries & 1) != 0) dodge++;
        if ((entries & 2) != 0) attack++;
        held = mask;
        pressed = (dodge > 0 ? 1 : 0) | (attack > 0 ? 2 : 0);
        var next = held | pressed;
        released = down & ~next;
        down = next;
    }

    public function clear():Void {
        held = down = pressed = released = dodge = attack = 0;
        queue.clear();
    }
}
