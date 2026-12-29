package backend;

using StringTools;

typedef SongAudioOptions = {
	@:optional var mode:String;
	@:optional var player:String;
	@:optional var opponent:String;
	@:optional var girlfriend:String;
	@:optional var difficulty:String;
	@:optional var modsAllowed:Bool;
	@:optional var directory:String;
	@:optional var instrumental:String;
	@:optional var mixed:String;
};

typedef SongAudioFolder = {
	var namespace:String;
	var directory:String;
};

/** Paths are kept separate even when a song ships both vocal layouts. */
class SongAudioSelection
{
	public var instrumental:String = null;
	public var mixed:String = null;
	public var player:String = null;
	public var opponent:String = null;
	public var girlfriend:String = null;
	public var mode:String = 'mixed';
	public var directory:String = null;
	public var namespace:String = null;
	public var warnings:Array<String> = [];
	public var extraPlayer:Array<String> = [];
	public var extraOpponent:Array<String> = [];
	public var playerOffset:Float = 0;
	public var opponentOffset:Float = 0;

	/** A converted Psych chart retains timing without a dependency on pack paths. */
	public function applyOffsets(chart:Dynamic):Void
	{
		var data:Dynamic = chart == null ? null : Reflect.field(chart, 'sereinVocalOffsets');
		function read(key:String):Float {
			if (Type.typeof(data) != TObject) return 0;
			var value:Dynamic = Reflect.field(data,key);
			return (Std.isOfType(value,Float) || Std.isOfType(value,Int)) && Math.isFinite(value) ? value : 0;
		}
		playerOffset = read('player');
		opponentOffset = read('opponent');
	}

	/** Indices follow vocalPaths; extra stems stay with their character. */
	public function vocalRole(index:Int):Int
		return index < 3 ? index : (index - 3 < extraPlayer.length ? 0 : 1);

	public function offsetForRole(role:Int):Float
		return role == 0 ? playerOffset : role == 1 ? opponentOffset : 0;

	public var ready(get, never):Bool;
	function get_ready():Bool return instrumental != null;
	public function new() {}
	public function vocalPaths():Array<String>
		return mode == 'mixed' ? [mixed] : [player, opponent, girlfriend].concat(extraPlayer).concat(extraOpponent);
}

/** Filename matching is independent of loading/decoding. The first namespace
 * containing song audio owns the song; an incomplete mod cannot borrow voices
 * or an instrumental from another mod or the bundled song with the same name. */
class SongAudioResolver
{
	/** Compatibility entry point for tools that ask for one role. The complete
	 * song selection still owns every path; no role can fall through to a lower mod. */
	public static function resolve(song:String, role:String, ?characterSuffix:String, modsAllowed:Bool = true):Null<String>
	{
		if (song == null || role == null) return null;
		role = switch (role.toLowerCase().trim())
		{
			case 'inst', 'instrumental': 'instrumental';
			case 'mixed', 'shared', 'voices', 'vocals': 'mixed';
			case 'player', 'bf', 'boyfriend': 'player';
			case 'opponent', 'dad', 'enemy': 'opponent';
			case 'girlfriend', 'gf': 'girlfriend';
			default: return null;
		};
		if (characterSuffix != null && characterSuffix.trim() != '' && safeStem(characterSuffix) == null) return null;
		var options:SongAudioOptions = {modsAllowed:modsAllowed};
		if (characterSuffix != null) Reflect.setField(options, role, characterSuffix);
		var selected = SongAudio.resolve(song, options);
		return Reflect.field(selected, role);
	}

	/** Resolve once for a preview; explicit chart mode wins over automatic layout
	 * detection, and a mixed recording is assigned to only the first channel. */
	public static function vocals(song:String, ?playerSuffix:String, ?opponentSuffix:String,
		?gfSuffix:String, modsAllowed:Bool = true, ?audioMode:String):Array<Null<String>>
	{
		var selected = SongAudio.resolve(song, {modsAllowed:modsAllowed, mode:audioMode,
			player:playerSuffix, opponent:opponentSuffix, girlfriend:gfSuffix});
		return selected.mode == 'mixed' ? [selected.mixed, null, null]
			: [selected.player, selected.opponent, selected.girlfriend];
	}

	public static function mode(value:String):String
		return value == null || !['mixed', 'split'].contains(value.toLowerCase().trim()) ? 'auto' : value.toLowerCase().trim();

	public static function safeSong(value:String):String
	{
		if (value == null) throw 'A song name is required.';
		value = value.trim().replace('\\', '/');
		if (value.length == 0 || value.startsWith('/') || value.indexOf(':') >= 0 || value.indexOf('\x00') >= 0)
			throw 'Invalid song folder: ' + value;
		for (part in value.split('/')) if (part == '' || part == '.' || part == '..') throw 'Invalid song folder: ' + value;
		return value;
	}

	static function safeStem(value:String):String
	{
		if (value == null) return null;
		value = value.trim();
		if (value.length == 0 || value.indexOf('/') >= 0 || value.indexOf('\\') >= 0
			|| value.indexOf(':') >= 0 || value.indexOf('..') >= 0 || value.indexOf('\x00') >= 0) return null;
		if (value.toLowerCase().endsWith('.ogg')) value = value.substr(0, value.length - 4);
		while (value.startsWith('-') || value.startsWith('_')) value = value.substr(1);
		return value.length == 0 ? null : value;
	}

	static function folded(value:String):String
		return ~/[\s_-]+/g.replace(value.toLowerCase(), '');

	static function names(role:String, hint:String, difficulty:String):Array<String>
	{
		var basic:Array<String> = switch (role)
		{
			case 'inst': ['Inst', 'Instrumental'];
			case 'mixed': ['Voices', 'Vocals'];
			case 'player': ['Voices-Player', 'Vocals-Player', 'Voices-BF', 'Vocals-BF', 'BF Vocals', 'BF Voices', 'Voices-Boyfriend', 'Vocals-Boyfriend', 'Boyfriend Vocals', 'Player Vocals', 'BF', 'Player'];
			case 'opponent': ['Voices-Opponent', 'Vocals-Opponent', 'Opponent Vocals', 'Opponent Voices', 'Voices-Dad', 'Vocals-Dad', 'Dad Vocals', 'Opponent'];
			case 'girlfriend': ['Voices-Girlfriend', 'Vocals-Girlfriend', 'Voices-GF', 'Vocals-GF', 'GF Vocals', 'GF Voices', 'Girlfriend Vocals', 'GF'];
			default: [];
		};
		hint = safeStem(hint);
		if (hint != null)
		{
			var custom:Array<String> = role == 'inst' ? ['Inst-' + hint, hint]
				: ['Voices-' + hint, 'Vocals-' + hint, hint + ' Vocals', hint + ' Voices', hint];
			// An explicit generic Voices hint is a mixed track, never a BF/GF stem.
			if (role == 'mixed' || role == 'inst' || !['voices', 'vocals'].contains(folded(hint))) basic = custom.concat(basic);
		}
		difficulty = safeStem(difficulty);
		var result:Array<String> = [];
		for (name in basic)
		{
			if (difficulty != null) result.push(name + '-' + difficulty + '.ogg');
			result.push(name + '.ogg');
		}
		return result;
	}

	static function choose(files:Array<String>, candidates:Array<String>, warnings:Array<String>):String
	{
		for (candidate in candidates)
		{
			for (file in files) if (haxe.io.Path.withoutDirectory(file) == candidate) return file;
			for (normalizer in [(value:String) -> value.toLowerCase(), folded])
			{
				var found:String = null;
				var ambiguous = false;
				for (file in files)
					if (normalizer(haxe.io.Path.withoutDirectory(file)) == normalizer(candidate))
					{
						if (found != null && found != file) { ambiguous = true; break; }
						found = file;
					}
				if (ambiguous)
				{
					var warning = 'Ambiguous audio filenames for ' + candidate + '; use one unambiguous filename.';
					if (!warnings.contains(warning)) warnings.push(warning);
				}
				else if (found != null) return found;
			}
		}
		return null;
	}

	public static function select(folders:Array<SongAudioFolder>, entries:String->Array<String>, ?options:SongAudioOptions):SongAudioSelection
	{
		if (options == null) options = {};
		var requested = mode(options.mode);
		var partial:SongAudioSelection = null;
		var previousNamespace:String = null;
		for (folder in folders)
		{
			if (partial != null && previousNamespace != folder.namespace) return finish(partial, requested);
			previousNamespace = folder.namespace;
			var files = entries(folder.directory).filter(file -> file.toLowerCase().endsWith('.ogg'));
			if (files.length == 0) continue;
			var selected = new SongAudioSelection();
			selected.directory = folder.directory; selected.namespace = folder.namespace;
			selected.instrumental = choose(files, names('inst', options.instrumental, options.difficulty), selected.warnings);
			selected.mixed = choose(files, names('mixed', options.mixed, options.difficulty), selected.warnings);
			selected.player = choose(files, names('player', options.player, options.difficulty), selected.warnings);
			selected.opponent = choose(files, names('opponent', options.opponent, options.difficulty), selected.warnings);
			selected.girlfriend = choose(files, names('girlfriend', options.girlfriend, options.difficulty), selected.warnings);
			// A character suffix cannot assign one physical file to two roles.
			var used:Array<String> = selected.mixed == null ? [] : [selected.mixed];
			for (role in ['player', 'opponent', 'girlfriend'])
			{
				var path:String = Reflect.field(selected, role);
				if (path == null) continue;
				if (used.contains(path))
				{
					selected.warnings.push('The same vocal file matched more than one role; ignored duplicate ' + role + '.');
					Reflect.setField(selected, role, null);
				}
				else used.push(path);
			}
			if (selected.ready) return finish(selected, requested);
			if (partial == null && (selected.mixed != null || used.length > 0 || selected.warnings.length > 0)) partial = selected;
		}
		return finish(partial == null ? new SongAudioSelection() : partial, requested);
	}

	static function finish(result:SongAudioSelection, requested:String):SongAudioSelection
	{
		var split = result.player != null || result.opponent != null || result.girlfriend != null;
		result.mode = requested == 'auto' ? (split ? 'split' : 'mixed') : requested;
		if (!result.ready) result.warnings.push('Inst.ogg is required in the selected song audio folder.');
		if (split && result.mixed != null) result.warnings.push('Both vocal layouts exist; using ' + result.mode + ' only.');
		if (requested == 'mixed' && result.mixed == null) result.warnings.push('Mixed vocal mode is selected, but no Vocals.ogg or Voices.ogg was found.');
		if (requested == 'split' && !split) result.warnings.push('Split vocal mode is selected, but no BF, GF or opponent vocal stem was found.');
		return result;
	}
}
