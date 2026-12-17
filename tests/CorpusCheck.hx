import serein.play.VSliceLibrary;
import sys.io.File;
class CorpusCheck {
	static function main() {
		var args = Sys.args();
		var root = args[0];
		var audio = new Map<String,Bool>();
		if (args.length > 1) {
			var manifest:Array<Array<String>> = haxe.Json.parse(File.getContent(args[1]));
			for (entry in manifest) audio.set(root+'/gameplay/songs/'+entry[0],true);
		}
		var lib = new VSliceLibrary(p -> p.substr(-4) == '.ogg' && args.length > 1 ? audio.exists(p) : sys.FileSystem.exists(p));
		lib.scan(root,'fixture');
		var mixes=0,charts=0,notes=0,events=0,unmapped=0,errors=lib.issues.length,stems=0;
		for (issue in lib.issues) Sys.println(issue);
		for (s in lib.songs) for (mix in s.mixes) {
			mixes++;
			stems += mix.playerVoices.length + mix.opponentVoices.length + (mix.mixed==null?0:1);
			for (d in mix.difficulties) try {
				var song = VSliceLibrary.open(mix,d);
				var n = 0;
				for (section in (cast song.notes:Array<Dynamic>)) n+=section.sectionNotes.length;
				if (n != Reflect.field(song.sourceChart.notes,d).length) throw 'Note count changed';
				charts++; notes+=n;
				events+=song.sourceChart.events.length;
				unmapped+=song.unmappedEvents.length;
			} catch(e:Dynamic) {Sys.println(s.id+' '+mix.variation+' '+d+' '+e); errors++;}
		}
		Sys.println(haxe.Json.stringify({songs:lib.songs.length,mixes:mixes,charts:charts,notes:notes,events:events,unmapped:unmapped,errors:errors,stems:stems}));
		if (errors>0 || charts==0) Sys.exit(1);
	}
}
