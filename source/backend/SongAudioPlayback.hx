package backend;

import flixel.sound.FlxSound;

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

	public static function sync(tracks:Array<FlxSound>, timeMs:Float, playing:Bool, pitch:Float = 1):Void
	{
		if (!Math.isFinite(timeMs)) timeMs = 0;
		var time = Math.max(0, timeMs);
		setPitch(tracks, pitch);
		for (track in unique(tracks))
		{
			track.pause();
			track.looped = false;
			track.time = Math.min(time, Math.max(0, track.length));
			// Negative positions are countdown, and a shorter stem stays ended.
			if (playing && timeMs >= 0 && time < track.length) track.play(false, time);
		}
	}

	public static function needsSync(tracks:Array<FlxSound>, timeMs:Float, tolerance:Float = 40):Bool
	{
		if (tracks == null || !Math.isFinite(timeMs) || timeMs < 0) return false;
		// Read-only predicate. Duplicate references cannot change the answer.
		for (track in tracks)
			if (track != null && track.length > 0 && timeMs < track.length && (!track.playing || Math.abs(track.time - timeMs) > tolerance)) return true;
		return false;
	}
}
