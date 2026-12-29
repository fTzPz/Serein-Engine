package backend;

import backend.SongAudioResolver.SongAudioOptions;
import backend.SongAudioResolver.SongAudioFolder;
import backend.SongAudioResolver.SongAudioSelection;
import openfl.media.Sound;
import openfl.utils.Assets;
import haxe.io.Bytes;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
using StringTools;

/** Shared game/editor/generator entry point. Resolve once, then load only the
 * paths in that selection; independent per-role fallbacks would mix mods. */
class SongAudio
{
	public static function modeOf(chart:Dynamic):String
		return SongAudioResolver.mode(chart == null ? null : Reflect.field(chart, 'audioMode'));

	public static function resolve(song:String, ?options:SongAudioOptions):SongAudioSelection
	{
		if (options == null) options = {};
		// Work on a copy: Codename metadata must not mutate editor preferences.
		var settings:SongAudioOptions = {};
		for (field in Reflect.fields(options)) Reflect.setField(settings, field, Reflect.field(options, field));
		song = SongAudioResolver.safeSong(song);
		// One registry snapshot per request; directory fallbacks must not rescan
		// every packaged asset for each spelling and each Android mods root.
		var registered:Map<String, Array<String>> = [];
		try for (file in Assets.list())
		{
			var path = file.replace('\\', '/');
			if (!path.toLowerCase().endsWith('.ogg')) continue;
			var directory = Path.directory(path);
			if (!registered.exists(directory)) registered.set(directory, []);
			registered.get(directory).push(path);
		}
		catch (_:Dynamic) {}
		var listFiles = function(directory:String):Array<String> return entries(directory, registered);
		var folders:Array<SongAudioFolder> = [];
		function add(namespace:String, directory:String):Void
		{
			directory = directory.replace('\\', '/');
			while (directory.endsWith('/')) directory = directory.substr(0, directory.length - 1);
			for (folder in folders) if (folder.directory == directory) return;
			folders.push({namespace:namespace, directory:directory});
		}
		function library(root:String, namespace:String, nativeLayout:Bool = false):Void
		{
			root = root.replace('\\', '/');
			while (root.endsWith('/')) root = root.substr(0, root.length - 1);
			var names = [song];
			var slug = Paths.formatToSongPath(song);
			if (!names.contains(slug)) names.push(slug);
			for (alias in [song.replace(' ', '_'), slug.replace('-', '_')]) if (!names.contains(alias)) names.push(alias);
			for (name in names)
				for (key in (nativeLayout ? ['songs/' + name + '/song', 'songs/' + name, 'song/' + name]
					: ['songs/' + name, 'song/' + name, 'songs/' + name + '/song']))
				{
					var actual:String = null;
					try actual = AssetFile.find(root, key) catch (_:Dynamic) {}
					add(namespace, actual == null ? root + '/' + key : actual);
				}
		}
		if (settings.directory != null && settings.directory.trim() != '') add('selected-folder', settings.directory);
		else
		{
			#if MODS_ALLOWED
			if (settings.modsAllowed != false)
			{
				if (backend.codename.CodenameCompat.active)
				{
					codenameOptions(settings);
					for (root in backend.codename.CodenameModAssets.roots) library(root, 'codename:' + root, true);
					// A selected Codename pack cannot silently fall back to Psych audio.
					return SongAudioResolver.select(folders, listFiles, settings);
				}
				var names:Array<String> = [];
				if (Mods.currentModDirectory != null && Mods.currentModDirectory != '') names.push(Mods.currentModDirectory);
				for (name in Mods.getGlobalMods()) if (!names.contains(name)) names.push(name);
				for (name in names) for (root in Paths.getModsSearchRoots(name)) library(root + name, 'mod:' + root + name);
				for (root in Paths.getModsRootDirectories()) library(root, 'loose:' + root);
			}
			#end
			library('assets', 'builtin');
			library('assets/shared', 'builtin');
			#if sys
			// Source-tree development fallback; packaged assets use assets/songs.
			library('assets/base_game', 'builtin');
			#end
		}
		return SongAudioResolver.select(folders, listFiles, settings);
	}

	static function codenameOptions(settings:SongAudioOptions):Void
	{
		var context = backend.codename.CodenameCompat;
		if (settings.difficulty == null) settings.difficulty = context.difficulty;
		var meta:Dynamic = context.meta;
		if (meta != null)
		{
			if (meta.instSuffix != null) settings.instrumental = Std.string(meta.instSuffix);
			if (meta.vocalsSuffix != null) settings.mixed = Std.string(meta.vocalsSuffix);
		}
		for (role in [{name:'player', id:1}, {name:'opponent', id:0}, {name:'girlfriend', id:2}])
		{
			var index = context.chart == null ? -1 : backend.codename.CodenameData.roleIndex(context.chart, role.id);
			if (index < 0) continue;
			var line:Dynamic = backend.codename.CodenameData.list(context.chart.strumLines)[index];
			if (line.vocalsSuffix != null && Std.string(line.vocalsSuffix).trim() != '') Reflect.setField(settings, role.name, Std.string(line.vocalsSuffix));
		}
	}

	static function entries(directory:String, registered:Map<String, Array<String>>):Array<String>
	{
		var result:Array<String> = [];
		try
		{
			if (FileSystem.exists(directory) && FileSystem.isDirectory(directory))
				for (name in FileSystem.readDirectory(directory))
					if (!FileSystem.isDirectory(directory + '/' + name)) result.push(directory + '/' + name);
		}
		catch (_:Dynamic) {}
		// Registry paths stay intact for Android's packaged assets. As on disk,
		// an exact directory wins; only a unique case alias is accepted.
		var bundled = registered.get(directory);
		if (bundled == null)
		{
			var found:String = null;
			for (key in registered.keys()) if (key.toLowerCase() == directory.toLowerCase())
			{
				if (found != null) { found = null; break; }
				found = key;
			}
			if (found != null) bundled = registered.get(found);
		}
		if (bundled != null) for (path in bundled) if (!result.contains(path)) result.push(path);
		result.sort(Reflect.compare);
		return result;
	}

	public static function load(path:String, ?role:String):Sound
	{
		if (path == null || path == '') return null;
		if (!Paths.currentTrackedSounds.exists(path))
		{
			var sound:Sound = null;
			#if !lime_miniaudio
			// Keep Codename's existing streaming preference while still loading
			// the single resolved file, without another namespace lookup.
			if (backend.codename.CodenameCompat.active)
			{
				var instrumental = role == 'inst' || (role == null && Path.withoutDirectory(path).toLowerCase().startsWith('inst'));
				var streamed = instrumental ? ClientPrefs.data.codenameStreamedMusic : ClientPrefs.data.codenameStreamedVocals;
				if (streamed) try sound = backend.codename.CodenamePaths.CodenameAssets.getMusic(path) catch (_:Dynamic) {}
			}
			#end
			if (sound == null) sound = AssetLoader.loadSound(path);
			if (sound == null) return null;
			Paths.currentTrackedSounds.set(path, sound);
		}
		if (!Paths.localTrackedAssets.contains(path)) Paths.localTrackedAssets.push(path);
		return Paths.currentTrackedSounds.get(path);
	}

	public static function readBytes(path:String):Bytes
	{
		if (path == null || path == '') throw 'No audio file was selected.';
		if (FileSystem.exists(path) && !FileSystem.isDirectory(path)) return File.getBytes(path);
		try
		{
			var bytes:Bytes = Assets.getBytes(path);
			if (bytes != null) return bytes;
		}
		catch (_:Dynamic) {}
		throw 'Cannot read audio: ' + path;
	}

	public static function fileName(role:String):String
		return switch (role)
		{
			case 'inst': 'Inst.ogg';
			case 'mixed': 'Vocals.ogg';
			case 'player': 'Voices-Player.ogg';
			case 'opponent': 'Voices-Opponent.ogg';
			case 'girlfriend': 'Voices-Girlfriend.ogg';
			default: throw 'Unknown audio role: ' + role;
		};

	/** Import bytes from an explicit picker result, including Android SAF. No
 * content URI or untrusted display name becomes a filename inside the mod. */
	public static function importBytes(song:String, role:String, bytes:Bytes, ?mod:String):String
	{
		#if MODS_ALLOWED
		if (bytes == null || bytes.length < 4 || bytes.getString(0, 4) != 'OggS') throw 'Choose an OGG audio file.';
		var name = fileName(role);
		var slug = Paths.formatToSongPath(SongAudioResolver.safeSong(song));
		if (mod == null) mod = Mods.currentModDirectory;
		if (mod == null) mod = '';
		if (mod != '') { SongAudioResolver.safeSong(mod); if (mod.indexOf('/') >= 0 || mod.indexOf('\\') >= 0) throw 'Invalid mod folder.'; }
		var directory = Paths.getPrimaryModsRoot() + (mod == '' ? '' : mod + '/') + 'song/' + slug;
		FileSystem.createDirectory(directory);
		var path = directory + '/' + name;
		var temporary = path + '.importing';
		var backup = path + '.previous-import';
		var backedUp = false;
		try
		{
			File.saveBytes(temporary, bytes);
			// Rename is atomic on the same filesystem. Keep the old file until
			// the complete binary has been written successfully.
			if (FileSystem.exists(path))
			{
				if (FileSystem.exists(backup)) FileSystem.deleteFile(backup);
				FileSystem.rename(path, backup);
				backedUp = true;
			}
			FileSystem.rename(temporary, path);
			if (backedUp) FileSystem.deleteFile(backup);
		}
		catch (error:Dynamic)
		{
			if (FileSystem.exists(temporary)) FileSystem.deleteFile(temporary);
			if (backedUp && !FileSystem.exists(path) && FileSystem.exists(backup)) FileSystem.rename(backup, path);
			throw error;
		}
		Paths.currentTrackedSounds.remove(path);
		Paths.localTrackedAssets.remove(path);
		return path;
		#else
		throw 'Audio import requires a writable mods folder.';
		#end
	}
}
