package backend;

import flixel.sound.FlxSound;

/** Keep alignment on the sound itself so skipped files cannot shift the next role.
 * Plain FlxSound objects, including the instrumental, have zero delay. */
class VocalTrack extends FlxSound
{
	public var delayMs(default, null):Float;
	public final role:Int;

	public function new(role:Int, delay:Float = 0)
	{
		super();
		this.role = role;
		setDelay(delay);
	}

	public function setDelay(value:Float):Void
		delayMs = Math.isFinite(value) ? value : 0;
}

/** Every role follows the instrumental clock and its own available length. */
class SongAudioPlayback
{
	public static function unique(tracks:Array<FlxSound>):Array<FlxSound>
	{
		var result:Array<FlxSound> = [];
		if (tracks != null) for (track in tracks) if (track != null && !result.contains(track)) result.push(track);
		return result;
	}

	public static function pause(tracks:Array<FlxSound>):Void for (track in unique(tracks)) track.pause();
	public static function stop(tracks:Array<FlxSound>):Void for (track in unique(tracks)) track.stop();
	public static function setVolume(tracks:Array<FlxSound>, volume:Float):Void for (track in unique(tracks)) track.volume = volume;
	public static function setPitch(tracks:Array<FlxSound>, pitch:Float):Void
	{
		#if FLX_PITCH
		if (!Math.isFinite(pitch) || pitch <= 0) pitch = 1;
		for (track in unique(tracks)) track.pitch = pitch;
		#end
	}

	static inline function localTime(track:FlxSound, master:Float):Float
		return Std.isOfType(track,VocalTrack) ? master - (cast track:VocalTrack).delayMs : master;

	static function seek(track:FlxSound, time:Float, playing:Bool):Void
	{
		track.pause();
		track.looped = false;
		var length = Math.isFinite(track.length) ? Math.max(0, track.length) : 0;
		track.time = Math.max(0, Math.min(time, length));
		if (playing && time >= 0 && time < length) track.play(false, time);
	}

	public static function sync(tracks:Array<FlxSound>, timeMs:Float, playing:Bool, pitch:Float = 1):Void
	{
		if (!Math.isFinite(timeMs)) return;
		var active = unique(tracks);
		setPitch(active, pitch);
		for (track in active)
			seek(track, timeMs < 0 ? 0 : localTime(track, timeMs), playing && timeMs >= 0);
	}

	static inline function drifted(track:FlxSound, time:Float, tolerance:Float):Bool
	{
		if (time < 0 || !Math.isFinite(track.length) || time >= track.length) return track.playing;
		return !track.playing || !Math.isFinite(track.time) || Math.abs(track.time - time) > tolerance;
	}

	public static function needsSync(tracks:Array<FlxSound>, timeMs:Float, tolerance:Float = 40):Bool
	{
		if (tracks == null || !Math.isFinite(timeMs) || timeMs < 0) return false;
		for (track in tracks)
			if (track != null && drifted(track, localTime(track,timeMs), tolerance)) return true;
		return false;
	}

	/** Start delayed voices on the first eligible frame. Leave in-sync voices alone. */
	public static function correctDrift(tracks:Array<FlxSound>, timeMs:Float, pitch:Float, tolerance:Float = 40):Void
	{
		if (tracks == null || !Math.isFinite(timeMs) || timeMs < 0) return;
		for (track in tracks) if (track != null)
		{
			var time = localTime(track, timeMs);
			if (!drifted(track, time, tolerance)) continue;
			#if FLX_PITCH
			track.pitch = Math.isFinite(pitch) && pitch > 0 ? pitch : 1;
			#end
			seek(track, time, true);
		}
	}
}
