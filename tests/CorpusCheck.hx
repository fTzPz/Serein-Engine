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
		var custom=0,holds=0,mixes=0,charts=0,notes=0,events=0,unmapped=0,errors=lib.issues.length,stems=0;
		for (issue in lib.issues) Sys.println(issue);
		for (s in lib.songs) for (mix in s.mixes) {
			mixes++;
			stems += mix.playerVoices.length + mix.opponentVoices.length + (mix.mixed==null?0:1);
			for (d in mix.difficulties) try {
				var song = VSliceLibrary.open(mix,d);
				// Compare a multiset to keep duplicate notes on the same lane at the same time.
				var expected = new Map<String,Int>();
				function signature(time:Float,lane:Int,length:Float,kind:String):String
					return [Std.string(time),Std.string(lane),Std.string(length),kind].join('/');
				var sustained=0;
				for (note in (cast Reflect.field(song.sourceChart.notes,d):Array<Dynamic>)) {
					var kind:String=note.k==null || note.k=='normal' ? '' : note.k=='mom' ? 'Alt Animation' : note.k;
					var length:Float=note.l==null?0:note.l;
					if (length>0) sustained++;
					var k=signature(note.t,note.d,length,kind);
					expected.set(k,expected.exists(k)?expected.get(k)+1:1);
				}
				var n=0;
				for (section in (cast song.notes:Array<Dynamic>)) for (note in (cast section.sectionNotes:Array<Dynamic>)) {
					var k=signature(note[0],note[1],note[2],note[3]);
					if (!expected.exists(k)) throw 'Note timing, lane, length or kind changed';
					var left=expected.get(k)-1;
					if (left==0) expected.remove(k); else expected.set(k,left);
					n++;
				}
				if (expected.keys().hasNext()) throw 'Missing notes';
				for (event in (cast song.unmappedEvents:Array<Dynamic>)) if (event.e=='CustomEvent') custom++;
				charts++; notes+=n; holds+=sustained;
				events+=song.sourceChart.events.length;
				unmapped+=song.unmappedEvents.length;
			} catch(e:Dynamic) {Sys.println(s.id+' '+mix.variation+' '+d+' '+e); errors++;}
		}
		Sys.println(haxe.Json.stringify({songs:lib.songs.length,mixes:mixes,charts:charts,notes:notes,holds:holds,events:events,unmapped:unmapped,custom:custom,errors:errors,stems:stems}));
		if (errors>0 || charts==0) Sys.exit(1);
	}
}
