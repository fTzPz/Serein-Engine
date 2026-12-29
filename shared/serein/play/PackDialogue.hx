package serein.play;

using StringTools;

/** Select the exact speaker script for the active mix. Read text, never execute a conversation class. */
class PackDialogue {
	public static function key(song:String,variation:String,cursing:Bool):String {
		if (variation == 'pico' && (song=='senpai' || song=='roses')) song += '-pico';
		else if (variation != '' || !['senpai','roses','thorns'].contains(song)) return null;
		return song.startsWith('roses') && !cursing ? song+'-censored' : song;
	}

	public static function read(data:Dynamic):Array<String> {
		var lines:Array<String> = [];
		if (data == null || !Std.isOfType(data.dialogue,Array)) return lines;
		for (entry in (cast data.dialogue:Array<Dynamic>)) {
			if (!serein.converter.VSliceEventPayload.object(entry)) continue;
			var speaker:Dynamic = entry.speaker ?? entry.portrait;
			if (!Std.isOfType(speaker,String)) continue;
			var pages:Array<Dynamic> = Std.isOfType(entry.text,Array) ? entry.text : [entry.text];
			var role = switch (speaker) {
				case 'bf-pixel','bf': 'bf';
				case 'senpai','senpai-pixel','senpai-angry','senpai-bwuh','spirit': 'dad';
				case 'pico-pixel': 'pico';
				case 'nene-pixel': 'nene';
				case 'gf','gf-pixel': 'gf';
				default: 'other';
			};
			for (page in pages) if (Std.isOfType(page,String) && StringTools.trim(page) != '')
				lines.push(':' + role + ':' + StringTools.trim(page));
		}
		return lines;
	}
}
