package backend;

import backend.Song.SwagSong;
import backend.SongAudioResolver.SongAudioSelection;
import serein.play.VSliceLibrary;
import serein.play.VSliceLibrary.NativeMix;
import states.PlayState;
import sys.FileSystem;
import sys.io.File;
import haxe.io.Path;

/** Only trust paths produced by the scanner. Never open paths from a Psych chart. */
class NativeSong {
	static var current:SwagSong;
	static var mix:NativeMix;

	public static function active(song:SwagSong):Bool return song != null && song == current;
	public static function clear():Void { current = null; mix = null; }

	public static function load(selected:NativeMix, difficulty:Int):SwagSong {
		if (difficulty < 0 || difficulty >= selected.difficulties.length) throw 'Invalid mix difficulty';
		var next:SwagSong = VSliceLibrary.open(selected,selected.difficulties[difficulty]);
		var previous = current;
		var oldMix = mix;
		current = next;
		mix = selected;
		try StageData.loadDirectory(next) catch (error:Dynamic) {
			current = previous;
			mix = oldMix;
			throw error;
		}
		PlayState.customAudioPath = null;
		PlayState.SONG = next;
		// The editor saves Psych JSON. Always require Save As for an imported mix.
		Song.chartPath = null;
		Song.loadedSongName = selected.id;
		return next;
	}

	public static function reload(difficulty:Int):SwagSong return load(mix,difficulty);

	public static function scoreName():String
		return active(PlayState.SONG) ? VSliceLibrary.key(mix) : Song.loadedSongName;

	public static function localJSON(kind:String,id:String):String {
		#if MODS_ALLOWED
		if (mix == null || mix.owner != Mods.currentModDirectory || id == null ||
			!~/^[a-zA-Z0-9][a-zA-Z0-9_.-]*$/.match(id) || id.indexOf('..') >= 0) return null;
		var root = Paths.getModDirectory(mix.owner);
		for (prefix in ['data','gameplay']) {
			var file = Path.join([root,prefix,kind,id+'.json']);
			if (FileSystem.exists(file) && !FileSystem.isDirectory(file)) return file;
		}
		#end
		return null;
	}

	public static function stage(id:String):Dynamic {
		if (mix == null) return null;
		var authored:String = mix.metadata.playData.stage;
		if (id != current.stage && id != authored) return null;
		var file = localJSON('stages',authored);
		if (file == null) return null;
		var warnings:Array<String> = [];
		var raw = serein.converter.ChartConverter.parse(File.getContent(file));
		var stage = serein.converter.ModContent.stage(raw,warnings);
		for (warning in warnings) trace('[V-Slice] ' + warning);
		return stage;
	}

	public static function audio():SongAudioSelection {
		var result = new SongAudioSelection();
		result.instrumental = mix.instrumental;
		result.player = mix.playerVoices[0];
		result.opponent = mix.opponentVoices[0];
		result.extraPlayer = mix.playerVoices.slice(1);
		result.extraOpponent = mix.opponentVoices.slice(1);
		result.mixed = mix.mixed;
		result.mode = mix.mixed == null ? 'split' : 'mixed';
		result.namespace = 'vslice:' + mix.owner;
		result.directory = haxe.io.Path.directory(mix.instrumental);
		return result;
	}
}
