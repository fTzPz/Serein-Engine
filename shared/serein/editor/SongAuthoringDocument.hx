package serein.editor;

import haxe.Json;
using StringTools;

/** Keeps the source chart and its wrapper intact while editing song settings. */
class SongAuthoringDocument
{
	public static final fields = ['song', 'bpm', 'speed', 'offset', 'stage', 'player1', 'player2', 'gfVersion'];
	final root:Dynamic;
	final song:Dynamic;
	final isV2:Bool;

	public function new(?raw:String)
	{
		root = raw == null ? {
			song: {song: 'New Song', bpm: 100, speed: 1, offset: 0, stage: 'stage', player1: 'bf', player2: 'dad',
				gfVersion: 'gf', needsVoices: true, format: 'psych_v1', notes: [], events: []}
		} : Json.parse(raw);
		if (Type.typeof(root) != TObject) throw 'Choose a Serein or Psych song chart.';
		var child = Reflect.field(root, 'song');
		song = Type.typeof(child) == TObject ? child : root;
		if (!Std.isOfType(song.song, String) || !Std.isOfType(song.notes, Array))
			throw 'Choose a song chart with a name and notes.';
		isV2 = song.format != null && Std.string(song.format).startsWith('psych_v2');
		if (isV2 && song.characters != null && Type.typeof(song.characters) != TObject)
			throw 'Invalid character settings in the chart.';
	}

	public function value(key:String):String
	{
		var value = switch (key)
		{
			case 'player1' | 'player2' | 'gfVersion':
				if (isV2) song.characters == null ? null : Reflect.field(song.characters, characterKey(key));
				else if (key == 'gfVersion' && !Reflect.hasField(song, key)) song.player3;
				else Reflect.field(song, key);
			default: Reflect.field(song, key);
		};
		return value == null ? switch (key)
		{
			case 'bpm': '100'; case 'speed': '1'; case 'offset': '0'; case 'stage': 'stage';
			case 'player1': 'bf'; case 'player2': 'dad'; case 'gfVersion': 'gf'; default: '';
		} : Std.string(value);
	}

	public function needsVoices():Bool return song.needsVoices != false;

	public function apply(values:Map<String, String>, voices:Bool):Void
	{
		final updates:Map<String, Dynamic> = [];
		for (key in fields)
		{
			var text = values.get(key);
			if (text == null) throw 'Missing setting: ' + key;
			text = text.trim();
			switch (key)
			{
				case 'bpm' | 'speed' | 'offset':
					if (!~/^[+-]?(?:[0-9]+\.?[0-9]*|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$/.match(text)) throw 'Enter a number for ' + key + '.';
					var number = Std.parseFloat(text);
					if (!Math.isFinite(number) || (key != 'offset' && number <= 0))
						throw 'Check the value of ' + key + '.';
					updates.set(key, number);
				case 'song':
					if (text == '' || ~/[\\\/:\r\n]/.match(text)) throw 'Enter a song name.';
					updates.set(key, text);
				default:
					if (text == '..' || text == '.' || ~/[\\\/:\r\n]/.match(text)) throw 'Use an asset ID for ' + key + '.';
					updates.set(key, text);
			}
		}
		for (key in fields)
		{
			var next = updates.get(key);
			if (isV2 && (key == 'player1' || key == 'player2' || key == 'gfVersion'))
			{
				if (song.characters == null) song.characters = {};
				Reflect.setField(song.characters, characterKey(key), next);
			}
			else Reflect.setField(song, key, next);
		}
		song.needsVoices = voices;
	}

	public function json():String return Json.stringify(root, null, '\t') + '\n';

	static function characterKey(field:String):String return switch (field)
	{
		case 'player1': 'player'; case 'player2': 'opponent'; default: 'girlfriend';
	};
}
