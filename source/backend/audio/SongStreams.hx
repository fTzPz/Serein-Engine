package backend.audio;

import openfl.media.Sound;
import flixel.sound.FlxSound;

/** A file decoder has one cursor. Only its owning play session may reuse or close it.
 * Packaged Android assets and editor waveforms keep the buffered loader. */
@:access(flixel.sound.FlxSound)
@:access(openfl.media.SoundChannel)
class SongStreams
{
	#if (lime_miniaudio && sys)
	final owned:Array<Sound> = [];
	#end

	public function new() {}

	public function load(path:String, ?role:String):Sound
	{
		if (path == null || path == '') return null;
		#if (lime_miniaudio && sys)
		var prefs = backend.ClientPrefs.data;
		var stream = backend.codename.CodenameCompat.active
			? (role == 'inst' ? prefs.codenameStreamedMusic : prefs.codenameStreamedVocals)
			: prefs.streamSongAudio;
		if (stream)
		{
			var buffer:lime.media.AudioBuffer = null;
			try
			{
				if (sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path))
				{
					buffer = lime.media.AudioBuffer.fromFile(path, true);
					if (buffer != null && buffer.isValid())
					{
						var sound = Sound.fromAudioBuffer(buffer);
						if (sound != null && sound.length > 0)
						{
							owned.push(sound);
							return sound;
						}
					}
				}
			}
			catch (error:Dynamic) trace('[MiniAudio] Buffered fallback for ' + path + ' / ' + error);
			if (buffer != null) buffer.dispose();
		}
		#end
		return backend.SongAudio.load(path, role);
	}

	#if lime_miniaudio
	public static function sourceOf(sound:FlxSound):lime.media.AudioSource
		return sound == null || !sound.playing || sound._channel == null ? null : sound._channel.__audioSource;
	#end

	public function dispose():Void
	{
		#if (lime_miniaudio && sys)
		var music = flixel.FlxG.sound.music;
		if (music != null && owned.contains(music._sound)) music.stop();
		for (sound in owned) sound.close();
		owned.resize(0);
		#end
	}
}
