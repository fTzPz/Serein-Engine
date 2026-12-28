package serein.play;

import haxe.io.Path;
import serein.play.VSliceLibrary.NativeMix;
import serein.play.VSliceLibrary.NativeSongRow;
import sys.FileSystem;
import sys.io.File;
using StringTools;

/** A single authored playlist, with a fixed pack and variation for the whole run. */
class PackCampaign {
	public final owner:String;
	public final level:String;
	public final title:String;
	public final variation:String;
	public final tracks:Array<NativeMix>;
	public final difficulties:Array<String>;

	function new(id:String, name:String, songs:Array<NativeMix>) {
		level = id;
		title = name;
		tracks = songs;
		owner = songs[0].owner;
		variation = songs[0].variation;
		difficulties = songs[0].difficulties.filter(d -> Lambda.foreach(songs, s -> s.difficulties.contains(d)));
	}

	public function key():String {
		return 'pack-' + haxe.crypto.Sha256.encode(haxe.Json.stringify([owner,level,variation]));
	}

	public function select(song:String, difficulty:String):NativeMix {
		for (track in tracks) if (track.id == song && difficulties.contains(difficulty)) return track;
		throw 'Missing campaign track $song ($difficulty) in $owner / $level';
	}

	public static function resolve(owner:String, id:String, data:Dynamic, rows:Array<NativeSongRow>):Array<PackCampaign> {
		var output:Array<PackCampaign> = [];
		if (data == null || !Std.isOfType(data.songs,Array)) return output;
		var songs:Array<Dynamic> = data.songs;
		if (songs.length == 0 || songs.length > 256) return output;
		var indexed = new Map<String,Array<NativeMix>>();
		for (row in rows) {
			var local = row.mixes.filter(m -> m.owner == owner);
			if (local.length > 0) indexed.set(row.id,local);
		}
		for (song in songs) if (!Std.isOfType(song,String) || !indexed.exists(song)) return output;
		var name:String = Std.isOfType(data.name,String) && StringTools.trim(data.name) != '' ? StringTools.trim(data.name) : id;
		for (first in indexed.get(songs[0])) {
			var playlist:Array<NativeMix> = [];
			for (song in songs) {
				var track = Lambda.find(indexed.get(song), m -> m.variation == first.variation);
				if (track == null) break;
				playlist.push(track);
			}
			if (playlist.length != songs.length) continue;
			var campaign = new PackCampaign(id,name,playlist);
			if (campaign.difficulties.length > 0) output.push(campaign);
		}
		return output;
	}

	public static function discover(root:String, owner:String, rows:Array<NativeSongRow>):Array<PackCampaign> {
		var dir = Path.join([root,'ui','story-mode','levels']);
		var out:Array<PackCampaign> = [];
		if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return out;
		var order = ['tutorial','week1','week2','week3','week4','week5','week6','week7','weekend1','sserafim'];
		var files = FileSystem.readDirectory(dir).filter(f -> ~/^[A-Za-z0-9_-]+\.json$/.match(f));
		function rank(file:String):Int {
			var i = order.indexOf(Path.withoutExtension(file));
			return i < 0 ? order.length : i;
		}
		files.sort((a,b) -> rank(a) == rank(b) ? Reflect.compare(a,b) : rank(a)-rank(b));
		for (file in files) try {
			var path = Path.join([dir,file]);
			if (FileSystem.isDirectory(path) || FileSystem.stat(path).size > 1024*1024) continue;
			var data = serein.converter.ChartConverter.parse(File.getContent(path));
			var variants = resolve(owner,Path.withoutExtension(file),data,rows);
			if (variants.length == 0) trace('[Story] No complete variation in ' + path);
			for (campaign in variants) out.push(campaign);
		} catch (error:Dynamic) trace('[Story] ' + file + ': ' + Std.string(error));
		return out;
	}
}
