package backend;

import serein.play.PackCampaign;
import backend.Song.SwagSong;

/** Append local V-Slice levels only to Story Mode. Psych weeks retain their own paths. */
class NativeStory {
	static final campaigns = new Map<String,PackCampaign>();

	public static function register():Void {
		campaigns.clear();
		#if (MODS_ALLOWED && sys)
		var rows = NativeSong.catalog();
		var owners = new Map<String,Bool>();
		var ordered:Array<PackCampaign> = [];
		for (row in rows) for (mix in row.mixes) {
			if (owners.exists(mix.owner)) continue;
			owners.set(mix.owner,true);
			try {
				for (c in PackCampaign.discover(Paths.getModDirectory(mix.owner),mix.owner,rows)) ordered.push(c);
			} catch (error:Dynamic) trace('[Story] ' + mix.owner + ': ' + Std.string(error));
		}
		// Keep the main playlists together, followed by complete alternate runs.
		for (alternate in [false,true]) for (c in ordered) {
			if ((c.variation != '') != alternate || WeekData.weeksLoaded.exists(c.key())) continue;
			var file = WeekData.createWeekFile();
			file.weekCharacters = ['','',''];
			file.weekBackground = '';
			file.weekBefore = '';
			file.songs = [for (track in c.tracks) (cast [track.id] : Dynamic)];
			file.difficulties = c.difficulties.join(',');
			file.weekName = c.title;
			file.storyName = label(c) + ' / ' + c.owner;
			file.hideFreeplay = true;
			var week = new WeekData(file,c.key());
			week.folder = c.owner;
			WeekData.weeksLoaded.set(week.fileName,week);
			WeekData.weeksList.push(week.fileName);
			campaigns.set(week.fileName,c);
		}
		#end
	}

	static function label(c:PackCampaign):String
		return c.title + (c.variation == '' ? '' : ' / ' + c.variation.toUpperCase());

	public static function artwork(week:WeekData):String {
		var c = campaigns.get(week.fileName);
		if (c == null || c.variation != '') return null;
		var key = serein.play.PackLayout.menuImage(c.owner,'story-mode/levels',c.level);
		return key != null && Paths.fileExists('images/' + key + '.png', IMAGE) ? key : null;
	}

	public static function caption(week:WeekData):String {
		var c = campaigns.get(week.fileName);
		return c == null ? null : label(c);
	}

	public static function load(week:WeekData, song:String, index:Int):SwagSong {
		var c = week == null ? null : campaigns.get(week.fileName);
		if (c == null) throw 'Native campaign is no longer available';
		var name = Difficulty.getString(index,false);
		var mix = c.select(song,name);
		WeekData.setDirectoryFromWeek(week);
		// Individual tracks may declare the same difficulties in different orders.
		return NativeSong.load(mix,mix.difficulties.indexOf(name));
	}
}
