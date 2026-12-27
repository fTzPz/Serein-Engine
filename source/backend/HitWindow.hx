package backend;

/** Rolling TPS/NPS window in monotonic seconds. No Date or list shifts per hit. */
class HitWindow {
    var values:Array<Float> = [];
    var first:Int = 0;
    var last:Float = -1;
    public function new() {}

    public function clear():Void {
        values.resize(0);
        first = 0;
        last = -1;
    }

    public function add(now:Float):Void {
        if (!Math.isFinite(now)) return;
        sample(now);
        values.push(now);
    }

    public function sample(now:Float):Int {
        if (!Math.isFinite(now)) return values.length - first;
        if (now < last) clear();
        last = now;
        while (first < values.length && values[first] + 1 < now) first++;
        if (first > 0 && first == values.length) {
            values.resize(0);
            first = 0;
        } else if (first >= 64 && first * 2 >= values.length) {
            var count = values.length - first;
            for (index in 0...count) values[index] = values[first + index];
            values.resize(count);
            first = 0;
        }
        return values.length - first;
    }
}
