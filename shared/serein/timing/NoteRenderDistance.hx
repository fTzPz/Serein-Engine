package serein.timing;

using StringTools;

/** Optional incoming-note visibility range, in song milliseconds. */
class NoteRenderDistance {
    var player:Null<Float>;
    var opponent:Null<Float>;

    public function new() {}

    public function apply(value:String, target:String):Void {
        var text = value.trim().toLowerCase();
        var range:Null<Float> = null;
        if (text != '' && text != 'default') {
            var parsed = Std.parseFloat(text);
            if (!Math.isFinite(parsed)) return;
            range = Math.max(0, parsed);
        }
        switch (target.trim().toLowerCase()) {
            case 'player': player = range;
            case 'opponent': opponent = range;
            case '', 'both':
                player = range;
                opponent = range;
        }
    }

    public function forNote(mustPress:Bool, gfLane:Bool):Null<Float> {
        return gfLane ? null : mustPress ? player : opponent;
    }

    public function spawnHorizon(normalHorizon:Float):Float {
        return Math.max(normalHorizon, Math.max(player ?? 0, opponent ?? 0));
    }

    public function hides(mustPress:Bool, gfLane:Bool, timeUntilNote:Float):Bool {
        var range = forNote(mustPress, gfLane);
        return range != null && timeUntilNote > range;
    }
}
