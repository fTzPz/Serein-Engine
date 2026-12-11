package serein.chart;

import haxe.io.Bytes;

typedef AudioFeatures = {
    var durationMs:Float;
    var hopMs:Float;
    var rms:Array<Float>;
    var flux:Array<Float>;
    var brightness:Array<Float>;
}

/** Linear-time, deterministic analysis of decoded PCM. No random notes or fixed song length. */
class AudioAnalysis {
    public static function fromPcm(bytes:Bytes, sampleRate:Int, channels:Int, bitsPerSample:Int,
        ?cancelled:Void->Bool, ?progress:Float->Void):AudioFeatures {
        if (bytes == null || bytes.length == 0) throw 'The audio decoder returned no samples.';
        if (sampleRate < 8000 || sampleRate > 192000 || channels < 1 || channels > 8)
            throw 'Unsupported sample rate or channel count.';
        if (bitsPerSample != 8 && bitsPerSample != 16)
            throw 'Expected 8-bit or 16-bit decoded PCM, got ' + bitsPerSample + '.';
        var sampleBytes = Std.int(bitsPerSample / 8);
        var frameBytes = channels * sampleBytes;
        if (bytes.length % frameBytes != 0) throw 'The decoded PCM ends inside an audio frame.';
        var frames = Std.int(bytes.length / frameBytes);
        var hop = Std.int(Math.max(1, Math.round(sampleRate * 0.01)));
        var count = Std.int(Math.ceil(frames / hop));
        var result:AudioFeatures = {durationMs:frames * 1000.0 / sampleRate, hopMs:hop * 1000.0 / sampleRate,
            rms:[], flux:[], brightness:[]};
        var low = [for (_ in 0...channels) 0.0];
        var mid = [for (_ in 0...channels) 0.0];
        var lowAlpha = 1 - Math.exp(-2 * Math.PI * 250 / sampleRate);
        var midAlpha = 1 - Math.exp(-2 * Math.PI * 2200 / sampleRate);
        var previous = [0.0, 0.0, 0.0];
        for (window in 0...count) {
            if (window % 32 == 0) {
                if (cancelled != null && cancelled()) throw 'Generation cancelled.';
                if (progress != null) progress(window / count);
            }
            var start = window * hop;
            var end = Std.int(Math.min(frames, start + hop));
            var energy = 0.0, bass = 0.0, body = 0.0, treble = 0.0;
            for (frame in start...end) for (channel in 0...channels) {
                var p = frame * frameBytes + channel * sampleBytes;
                var sample:Float;
                if (sampleBytes == 1) sample = (bytes.get(p) - 128) / 128.0;
                else {
                    var value = bytes.get(p) | (bytes.get(p + 1) << 8);
                    sample = (value >= 32768 ? value - 65536 : value) / 32768.0;
                }
                // Per-channel energies preserve anti-phase stereo instead of cancelling it in a mono mix.
                low[channel] += lowAlpha * (sample - low[channel]);
                mid[channel] += midAlpha * (sample - mid[channel]);
                var band = mid[channel] - low[channel];
                var high = sample - mid[channel];
                energy += sample * sample;
                bass += low[channel] * low[channel];
                body += band * band;
                treble += high * high;
            }
            var divisor = (end - start) * channels;
            var e = Math.sqrt(energy / divisor);
            var bands = [Math.sqrt(bass / divisor), Math.sqrt(body / divisor), Math.sqrt(treble / divisor)];
            var onset = 0.0;
            for (i in 0...3) {
                onset += Math.max(0, bands[i] - previous[i]) * (i == 0 ? 0.6 : 1.0);
                previous[i] = bands[i];
            }
            result.rms.push(e);
            result.flux.push(onset);
            result.brightness.push(e > 0.000001 ? Math.min(1, (bands[1] * 0.35 + bands[2]) / e) : 0);
        }
        if (progress != null) progress(1);
        return result;
    }
}
