import sys.FileSystem;
import sys.io.File;
import haxe.Json;
import haxe.Unserializer;

/** Check all external file paths referenced by Lime's generated manifests. */
class CheckManifest
{
	static function main()
	{
		var folder = Sys.args()[0];
		var reports:Array<Dynamic> = [];
		var missing:Array<String> = [];
		for(name in FileSystem.readDirectory(folder + '/manifest'))
		{
			if(!StringTools.endsWith(name, '.json')) continue;
			var manifest = Json.parse(File.getContent(folder + '/manifest/' + name));
			var assets:Array<Dynamic> = Unserializer.run(manifest.assets);
			var embedded = 0;
			var external = 0;
			for(asset in assets)
			{
				if(asset.className != null) embedded++;
				else if(asset.path != null)
				{
					external++;
					if(!FileSystem.exists(folder + '/' + asset.path)) missing.push(asset.path);
				}
			}
			reports.push({manifest:name, embedded:embedded, external:external, total:assets.length});
		}
		Sys.println(Json.stringify({missing:missing, manifests:reports}, null, '  '));
		Sys.exit(missing.length == 0 ? 0 : 1);
	}
}
