package backend;

import haxe.Json;
import haxe.Unserializer;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

typedef StartupFiles = {
	var external:Int;
	var embedded:Int;
	var missing:Array<String>;
}

/** Filesystem bootstrap; deliberately independent of graphics and video libraries. */
class Startup
{
	public static var logPath(default, null):String = 'startup.log';

	public static function prepare():Void
	{
		#if (cpp && windows)
		var directory = Path.directory(Sys.programPath());
		if (directory != '') Sys.setCwd(directory);
		#end
		var header = EngineInfo.NAME + ' ' + EngineInfo.DISPLAY_VERSION + '\n' + Date.now().toString() + '\n';
		try File.saveContent(logPath, header)
		catch (error:Dynamic)
		{
			var temporary = Sys.getEnv('TEMP');
			if (temporary != null)
			{
				logPath = Path.join([temporary, 'SereinEngine-' + EngineInfo.APP_VERSION + '-startup.log']);
				try File.saveContent(logPath, header) catch (ignored:Dynamic) {}
			}
		}
		mark('bootstrap');
	}

	public static function mark(message:String):Void
	{
		try
		{
			var output = File.append(logPath);
			output.writeString(Date.now().toString() + ' ' + message + '\n');
			output.close();
		}
		catch (ignored:Dynamic) {}
	}

	public static function checkFiles(folder:String):StartupFiles
	{
		var report:StartupFiles = {external: 0, embedded: 0, missing: []};
		var manifests = Path.join([folder, 'manifest']);
		if (!FileSystem.exists(Path.join([manifests, 'default.json'])))
			report.missing.push('manifest/default.json');
		if (!FileSystem.exists(manifests) || !FileSystem.isDirectory(manifests)) return report;
		for (name in FileSystem.readDirectory(manifests))
		{
			if (!StringTools.endsWith(name, '.json')) continue;
			var manifest:Dynamic = Json.parse(File.getContent(Path.join([manifests, name])));
			var assets:Array<Dynamic> = Unserializer.run(manifest.assets);
			for (asset in assets)
			{
				if (asset.className != null) report.embedded++;
				else if (asset.path != null)
				{
					report.external++;
					if (!FileSystem.exists(Path.join([folder, asset.path]))) report.missing.push(asset.path);
				}
			}
		}
		return report;
	}

	public static function verify():Void
	{
		#if android
		// Android manifests are packaged resources, not Windows sidecar files.
		for (path in ['assets/fonts/vcr.ttf', 'assets/shared/images/alphabet.png', 'assets/shared/music/freakyMenu.ogg'])
			if (!FileSystem.exists(path)) throw 'Missing Android resource: ' + path;
		mark('Android packaged resources available');
		return;
		#end
		var report = checkFiles('.');
		mark('assets: ' + report.external + ' external, ' + report.embedded + ' embedded, ' + report.missing.length + ' missing');
		if (report.missing.length == 0) return;
		mark('missing files:\n' + report.missing.join('\n'));
		throw 'В сборке не хватает ' + report.missing.length + ' файлов. Распакуйте полный ZIP заново.\n'
			+ report.missing.slice(0, 8).join('\n') + '\nПодробнее: ' + logPath;
	}
}
