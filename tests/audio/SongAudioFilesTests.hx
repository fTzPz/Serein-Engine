import backend.audio.SongAudioFiles;
import sys.io.File;
import sys.FileSystem;
using StringTools;

class SongAudioFilesTests
{
	static var checks = 0;
	static function check(value:Bool, message:String):Void
	{
		checks++;
		if (!value) throw message;
	}
	static function put(path:String):Void
	{
		FileSystem.createDirectory(haxe.io.Path.directory(path));
		File.saveContent(path, 'OggS-resolver-fixture');
	}
	static function main():Void
	{
		var roots = ['mods/Active', 'mods/Global', 'mods', 'assets'];
		put('mods/Active/song/mixed/INST.OGG');
		put('mods/Active/song/mixed/vOcAlS.OgG');
		put('mods/Global/songs/mixed/Voices-Player.ogg');
		put('mods/songs/mixed/opponent vocals.ogg');
		var folder = SongAudioFiles.directory('mixed', roots);
		check(folder == 'mods/Active/song/mixed', 'Active singular layout takes priority over lower plural layouts');
		check(SongAudioFiles.find(folder, 'inst').endsWith('/INST.OGG'), 'Case-portable instrumental lookup');
		check(SongAudioFiles.find(folder, 'shared').endsWith('/vOcAlS.OgG'), 'Case-portable common vocals lookup');
		check(SongAudioFiles.find(folder, 'player') == null, 'Missing BF cannot be borrowed from global mod');
		check(SongAudioFiles.find(folder, 'opponent') == null, 'Missing opponent cannot be borrowed from loose mods');
		var selected = SongAudioFiles.selectVocals(SongAudioFiles.find(folder, 'shared'), null, null, null);
		check(selected[0] != null && selected[1] == null && selected[2] == null, 'Shared vocals use exactly one channel');

		put('mods/Active/Songs/Split/Inst.ogg');
		put('mods/Active/Songs/Split/bf vocals.ogg');
		put('mods/Active/Songs/Split/opponent vocals.ogg');
		put('mods/Active/Songs/Split/gf vocals.ogg');
		put('mods/Active/Songs/Split/Vocals.ogg');
		folder = SongAudioFiles.directory('split', roots);
		check(folder == 'mods/Active/Songs/Split', 'Directory components also resolve across case-sensitive platforms');
		var player = SongAudioFiles.find(folder, 'player'), opponent = SongAudioFiles.find(folder, 'opponent');
		var gf = SongAudioFiles.find(folder, 'gf'), shared = SongAudioFiles.find(folder, 'shared');
		check(player.endsWith('/bf vocals.ogg') && opponent.endsWith('/opponent vocals.ogg') && gf.endsWith('/gf vocals.ogg'), 'All three spaced vocal aliases');
		selected = SongAudioFiles.selectVocals(shared, player, opponent, gf);
		check(selected[0] == player && selected[1] == opponent && selected[2] == gf, 'Split vocals exclude the common track');
		selected = SongAudioFiles.selectVocals(shared, player, opponent, null);
		check(selected[0] == player && selected[1] == opponent && selected[2] == null, 'GF stem is optional');
		selected = SongAudioFiles.selectVocals(shared, null, opponent, null);
		check(selected[0] == null && selected[1] == opponent, 'Incomplete split must not add a shared vocal containing the opponent twice');
		selected = SongAudioFiles.selectVocals(shared, shared, opponent, null);
		check(selected[0] == null && selected[1] == opponent, 'Character metadata pointing at the common mix cannot double split vocals');
		selected = SongAudioFiles.selectVocals(shared, player, player, player);
		check(selected[0] == player && selected[1] == null && selected[2] == null, 'Duplicate paths in metadata are played once');

		put('mods/Active/songs/short-names/Inst.ogg');
		put('mods/Active/songs/short-names/BF.ogg');
		put('mods/Active/songs/short-names/Opponent.ogg');
		put('mods/Active/songs/short-names/GF.ogg');
		folder = SongAudioFiles.directory('short-names', roots);
		check(SongAudioFiles.find(folder, 'bf').endsWith('/BF.ogg'), 'BF filename and role alias');
		check(SongAudioFiles.find(folder, 'opponent').endsWith('/Opponent.ogg'), 'Opponent short filename');
		check(SongAudioFiles.find(folder, 'girlfriend').endsWith('/GF.ogg'), 'GF short filename and role alias');
		put('mods/Active/songs/short-names/Voices-Pico.ogg');
		check(SongAudioFiles.find(folder, 'player', 'Pico').endsWith('/Voices-Pico.ogg'), 'Character-defined suffix overrides generic BF');
		check(SongAudioFiles.find(folder, 'player', 'Missing').endsWith('/BF.ogg'), 'Role fallback within the same song directory');
		check(SongAudioFiles.find(folder, 'custom', 'Missing') == null, 'Legacy explicit suffix lookup never guesses another character');
		check(SongAudioFiles.find(folder, 'player', '../Pico') == null, 'Metadata cannot traverse out of the song folder');
		check(SongAudioFiles.directory('../short-names', roots) == null, 'Song path traversal is rejected');
		check(SongAudioFiles.directory('/short-names', roots) == null, 'Absolute song paths are rejected');

		put('mods/Active/songs/legacy/Inst.ogg');
		put('mods/Active/songs/legacy/Voices.ogg');
		put('mods/Active/songs/legacy/Voices-Player.ogg');
		put('mods/Active/songs/legacy/Voices-Opponent.ogg');
		folder = SongAudioFiles.directory('legacy', roots);
		check(SongAudioFiles.find(folder, 'shared').endsWith('/Voices.ogg'), 'Legacy shared Voices.ogg remains supported');
		check(SongAudioFiles.find(folder, 'player').endsWith('/Voices-Player.ogg'), 'Legacy Player filename');
		check(SongAudioFiles.find(folder, 'opponent').endsWith('/Voices-Opponent.ogg'), 'Legacy Opponent filename');

		put('mods/Active/songs/ambiguous/Inst.ogg');
		put('mods/Active/songs/ambiguous/VOCALS.ogg');
		put('mods/Active/songs/ambiguous/vocals.OGG');
		folder = SongAudioFiles.directory('ambiguous', roots);
		check(SongAudioFiles.find(folder, 'shared') == null, 'Ambiguous folded filenames cannot depend on directory ordering');
		put('mods/Active/songs/ambiguous/Vocals.ogg');
		check(SongAudioFiles.find(folder, 'shared').endsWith('/Vocals.ogg'), 'An exact filename takes priority over folded matches');

		put('mods/Other/songs/private-song/Inst.ogg');
		check(SongAudioFiles.directory('private-song', roots) == null, 'Unselected mods are never scanned');
		put('mods/song/loose/Inst.ogg');
		put('mods/song/loose/Vocals.ogg');
		check(SongAudioFiles.directory('loose', roots) == 'mods/song/loose', 'Loose mods/song layout');

		var bundle = ['assets/Songs/Bundle/INST.OGG', 'assets/Songs/Bundle/VoCaLs.OGG'];
		folder = SongAudioFiles.directory('bundle', ['assets'], bundle);
		check(folder == 'assets/Songs/Bundle', 'Packaged Android asset IDs need no filesystem entry');
		check(SongAudioFiles.find(folder, 'inst', null, bundle) == bundle[0], 'Packaged instrumental uses its actual case');
		check(SongAudioFiles.find(folder, 'shared', null, bundle) == bundle[1], 'Packaged vocals use their actual case');
		check(SongAudioFiles.find(folder, 'gf', null, bundle) == null, 'No invented GF asset ID');
		Sys.println('PASS: ' + checks + ' production audio resolver checks');
	}
}
