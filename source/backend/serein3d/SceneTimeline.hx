package backend.serein3d;

/** Stateless beat sampling: pausing, seeking and BPM changes cannot accumulate tween drift. */
class SceneTimeline
{
    public static function sample(keys:Array<Dynamic>, beat:Float, initial:Float):Float
    {
        if (keys == null || keys.length == 0 || !Math.isFinite(beat) || beat < keys[0].beat) return initial;
        var low = 0;
        var high = keys.length;
        while (low < high)
        {
            var middle = (low + high) >> 1;
            if (keys[middle].beat <= beat) low = middle + 1; else high = middle;
        }
        var previous:Dynamic = keys[low - 1];
        if (low == keys.length) return previous.value;
        var next:Dynamic = keys[low];
        var progress:Float = (beat - previous.beat) / (next.beat - previous.beat);
        var fraction = switch (next.ease)
        {
            case 'step': 0.0;
            case 'quadInOut': progress < 0.5 ? 2 * progress * progress : 1 - Math.pow(-2 * progress + 2, 2) / 2;
            case 'cubeInOut': progress < 0.5 ? 4 * progress * progress * progress : 1 - Math.pow(-2 * progress + 2, 3) / 2;
            case 'sineInOut': -(Math.cos(Math.PI * progress) - 1) / 2;
            default: progress;
        };
        return previous.value + (next.value - previous.value) * fraction;
    }
}
