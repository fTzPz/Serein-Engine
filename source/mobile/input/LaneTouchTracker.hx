package mobile.input;

/** Frame-sampled pointer identities, independent of lane hold state.
 * This deliberately does not claim sub-frame event capture. */
class LaneTouchTracker
{
    var previous:Array<Int> = [];
    var scratch:Array<Int> = [];
    public function new() {}

    public function update(current:Array<Int>, fresh:Array<Int>):Int
    {
        if(current == null || current.length == 0) {
            previous.resize(0);
            return 0;
        }
        scratch.resize(0);
        var count = 0;
        for(id in current)
        {
            if(scratch.contains(id)) continue;
            scratch.push(id);
            if(!previous.contains(id) || (fresh != null && fresh.contains(id))) count++;
        }
        var old = previous;
        previous = scratch;
        scratch = old;
        return count;
    }

    public function clear():Void previous.resize(0);
}
