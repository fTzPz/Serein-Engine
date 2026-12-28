package backend;

import haxe.io.Path;
import serein.editor.ChartBackupPolicy;
import sys.FileSystem;
import sys.io.File;
using StringTools;

/** Editor autosaves. An incomplete write must never replace a usable backup. */
class ChartBackups
{
	static inline var ROOT = 'backups';

	/** Include both .bkp and the old ..bkp extension. */
	public static function list():Array<String>
	{
		if (!FileSystem.exists(ROOT)) return [];
		var files:Array<String> = [];
		var modified = new Map<String, Float>();
		for (name in FileSystem.readDirectory(ROOT))
		{
			if (!name.toLowerCase().endsWith('.bkp')) continue;
			var path = ROOT + '/' + name;
			try
			{
				if (FileSystem.isDirectory(path)) continue;
				modified.set(name, FileSystem.stat(path).mtime.getTime());
				files.push(name);
			}
			catch (_:Dynamic) { continue; }
		}
		files.sort(function(a,b) {
			var order = Reflect.compare(modified.get(b), modified.get(a));
			return order == 0 ? Reflect.compare(b, a) : order;
		});
		return files;
	}

	public static function save(song:backend.Song.SwagSong, original:String, limit:Int):String
	{
		var reason = Song.editorError(song);
		if (reason != null) throw reason;
		var copy:Dynamic = Reflect.copy(song);
		Reflect.setField(copy, '__original_path', original);
		var data = haxe.Json.stringify(copy);
		var title = original == null || original.indexOf('://') >= 0
			? song.song : Path.withoutExtension(Path.withoutDirectory(original.replace('\\', '/')));
		if (title == null || title.trim().length == 0) title = 'untitled';
		title = ~/[^a-zA-Z0-9а-яА-ЯёЁ _()-]/g.replace(title, '_').substr(0, 60);
		var stamp = DateTools.format(Date.now(), '_%Y-%m-%d_%H-%M-%S.bkp');
		if (!FileSystem.exists(ROOT)) FileSystem.createDirectory(ROOT);
		var name = title + stamp;
		var index = 1;
		while (FileSystem.exists(ROOT + '/' + name) || FileSystem.exists(ROOT + '/' + name + '.tmp'))
			name = title + '_' + (index++) + stamp;
		var path = ROOT + '/' + name;
		var temp = path + '.tmp';
		try
		{
			File.saveContent(temp, data);
			if (File.getContent(temp) != data) throw 'Incomplete autosave';
			FileSystem.rename(temp, path);
		}
		catch (error:Dynamic)
		{
			try { if (FileSystem.exists(temp)) FileSystem.deleteFile(temp); } catch (_:Dynamic) {}
			throw error;
		}

		// Retention runs only after a successful rename. Keep the just-written
		// file even if the device clock moved backwards or timestamps are tied.
		// Count only valid backups of this exact saved document; never rotate
		// another chart, a different difficulty path or an unsaved draft.
		if (limit > 0 && ChartBackupPolicy.canRotate(original, song.song)) try
		{
			var kept = 1;
			for (other in list())
			{
				if (other == name || !~/_[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}\.\.?bkp$/i.match(other)) continue;
				var oldPath = ROOT + '/' + other;
				try
				{
					var old:Dynamic = haxe.Json.parse(File.getContent(oldPath));
					if (!ChartBackupPolicy.sameDocument(original, song.song, old)) continue;
					if (Song.editorError(cast old) != null) continue;
					if (kept < limit) { kept++; continue; }
					FileSystem.deleteFile(oldPath);
				}
				catch (_:Dynamic) {}
			}
		}
		catch (error:Dynamic) { trace('Could not rotate chart backups: ' + Std.string(error)); }
		return name;
	}
}
