package serein.editor;

import haxe.Json;
using StringTools;

typedef SereinIntroVideo =
{
	var version:Int;
	var clip:String;
	var skippable:Bool;
	var storyOnly:Bool;
}

/** A per-song video configuration stored alongside the song's charts. */
class SereinCutsceneIntro
{
	public static inline final FILE_NAME = 'intro-video.json';
	public static inline final ENDING_FILE_NAME = 'ending-video.json';

	public static function make(clip:String, skippable:Bool, storyOnly:Bool):SereinIntroVideo
	{
		clip = clip == null ? '' : clip.trim();
		if (!~/^[A-Za-z0-9][A-Za-z0-9_-]*(?:\/[A-Za-z0-9][A-Za-z0-9_-]*)*(?:\.(?:mp4|mkv|webm))?$/i.match(clip))
			throw 'Enter a relative video asset ID. Supported extensions are MP4, MKV and WebM.';
		return {version: 1, clip: clip, skippable: skippable, storyOnly: storyOnly};
	}

	public static function read(raw:String):SereinIntroVideo
	{
		var value:Dynamic = Json.parse(raw);
		if (Type.typeof(value) != TObject || value.version != 1 || !Std.isOfType(value.clip, String)
			|| !Std.isOfType(value.skippable, Bool) || !Std.isOfType(value.storyOnly, Bool))
			throw 'Invalid cutscene video configuration.';
		return make(value.clip, value.skippable, value.storyOnly);
	}

	public static function write(value:SereinIntroVideo):String return Json.stringify(value, null, '\t') + '\n';

	public static function fileName(clip:String):String
		return clip != null && ~/\.(?:mp4|mkv|webm)$/i.match(clip) ? clip : clip + '.mp4';
}
