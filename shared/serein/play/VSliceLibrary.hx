package serein.play;

import serein.converter.ChartConverter;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
using StringTools;

typedef NativeMix = {
	var id:String;
	var owner:String;
	var variation:String;
	var player:String;
	var metadata:Dynamic;
	var chartPath:String;
	var difficulties:Array<String>;
	var instrumental:String;
	@:optional var instrumentalId:String;
	var playerVoices:Array<String>;
	var opponentVoices:Array<String>;
	var mixed:String;
}

typedef NativeSongRow = {
	var id:String;
	var mixes:Array<NativeMix>;
}

/** Read-only, pack-local discovery. No scripts, chart rewrites or cross-pack fallback. */
class VSliceLibrary {
	public var issues:Array<String> = [];
	public var songs:Array<NativeSongRow> = [];
	final exists:String->Bool;

	public function new(?isFile:String->Bool) {
		exists = isFile != null ? isFile : path -> FileSystem.exists(path) && !FileSystem.isDirectory(path);
	}

	static function idOk(id:String):Bool
		return id != null && ~/^[a-zA-Z0-9][a-zA-Z0-9_.-]*$/.match(id) && !id.contains('..');

	static function names(dir:String):Array<String> {
		if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return [];
		var files = FileSystem.readDirectory(dir);
		files.sort(Reflect.compare);
		return files;
	}

	static function read(path:String):Dynamic {
		if (FileSystem.stat(path).size > 64 * 1024 * 1024) throw 'File exceeds 64 MiB: ' + path;
		return ChartConverter.parse(File.getContent(path));
	}

	public function scan(root:String, owner:String):Void {
		var found:Map<String, NativeSongRow> = [];
		for (layout in ['gameplay/songs','data/songs','songs']) {
			var base = Path.join([root,layout]);
			var entries:Array<String>;
			try entries = names(base) catch (e:Dynamic) { issues.push('$base: $e'); continue; }
			for (id in entries) {
				if (!idOk(id)) continue;
				var dir = Path.join([base,id]);
				try {
					var prefix = id + '-metadata';
					for (file in names(dir)) {
						if (!file.startsWith(prefix) || !file.endsWith('.json')) continue;
						var suffix = file.substring(prefix.length, file.length - 5);
						if (suffix != '' && (!suffix.startsWith('-') || !idOk(suffix.substr(1)))) continue;
						try {
							var audio = layout == 'data/songs' ? Path.join([root,'songs',id]) : dir;
							var mix = describe(dir,audio,id,suffix,owner);
							var row = found.get(id);
							if (row == null) {
								row = {id:id,mixes:[]};
								found.set(id,row);
								songs.push(row);
							}
							if (Lambda.exists(row.mixes,m -> m.variation == mix.variation)) throw 'Duplicate variation';
							if (suffix == '') row.mixes.unshift(mix); else row.mixes.push(mix);
						} catch (e:Dynamic) issues.push('$dir/$file: $e');
					}
				} catch (e:Dynamic) issues.push('$dir: $e');
			}
		}
	}

	function describe(dir:String,audio:String,id:String,suffix:String,owner:String):NativeMix {
		var path = '$dir/$id-chart$suffix.json';
		if (!exists(path)) throw 'Missing matching chart';
		var meta:Dynamic = read('$dir/$id-metadata$suffix.json');
		if (meta.playData == null || meta.playData.characters == null) throw 'Missing playData.characters';
		var chars:Dynamic = meta.playData.characters;
		for (role in ['player','opponent','girlfriend','instrumental']) {
			var value:Dynamic = Reflect.field(chars,role);
			if (value != null && value != '' && (!Std.isOfType(value,String) || !idOk(value))) throw 'Invalid ' + role;
		}
		if (!idOk(chars.player) || !idOk(chars.opponent)) throw 'Missing character ID';
		if (meta.playData.stage != null && !idOk(meta.playData.stage)) throw 'Invalid stage ID';
		var inst:String = chars.instrumental;
		// A variation may omit the instrumental ID but ship a dedicated track.
		// An explicit empty ID still requests the shared instrumental.
		if (inst == null && suffix != '' && exists(audio + '/Inst' + suffix + '.ogg'))
			inst = suffix.substr(1);
		var track = audio + '/Inst' + (inst == null || inst == '' ? '' : '-' + inst) + '.ogg';
		if (!exists(track)) throw 'Missing ' + Path.withoutDirectory(track);
		var diffs:Array<String> = [];
		if (Std.isOfType(meta.playData.difficulties,Array))
			for (value in (cast meta.playData.difficulties:Array<Dynamic>))
				if (Std.isOfType(value,String) && idOk(value) && !diffs.contains(value)) diffs.push(value);
		if (diffs.length == 0) throw 'No declared difficulty';
		var player = voices(audio,chars.player,chars.playerVocals,suffix);
		var opponent = voices(audio,chars.opponent,chars.opponentVocals,suffix).filter(p -> !player.contains(p));
		var mixed = '$audio/Voices$suffix.ogg';
		return {id:id,owner:owner,variation:suffix == '' ? '' : suffix.substr(1),player:chars.player,
			metadata:meta,chartPath:path,difficulties:diffs,instrumental:track,instrumentalId:inst,
			playerVoices:player,opponentVoices:opponent,
			mixed:player.length + opponent.length == 0 && exists(mixed) ? mixed : null};
	}

	/** Strip character variants one component at a time, within the requested
	 * mix first. A detailed ID such as bf-pixel may use a shared bf stem. */
	function voicePath(audio:String, id:String, suffix:String):String {
		for (ending in (suffix == '' ? [''] : [suffix,''])) {
			var parts = id.split('-');
			while (parts.length > 0) {
				var path = audio + '/Voices-' + parts.join('-') + ending + '.ogg';
				if (exists(path)) return path;
				parts.pop();
			}
		}
		return null;
	}

	function voices(audio:String,role:String,explicit:Dynamic,suffix:String):Array<String> {
		if (Std.isOfType(explicit,Array)) {
			var wanted:Array<Dynamic> = cast explicit;
			var paths = new Array<String>();
			for (id in wanted) {
				if (!Std.isOfType(id,String) || !idOk(id)) throw 'Invalid voice ID';
				var path = voicePath(audio,id,suffix);
				if (path == null) issues.push('$audio: missing voice $id$suffix');
				else if (!paths.contains(path)) paths.push(path);
			}
			if (paths.length > 0 || wanted.length == 0) return paths;
		}
		var fallback = voicePath(audio,role,suffix);
		return fallback == null ? [] : [fallback];
	}

	// Length-prefixed fields make independent keys even for hyphenated song and mix IDs.
	public static function key(m:NativeMix):String {
		var owner = haxe.crypto.Sha256.encode(m.owner);
		return 'vs-$owner-' + m.id.length + '-' + m.id + '-' + m.variation.length + '-' + m.variation;
	}

	public static function songScript(m:NativeMix):String {
		if (m == null || !idOk(m.id) || m.variation == null || (m.variation != '' && !idOk(m.variation))
			|| m.chartPath == null) return null;
		var suffix = m.variation == '' ? '' : '-' + m.variation;
		if (Path.withoutDirectory(m.chartPath) != m.id + '-chart' + suffix + '.json') return null;
		return Path.join([Path.directory(m.chartPath),m.id + suffix + '.hxc']);
	}

	public static function open(m:NativeMix, difficulty:String):Dynamic {
		if (!m.difficulties.contains(difficulty)) throw 'Undeclared difficulty: ' + difficulty;
		var raw:Dynamic = read(m.chartPath);
		if (ChartConverter.detect(raw) != 'V-Slice' || !Std.isOfType(Reflect.field(raw.notes,difficulty),Array))
			throw 'Missing chart for ' + difficulty;
		// Isolate the playable lane set. Auxiliary tracks (e.g. cutscene cues) stay in sourceChart.
		var input:Dynamic = Reflect.copy(raw);
		input.notes = {};
		Reflect.setField(input.notes,difficulty,Reflect.field(raw.notes,difficulty));
		// The scanner may have inferred the dedicated instrumental from its filename.
		// Pass its ID to the converter without modifying the original metadata.
		var meta:Dynamic = m.metadata;
		if (m.instrumentalId != null && meta.playData.characters.instrumental == null) {
			meta = Reflect.copy(m.metadata);
			meta.playData = Reflect.copy(meta.playData);
			meta.playData.characters = Reflect.copy(meta.playData.characters);
			meta.playData.characters.instrumental = m.instrumentalId;
		}
		// A variation's own metadata may put its default stems in offsets.vocals
		// even when the instrumental is explicitly named (e.g. DadBattle Erect).
		// Preserve per-take tables and never borrow a delay from another variation.
		if (m.variation != '' && m.instrumentalId == m.variation && Type.typeof(meta.offsets) == TObject
			&& Type.typeof(meta.offsets.vocals) == TObject && (meta.offsets.altVocals == null
				|| (Type.typeof(meta.offsets.altVocals) == TObject && !Reflect.hasField(meta.offsets.altVocals,m.variation)))) {
			meta = Reflect.copy(meta);
			meta.offsets = Reflect.copy(meta.offsets);
			var perTake:Dynamic = meta.offsets.altVocals == null ? {} : Reflect.copy(meta.offsets.altVocals);
			Reflect.setField(perTake,m.variation,meta.offsets.vocals);
			meta.offsets.altVocals = perTake;
		}
		var result = ChartConverter.convert(input,meta);
		var song:Dynamic = result.charts.get(difficulty);
		if (song == null) throw 'Cannot load ' + m.chartPath;
		song.song = m.id;
		song.sereinProfile = 'vslice';
		song.sereinMix = m;
		song.sourceChart = raw;
		song.sourceMetadata = m.metadata;
		song.unmappedEvents = result.unsupported;
		return song;
	}
}
