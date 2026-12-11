package serein.timing;

class SongClock
{
    /** Audio and chart positions have the same millisecond units. */
    public static function correctDiscontinuity(chart:Float,audio:Float,rate:Float):Float
    {
        if(!Math.isFinite(audio)) return chart;
        if(!Math.isFinite(chart)) return audio;
        var threshold = 1000 * (Math.isFinite(rate) && rate > 0 ? rate : 1);
        return Math.abs(audio-chart) > threshold ? audio : chart;
    }
}
