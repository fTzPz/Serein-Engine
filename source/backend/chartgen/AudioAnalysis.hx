package backend.chartgen;

import haxe.io.Bytes;

typedef AudioOnset = {
    var time:Float;
    var end:Float;
    var strength:Float;
    var tone:Float;
}

typedef AudioFeatures = {
    var duration:Float;
    var hopMs:Float;
    var energy:Array<Float>;
    var novelty:Array<Float>;
    var tone:Array<Float>;
    var onsets:Array<AudioOnset>;
    var peak:Float;
}

typedef TempoEstimate = {
    var bpm:Float;
    var offset:Float;
    var confidence:Float;
}

/** Local audio analysis for generated draft charts. No network or ML model.
 * Windows and Android use the same PCM16 path supplied by Lime's OGG decoder.
 * A fixed analysis rate makes thresholds independent of the input sample rate. */
class AudioAnalysis
{
    public static inline var RATE:Int = 11025;
    public static inline var WINDOW:Int = 512;
    public static inline var HOP:Int = 128;
    public static inline var MAX_SECONDS:Int = 900;
    public static inline var MAX_DECODED_BYTES:Int = 201326592;

    /** Inspect page lengths and the final Vorbis granule before allocating PCM.
     * The real decoder remains responsible for codec/CRC validation. */
    public static function inspectOgg(bytes:Bytes):{sampleRate:Int, channels:Int, duration:Float}
    {
        if (bytes == null || bytes.length < 58 || bytes.getString(0, 4) != 'OggS')
            throw 'Choose an OGG Vorbis audio file.';
        var identification = -1;
        for (i in 0...Std.int(Math.min(bytes.length - 7, 65536)))
            if (bytes.get(i) == 1 && bytes.getString(i + 1, 6) == 'vorbis') { identification = i; break; }
        if (identification < 0 || identification + 30 > bytes.length)
            throw 'The file is not OGG Vorbis (Opus and video streams are not supported).';
        var channels = bytes.get(identification + 11);
        var sampleRate = Std.int(u32(bytes, identification + 12));
        if (channels < 1 || channels > 8 || sampleRate < 8000 || sampleRate > 192000)
            throw 'Unsupported OGG sample rate or channel count.';
        var cursor = 0, serial = u32(bytes, 14), granule:Float = 0;
        while (cursor < bytes.length)
        {
            if (cursor + 27 > bytes.length || bytes.getString(cursor, 4) != 'OggS' || bytes.get(cursor + 4) != 0)
                throw 'The OGG file is truncated or has an invalid page.';
            if (u32(bytes, cursor + 14) != serial) throw 'Use a single Vorbis stream per audio file.';
            var segments = bytes.get(cursor + 26);
            if (cursor + 27 + segments > bytes.length) throw 'The OGG page header is truncated.';
            var body = 0;
            for (i in 0...segments) body += bytes.get(cursor + 27 + i);
            var low = u32(bytes, cursor + 6), high = u32(bytes, cursor + 10);
            if (low != 4294967295.0 || high != 4294967295.0)
                granule = Math.max(granule, high * 4294967296.0 + low);
            cursor += 27 + segments + body;
            if (cursor > bytes.length) throw 'The OGG page body is truncated.';
        }
        var duration = granule / sampleRate;
        if (!Math.isFinite(duration) || duration <= 0) throw 'The OGG file has no readable audio duration.';
        if (duration > MAX_SECONDS) throw 'Chart generation supports audio up to 15 minutes.';
        if (granule * channels * 2 > MAX_DECODED_BYTES)
            throw 'This audio needs too much decoded memory. Export it at 44.1 kHz or shorten it.';
        return {sampleRate:sampleRate, channels:channels, duration:duration};
    }

    static function u32(bytes:Bytes, at:Int):Float
        return bytes.get(at) + bytes.get(at + 1) * 256.0 + bytes.get(at + 2) * 65536.0 + bytes.get(at + 3) * 16777216.0;

    public static function analyze(bytes:Bytes, sampleRate:Int, channels:Int, sensitivity:Float = 0.6,
        ?cancelled:Void->Bool, ?progress:Float->Void):AudioFeatures
    {
        if (bytes == null || channels < 1 || channels > 8 || sampleRate < 8000 || sampleRate > 192000
            || bytes.length < channels * 2 || bytes.length % (channels * 2) != 0)
            throw 'Audio analysis requires complete interleaved PCM16 samples.';
        var sourceFrames = Std.int(bytes.length / (channels * 2));
        var duration = sourceFrames / sampleRate * 1000;
        if (duration > MAX_SECONDS * 1000 || bytes.length > MAX_DECODED_BYTES) throw 'Decoded audio exceeds the generator memory/duration limit.';
        sensitivity = Math.max(0, Math.min(1, sensitivity));
        var count = Std.int(Math.ceil(sourceFrames / sampleRate * RATE / HOP));
        var real = [for (_ in 0...WINDOW) 0.0], imaginary = real.copy();
        var previous = [for (_ in 0...Std.int(WINDOW / 2)) 0.0];
        var window = [for (i in 0...WINDOW) 0.5 - 0.5 * Math.cos(2 * Math.PI * i / (WINDOW - 1))];
        var features:AudioFeatures = {duration:duration, hopMs:HOP / RATE * 1000,
            energy:[], novelty:[], tone:[], onsets:[], peak:0};
        var ratio = sampleRate / RATE;
        // Box averaging suppresses aliasing when downsampling the native PCM.
        var average = Std.int(Math.max(1, Math.floor(ratio)));
        var fft = new AnalysisFFT(WINDOW);
        for (frame in 0...count)
        {
            if (frame % 128 == 0)
            {
                if (cancelled != null && cancelled()) throw 'Generation cancelled.';
                if (progress != null) progress(frame / Math.max(1, count));
            }
            var energy:Float = 0, selectedChannel = 0;
            if (channels > 1)
            {
                var channelEnergy = [for (_ in 0...channels) 0.0];
                for (probe in 0...64)
                {
                    var at = Std.int((frame * HOP + probe * WINDOW / 64 - WINDOW / 2) * ratio);
                    if (at < 0 || at >= sourceFrames) continue;
                    for (channel in 0...channels)
                    {
                        var raw = bytes.getUInt16((at * channels + channel) * 2);
                        if (raw >= 32768) raw -= 65536;
                        channelEnergy[channel] += raw * 1.0 * raw;
                    }
                }
                for (channel in 1...channels)
                    if (channelEnergy[channel] > channelEnergy[selectedChannel]) selectedChannel = channel;
            }
            for (j in 0...WINDOW)
            {
                var source = Std.int((frame * HOP + j - WINDOW / 2) * ratio);
                var sample:Float = 0, samples = 0;
                for (shift in 0...average)
                {
                    var index = source + shift;
                    if (index < 0 || index >= sourceFrames) continue;
                    // A dominant channel avoids cancelling opposite-phase stereo vocals.
                    var value = bytes.getUInt16((index * channels + selectedChannel) * 2);
                    if (value >= 32768) value -= 65536;
                    sample += value / 32768;
                    samples++;
                }
                if (samples > 0) sample /= samples;
                energy += sample * sample;
                real[j] = sample * window[j]; imaginary[j] = 0;
            }
            var rms = Math.sqrt(energy / WINDOW);
            features.energy.push(rms); features.peak = Math.max(features.peak, rms);
            fft.transform(real, imaginary);
            var flux:Float = 0, toneNumerator:Float = 0, toneWeight:Float = 0;
            for (bin in 3...Std.int(WINDOW / 2))
            {
                var magnitude = Math.sqrt(real[bin] * real[bin] + imaginary[bin] * imaginary[bin]) / WINDOW;
                var compressed = Math.log(1 + magnitude * 1000);
                flux += Math.max(0, compressed - previous[bin]);
                previous[bin] = compressed;
                var frequency = bin * RATE / WINDOW;
                if (frequency >= 80 && frequency <= 2400)
                {
                    toneNumerator += frequency * magnitude;
                    toneWeight += magnitude;
                }
            }
            features.novelty.push(flux);
            features.tone.push(toneWeight > 0.00001 ? toneNumerator / toneWeight : 0);
        }
        detect(features, sensitivity);
        if (progress != null) progress(1);
        return features;
    }

    static function detect(features:AudioFeatures, sensitivity:Float):Void
    {
        var flux = features.novelty, count = flux.length;
        if (features.peak < 0.0002 || count < 3) return;
        var smoothed = [for (i in 0...count) (flux[Std.int(Math.max(0, i - 1))] + flux[i] * 2
            + flux[Std.int(Math.min(count - 1, i + 1))]) / 4];
        features.novelty = smoothed;
        var maximum:Float = 0;
        for (value in smoothed) maximum = Math.max(maximum, value);
        var energyFloor = Math.max(0.00015, features.peak * (0.018 + (1 - sensitivity) * 0.04));
        var lastFrame = -1000;
        for (i in 1...count - 1)
        {
            if (features.energy[i] < energyFloor || smoothed[i] < smoothed[i - 1] || smoothed[i] <= smoothed[i + 1]) continue;
            var values:Array<Float> = [];
            for (j in Std.int(Math.max(0, i - 12))...Std.int(Math.min(count, i + 13))) values.push(smoothed[j]);
            var baseline = percentile(values, 0.5);
            var deviations = [for (value in values) Math.abs(value - baseline)];
            var threshold = baseline + (1.1 + (1 - sensitivity) * 2) * percentile(deviations, 0.5) + maximum * 0.008;
            if (smoothed[i] <= threshold || smoothed[i] < maximum * (0.018 + (1 - sensitivity) * 0.045)) continue;
            var onset:AudioOnset = {time:Math.max(0, i * features.hopMs), end:0,
                strength:smoothed[i] / Math.max(0.00001, maximum), tone:features.tone[i]};
            if ((i - lastFrame) * features.hopMs < 65 && features.onsets.length > 0)
            {
                if (features.onsets[features.onsets.length - 1].strength >= onset.strength) continue;
                features.onsets.pop();
            }
            features.onsets.push(onset); lastFrame = i;
        }
        for (index in 0...features.onsets.length)
        {
            var onset = features.onsets[index];
            var first = Std.int(onset.time / features.hopMs);
            var limit = index + 1 < features.onsets.length ? features.onsets[index + 1].time - 24 : features.duration;
            var release = Math.max(energyFloor, features.energy[Std.int(Math.min(count - 1, first))] * 0.23);
            var silent = 0, finish = first;
            while (finish < count && finish * features.hopMs < limit)
            {
                silent = features.energy[finish] < release ? silent + 1 : 0;
                if (silent >= 3) { finish -= 2; break; }
                finish++;
            }
            onset.end = Math.max(onset.time, Math.min(limit, finish * features.hopMs));
        }
    }

    public static function percentile(values:Array<Float>, quantile:Float):Float
    {
        if (values.length == 0) return 0;
        var sorted = values.copy();
        sorted.sort((a, b) -> a < b ? -1 : a > b ? 1 : 0);
        return sorted[Std.int(Math.max(0, Math.min(sorted.length - 1, Math.floor((sorted.length - 1) * quantile))))];
    }

    /** Autocorrelation offers a tempo estimate; the editor keeps manual BPM.
     * A weak estimate is surfaced as low confidence, never as a known tempo. */
    public static function estimateTempo(features:AudioFeatures):TempoEstimate
    {
        var envelope = features.novelty;
        if (features.onsets.length < 4 || features.peak < 0.0002) return {bpm:120, offset:0, confidence:0};
        var best = 120.0, bestScore = 0.0, runnerUp = 0.0;
        var scores:Array<{bpm:Float, score:Float}> = [];
        for (bpm in 60...241)
        {
            var lag = Std.int(Math.round(60000 / bpm / features.hopMs));
            var cross:Float = 0, left:Float = 0, right:Float = 0;
            for (i in lag...envelope.length)
            {
                cross += envelope[i] * envelope[i - lag];
                left += envelope[i] * envelope[i]; right += envelope[i - lag] * envelope[i - lag];
            }
            var score = left > 0 && right > 0 ? cross / Math.sqrt(left * right) : 0;
            // Mild prior breaks exact half/double-time ties, not strong evidence.
            score *= 0.94 + 0.06 * Math.exp(-Math.pow((bpm - 125) / 65, 2));
            scores.push({bpm:bpm, score:score});
            if (score > bestScore) { bestScore = score; best = bpm; }
        }
        for (value in scores) if (Math.abs(value.bpm - best) > 8) runnerUp = Math.max(runnerUp, value.score);
        var beat = 60000 / best, phase:Float = 0, phaseScore:Float = -1;
        for (step in 0...64)
        {
            var candidate = step * beat / 64, score:Float = 0;
            for (onset in features.onsets)
            {
                var distance = Math.abs(onset.time - candidate - Math.round((onset.time - candidate) / beat) * beat);
                score += onset.strength * Math.exp(-Math.pow(distance / 35, 2));
            }
            if (score > phaseScore) { phase = candidate; phaseScore = score; }
        }
        return {bpm:best, offset:Math.round(phase),
            confidence:Math.max(0, Math.min(1, bestScore * 0.7 + Math.max(0, bestScore - runnerUp) * 1.5))};
    }
}

private class AnalysisFFT
{
    var size:Int;
    var reverse:Array<Int>;
    var cosine:Array<Float>;
    var sine:Array<Float>;
    public function new(size:Int)
    {
        this.size = size;
        var bits = Std.int(Math.round(Math.log(size) / Math.log(2)));
        reverse = [];
        for (i in 0...size)
        {
            var value = i, flipped = 0;
            for (_ in 0...bits) { flipped = (flipped << 1) | (value & 1); value >>= 1; }
            reverse.push(flipped);
        }
        cosine = [for (i in 0...Std.int(size / 2)) Math.cos(-2 * Math.PI * i / size)];
        sine = [for (i in 0...Std.int(size / 2)) Math.sin(-2 * Math.PI * i / size)];
    }
    public function transform(real:Array<Float>, imaginary:Array<Float>):Void
    {
        for (i in 0...size) if (reverse[i] > i)
        {
            var other = reverse[i], value = real[i]; real[i] = real[other]; real[other] = value;
            value = imaginary[i]; imaginary[i] = imaginary[other]; imaginary[other] = value;
        }
        var length = 2;
        while (length <= size)
        {
            var half = length >> 1, stride = Std.int(size / length), start = 0;
            while (start < size)
            {
                for (i in 0...half)
                {
                    var a = start + i, b = a + half, k = i * stride;
                    var r = real[b] * cosine[k] - imaginary[b] * sine[k];
                    var im = real[b] * sine[k] + imaginary[b] * cosine[k];
                    real[b] = real[a] - r; imaginary[b] = imaginary[a] - im;
                    real[a] += r; imaginary[a] += im;
                }
                start += length;
            }
            length <<= 1;
        }
    }
}
