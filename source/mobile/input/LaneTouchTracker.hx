package mobile.input;

/** Frame-sampled pointer identities, independent of lane hold state.
 * This deliberately does not claim sub-frame event capture. */
class LaneTouchTracker
{
    var previous:Array<Int> = [];
    public function new() {}

    public function update(current:Array<Int>, fresh:Array<Int>):Int
    {
        if(current == null) current = [];
        if(fresh == null) fresh = [];
        var unique:Array<Int> = [];
        var count = 0;
        for(id in current)
        {
            if(unique.contains(id)) continue;
            unique.push(id);
            if(!previous.contains(id) || fresh.contains(id)) count++;
        }
        previous = unique;
        return count;
    }

    public function clear():Void previous = [];
}
