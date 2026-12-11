package backend.audio;

import backend.AssetFile;
#if sys
import sys.FileSystem;
#end
using StringTools;

/** Filesystem-only audio naming and ownership rules, shared by every song tool. */
class SongAudioFiles
{
	public static function roleName(role:String):String
	{
		if (role == null) return '';
		return switch (role.toLowerCase().trim())
		{
			case 'inst', 'instrumental': 'inst';
			case 'shared', 'voices', 'vocals': 'shared';
			case 'bf', 'boyfriend', 'player': 'player';
			case 'dad', 'enemy', 'opponent': 'opponent';
			case 'gf', 'girlfriend': 'gf';
			case 'custom': 'custom';
			default: '';
		}
	}

	/** Only a single filename component is accepted; chart metadata cannot escape a song. */
	public static function safeComponent(value:String):Bool
	{
		return value != null && value.length > 0 && value != '.' && value != '..'
			&& value.indexOf('/') < 0 && value.indexOf('\\') < 0 && value.indexOf(':') < 0
			&& value.indexOf('\x00') < 0;
	}

	public static function names(role:String, ?characterSuffix:String):Array<String>
	{
		role = roleName(role);
		if (role == '') return [];
		var result:Array<String> = [];
		if (role != 'inst' && role != 'shared' && characterSuffix != null && characterSuffix.trim() != '')
		{
			var suffix = characterSuffix.trim();
			if (!safeComponent(suffix)) return [];
			if (suffix.toLowerCase().endsWith('.ogg')) suffix = suffix.substr(0, suffix.length - 4);
			if (!safeComponent(suffix)) return [];
			if (suffix.toLowerCase().startsWith('voices-') || suffix.toLowerCase().startsWith('vocals-'))
				result.push(suffix + '.ogg');
			result = result.concat(['Voices-' + suffix + '.ogg', 'Vocals-' + suffix + '.ogg',
				suffix + '.ogg', suffix + ' vocals.ogg', suffix + '-vocals.ogg', suffix + '_vocals.ogg']);
		}
		result = result.concat(switch (role)
		{
			case 'inst': ['Inst.ogg'];
			case 'shared': ['Vocals.ogg', 'Voices.ogg'];
			case 'player': ['bf vocals.ogg', 'BF.ogg', 'Voices-Player.ogg', 'Vocals-Player.ogg',
				'Voices-BF.ogg', 'Vocals-BF.ogg', 'BF-Vocals.ogg', 'BF_Vocals.ogg',
				'Player.ogg', 'player vocals.ogg', 'Voices_Player.ogg', 'Vocals_Player.ogg'];
			case 'opponent': ['opponent vocals.ogg', 'Opponent.ogg', 'Voices-Opponent.ogg', 'Vocals-Opponent.ogg',
				'Opponent-Vocals.ogg', 'Opponent_Vocals.ogg', 'Voices_Opponent.ogg', 'Vocals_Opponent.ogg'];
			case 'gf': ['gf vocals.ogg', 'GF.ogg', 'Voices-GF.ogg', 'Vocals-GF.ogg',
				'Voices-Girlfriend.ogg', 'Vocals-Girlfriend.ogg', 'GF-Vocals.ogg', 'GF_Vocals.ogg'];
			default: [];
		});
		var unique:Array<String> = [];
		for (name in result) if (!unique.contains(name)) unique.push(name);
		return unique;
	}

	/**
	 * Select one song directory before looking for individual tracks. All aliases in
	 * an active mod beat every alias in a lower-priority mod or the bundled game.
	 * A partially supplied song never borrows vocals from a different mod.
	 */
	public static function directory(song:String, roots:Array<String>, ?bundledFiles:Array<String>):Null<String>
	{
		if (!safeComponent(song)) return null;
		if (bundledFiles == null) bundledFiles = [];
		for (root in roots)
		{
			if (root == null || root.length == 0) continue;
			for (layout in ['songs', 'song'])
			{
				#if sys
				try
				{
					var folder = AssetFile.find(root, layout + '/' + song);
					if (folder != null && FileSystem.isDirectory(folder))
						for (name in FileSystem.readDirectory(folder))
							if (name.toLowerCase().endsWith('.ogg') && !FileSystem.isDirectory(folder + '/' + name))
								return folder;
				}
				catch (_:Dynamic) {}
				#end
				var expected = trimSlash(root) + '/' + layout + '/' + song;
				var matching:Array<String> = [];
				for (file in bundledFiles)
				{
					var slash = file.lastIndexOf('/');
					if (slash < 0 || !file.toLowerCase().endsWith('.ogg')) continue;
					var folder = file.substr(0, slash);
					if (folder == expected) return expected;
					if (folder.toLowerCase() == expected.toLowerCase() && !matching.contains(folder)) matching.push(folder);
				}
				if (matching.length == 1) return matching[0];
			}
		}
		return null;
	}

	public static function find(folder:String, role:String, ?characterSuffix:String, ?bundledFiles:Array<String>):Null<String>
	{
		if (folder == null) return null;
		if (bundledFiles == null) bundledFiles = [];
		for (name in names(role, characterSuffix))
		{
			#if sys
			try
			{
				var file = AssetFile.find(folder, name);
				if (file != null && !FileSystem.isDirectory(file)) return file;
			}
			catch (_:Dynamic) {}
			#end
			var expected = trimSlash(folder) + '/' + name;
			if (bundledFiles.contains(expected)) return expected;
			var match:String = null;
			var ambiguous = false;
			for (file in bundledFiles)
				if (file.toLowerCase() == expected.toLowerCase())
				{
					if (match != null && match != file) { ambiguous = true; break; }
					match = file;
				}
			if (!ambiguous && match != null) return match;
		}
		return null;
	}

	/** Shared vocals belong to one channel; a split layout never mixes in the shared file. */
	public static function selectVocals(shared:Null<String>, player:Null<String>, opponent:Null<String>, gf:Null<String>):Array<Null<String>>
	{
		var tracks:Array<Null<String>> = [player, opponent, gf];
		var hasSplit = false;
		for (track in tracks) if (track != null && track != shared) hasSplit = true;
		if (!hasSplit && shared != null) return [shared, null, null];
		// An explicit character suffix may itself point to Vocals.ogg/Voices.ogg.
		// It is still the common mix and must not be layered over split stems.
		if (hasSplit && shared != null)
			for (i in 0...tracks.length) if (tracks[i] == shared) tracks[i] = null;
		var seen:Array<String> = [];
		for (i in 0...tracks.length)
		{
			var path = tracks[i];
			if (path == null) continue;
			if (seen.contains(path)) tracks[i] = null;
			else seen.push(path);
		}
		return tracks;
	}

	static function trimSlash(value:String):String
	{
		while (value.endsWith('/')) value = value.substr(0, value.length - 1);
		return value;
	}
}
