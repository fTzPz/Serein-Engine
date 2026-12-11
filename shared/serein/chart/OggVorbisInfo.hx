package serein.chart;

import haxe.io.Bytes;

typedef VorbisInfo = { var sampleRate:Int; var channels:Int; var frames:Float; var durationMs:Float; }

/** Check the complete Ogg page boundaries and decoded size before allocating PCM on a phone. */
class OggVorbisInfo {
    static inline function u32(b:Bytes, p:Int):Float
        return b.get(p) + b.get(p+1) * 256.0 + b.get(p+2) * 65536.0 + b.get(p+3) * 16777216.0;

    public static function inspect(bytes:Bytes):VorbisInfo {
        if (bytes == null || bytes.length < 58) throw 'Select a valid Ogg Vorbis (.ogg) audio file.';
        var p = 0, rate = 0, channels = 0;
        var audioSerial:Float = -1, frames:Float = 0;
        var ended = false;
        while (p < bytes.length) {
            if (p + 27 > bytes.length || bytes.getString(p, 4) != 'OggS' || bytes.get(p+4) != 0)
                throw 'Invalid or truncated Ogg page.';
            var segments = bytes.get(p+26);
            var data = p + 27 + segments;
            if (data > bytes.length) throw 'Truncated Ogg segment table.';
            var size = 0;
            for (i in 0...segments) size += bytes.get(p+27+i);
            if (data + size > bytes.length) throw 'Truncated Ogg audio data.';
            var serial = u32(bytes, p+14);
            if ((bytes.get(p+5) & 2) != 0 && size >= 30 && bytes.get(data) == 1 && bytes.getString(data+1, 6) == 'vorbis') {
                if (audioSerial >= 0) throw 'Chained or multiplexed Vorbis audio is not supported. Export one continuous OGG track.';
                audioSerial = serial;
                channels = bytes.get(data+11);
                rate = Std.int(u32(bytes, data+12));
            }
            if (serial == audioSerial) {
                var lo = u32(bytes, p+6), hi = u32(bytes, p+10);
                if (!(lo == 4294967295.0 && hi == 4294967295.0)) {
                    var granule = hi * 4294967296.0 + lo;
                    if (granule > frames) frames = granule;
                }
                if ((bytes.get(p+5) & 4) != 0) ended = true;
            }
            p = data + size;
        }
        if (audioSerial < 0 || rate < 8000 || rate > 192000 || channels < 1 || channels > 8 || frames <= 0 || !ended)
            throw 'Expected a complete Ogg Vorbis stream (not Opus or an unfinished recording).';
        var duration = frames * 1000 / rate;
        if (duration > 1200000 || frames * channels * 2 > 192 * 1024 * 1024)
            throw 'This track exceeds the generator limit: 20 minutes or 192 MiB of decoded audio. Split it into songs first.';
        return {sampleRate:rate, channels:channels, frames:frames, durationMs:duration};
    }
}
