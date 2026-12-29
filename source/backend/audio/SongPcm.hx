package backend.audio;

import lime.media.AudioBuffer;
import haxe.io.Bytes;

/** The MiniAudio backend exposes typed samples, stock Lime exposes bytes. */
class SongPcm
{
	public static function bytes(buffer:AudioBuffer):Bytes
	{
		if (buffer == null || buffer.data == null) return null;
		#if lime_miniaudio
		var view = buffer.data;
		var raw:Bytes = view.buffer;
		if (view.byteOffset == 0 && view.byteLength == raw.length) return raw;
		return raw.sub(view.byteOffset, view.byteLength);
		#else
		return buffer.data.toBytes();
		#end
	}

	/** Reduce interleaved signed PCM to positive/negative peaks for each row.
	 * Keep silence outside the recording so delayed stems line up with notes. */
	public static function peaks(buffer:AudioBuffer, pcm:Bytes, start:Float, end:Float, gain:Float,
			?out:Array<Array<Array<Float>>>, ?steps:Float):Array<Array<Array<Float>>>
	{
		if (out == null) out = [[[], []], [[], []]];
		if (steps == null) steps = 1280;
		if (buffer == null || pcm == null || buffer.bitsPerSample != 16 || buffer.channels <= 0
			|| buffer.sampleRate <= 0 || !Math.isFinite(start) || !Math.isFinite(end) || end <= start
			|| !Math.isFinite(steps) || steps <= 0 || !Math.isFinite(gain)) return out;
		var rows = Std.int(Math.max(1, Math.min(16384, steps)));
		var stride = buffer.channels * 2;
		var frames = Std.int(pcm.length / stride);
		var first = start * buffer.sampleRate / 1000;
		var perRow = (end - start) * buffer.sampleRate / (1000.0 * rows);
		if (!Math.isFinite(first) || !Math.isFinite(perRow)) return out;
		for (row in 0...rows)
		{
			var begin = Std.int(Math.max(0, Math.min(frames, first + perRow * row)));
			var limit = Std.int(Math.max(0, Math.min(frames, first + perRow * (row + 1))));
			for (channel in 0...2)
			{
				var low = 0;
				var high = 0;
				var offset = buffer.channels == 1 ? 0 : 2 * channel;
				for (frame in begin...limit)
				{
					var value = pcm.getUInt16(frame * stride + offset);
					if (value >= 32768) value -= 65536;
					if (value < low) low = value;
					if (value > high) high = value;
				}
				accumulate(out[channel][0], row, -low * gain / 65536.0);
				accumulate(out[channel][1], row, high * gain / 65536.0);
			}
		}
		return out;
	}

	static inline function accumulate(values:Array<Float>, row:Int, value:Float):Void
	{
		if (row == values.length) values.push(value);
		else values[row] += value;
	}
}
