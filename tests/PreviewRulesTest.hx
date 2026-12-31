import serein.play.GameplayRules as Rules;
import serein.play.GameplayRules.HoldScoring;
import serein.play.VSliceLibrary;
import serein.play.PackLayout;
import serein.play.PackVideos;
import mobile.input.QuickTapQueue;
import sys.io.File;
import sys.FileSystem;
import haxe.Json;
import serein.converter.ChartEventCodec;
import serein.converter.ChartConverter;
import serein.editor.SereinCutsceneIntro as Intro;
import serein.play.PackCampaign;
import serein.play.PackDialogue;
import serein.play.DinerEvents;
import serein.play.CustomTimeline;
import serein.play.CustomTimeline.CustomFrame;

class PreviewRulesTest {
	static var count = 0;
	static function check(value:Bool, reason:String) {
		count++;
		if (!value) throw reason;
	}
	static function scoring() {
		for (example in [[0,500],[4,500],[5,499],[15,489],[45,353],[55,258],[90,37],[135,9],[160,9],[161,-100]]) {
			check(Rules.points(example[0]) == example[1] && Rules.points(-example[0]) == example[1],'score '+example);
		}
		for (example in [[45,1],[46,2],[90,2],[91,3],[135,3],[136,4],[160,4],[161,-1]])
			check(Rules.tier(example[0])==example[1],'tier '+example);
		check(Rules.points(Math.NaN)==-100 && Rules.tier(Math.POSITIVE_INFINITY)==-1,'non-finite');
		check(Rules.select('Auto',null,true,false)==Rules.SLICE,'native selection');
		check(Rules.select('Auto',{psychEngineVersion:'0.6.3'},false,false)==Rules.LEGACY,'legacy');
		for (v in ['0.7.3','1.0.6']) check(Rules.select('Auto',{psychEngineVersion:v},false,false)==Rules.MODERN,'modern');
		check(Rules.select(Rules.NATIVE,null,true,false)==Rules.NATIVE,'explicit setting');
		check(Rules.select('Auto',null,false,true)==Rules.NATIVE,'codename compatibility');
		check(Rules.select('Auto',{sereinProfile:Rules.LEGACY},false,false)==Rules.LEGACY,'pack override');
		check(Rules.weight(Rules.MODERN,2)==0.67 && Rules.weight(Rules.LEGACY,2)==0.7,'psych weights');
		check(Rules.rank(10,0,0,10)=='PERFECT GOLD' && Rules.rank(9,1,0,10)=='PERFECT','perfect ranks');
		check(Rules.rank(9,0,1,10)=='GREAT' && Rules.completion(0,0,2,2)==0,'miss penalty');
		check(Rules.rank(0,0,0,0)=='?','empty');
		check(Rules.health(1)==0.03 && Rules.health(4)==-0.02 && Rules.health(-1)==-0.08,'HP');
		var held = [true,false,false,false];
		for (step in [1,8,16,33,125,210]) {
			var h = new HoldScoring(), points=0, health=0.;
			h.start(0,0,1000);
			var time=0;
			while (h.holding()) {
				time+=step;
				points+=h.advance(time,held,1);
				health+=h.health;
			}
			check(points==250 && Math.abs(health-0.12)<0.000001,'frame independent hold '+step);
		}
		var h = new HoldScoring();
		h.start(0,0,2000);
		check(h.advance(1000,held,2)==125,'rate compensation');
		check(h.advance(1000,[false],2)==-125 && h.breaks==1,'one drop');
		check(h.advance(1000,[false],2)==0 && h.breaks==0,'no repeat drop');
		h.start(0,0,1000);
		check(h.advance(840,[false],1)==0 && h.breaks==0,'release grace period');
		h.start(0,0,1000); h.clear();
		check(!h.holding(),'seek');
	}
	static function taps() {
		var q = new QuickTapQueue();
		var fired:Array<Int> = [], delays:Array<Int> = [];
		function emit(i:Int,ms:Float) {fired.push(i);delays.push(Math.round(ms));}
		q.begin(4,3,1.001); q.begin(7,0,1.002); q.end(7); q.end(4); q.end(4);
		q.begin(7,0,1.005); q.end(7);
		q.flush(1.010,emit);
		check(fired.join(',')=='3,0,0' && delays.join(',')=='9,8,5','ordered rapid multi-touch');
		q.begin(8,1,1.02); q.flush(1.03,emit); q.end(8); q.flush(1.05,emit);
		q.begin(1,1,1.06); q.end(1); q.begin(2,-1,1.29); q.end(2); q.flush(1.3,emit);
		q.begin(1,3,1.31); q.end(1); q.clear(); q.flush(1.32,emit);
		check(fired.length==3,'no duplicate, stale, invalid or cancelled touch');
	}
	static function library(root:String) {
		var dir = root+'/gameplay/songs/pulse';
		FileSystem.createDirectory(dir);
		function write(file:String, data:Dynamic) File.saveContent(dir+'/'+file,Json.stringify(data));
		function meta(id:String,inst:String):Dynamic return {songName:'Pulse',timeFormat:'ms',timeChanges:[{t:0,bpm:120},{t:1000,bpm:155}],
			extra:'authored',playData:{difficulties:['hard'],stage:'testStage',characters:{player:id,opponent:'echo',instrumental:inst}}};
		var chart = {version:'2.0.0',notes:{hard:[{t:1900,d:0,l:500}],cue:[{t:14,d:1}]},scrollSpeed:{hard:1},
			events:[{t:900,e:'CustomEvent',v:{name:'light',params:[{name:'gain',value:'2'}]}}]};
		write('pulse-metadata.json',meta('lead',''));
		write('pulse-chart.json',chart);
		write('pulse-metadata-alt.json',meta('voice','alt'));
		write('pulse-metadata-orphan.json',meta('guest',''));
		write('pulse-metadata-invalid.json',meta('bad','../other'));
		write('pulse-chart-invalid.json',chart);
		for (file in ['Inst','Inst-alt','Voices-voice-alt','Voices-echo']) File.saveContent(dir+'/'+file+'.ogg','');
		var artDir = dir + '/pack/gameplay/characters/lead';
		sys.FileSystem.createDirectory(artDir);
		File.saveContent(artDir+'/lead.json','{}');
		File.saveContent(artDir+'/lead.png','');
		var rootPath = dir + '/pack';
		check(PackLayout.definition(rootPath,'characters','lead') == artDir+'/lead.json','nested character definition');
		var artKey = PackLayout.art(rootPath,'owner','characters','lead','characters/lead');
		var fileKey = 'images/'+artKey+'.png';
		check(PackLayout.resolve(rootPath,'owner',fileKey) == artDir+'/lead.png','nested character texture');
		check(PackLayout.resolve(rootPath,'other',fileKey) == null,'different owner cannot reuse texture');
		check(PackLayout.definition(rootPath,'stages','../lead') == null,'invalid stage ID');
		check(PackLayout.resolve(rootPath,'owner','images/'+artKey+'/../other.png') == null,'invalid atlas path');
		var first = new VSliceLibrary();
		first.scan(root,'pack');
		check(first.songs.length==1 && first.songs[0].mixes.length==1 && first.issues.length==3,'no fallback to default chart');
		write('pulse-chart-alt.json',chart);
		var lib = new VSliceLibrary();
		lib.scan(root,'pack'); lib.scan(root,'other');
		var mixes = lib.songs[0].mixes;
		var runs = PackCampaign.resolve('pack','level',{name:'Local',songs:['pulse']},lib.songs);
		check(runs.length==2 && runs[0].key()!=runs[1].key(),'separate campaign records');
		check(runs[1].select('pulse','hard') == mixes[1],'select by name within a variation');
		check(PackCampaign.resolve('third','level',{songs:['pulse']},lib.songs).length==0,'no cross-pack borrowing');
		check(PackCampaign.resolve('pack','level',{songs:['pulse','absent']},lib.songs).length==0,'no partial playlist');
		var next = Reflect.copy(mixes[0]);
		next.id = 'followup';
		next.difficulties = ['easy','hard'];
		var joined = lib.songs.copy();
		joined.push({id:'followup',mixes:[next]});
		var week = PackCampaign.resolve('pack','level',{songs:['followup','pulse']},joined);
		check(week.length==1 && week[0].tracks[0].id=='followup' && week[0].difficulties.join(',')=='hard','shared difficulties only');
		check(mixes.length==2 && mixes[0].variation=='' && mixes[1].variation=='alt','default first');
		check(mixes[1].instrumental==dir+'/Inst-alt.ogg' && mixes[1].playerVoices[0]==dir+'/Voices-voice-alt.ogg','local stems');
		check(VSliceLibrary.songScript(mixes[0]) == dir+'/pulse.hxc','base class path');
		check(VSliceLibrary.songScript(mixes[1]) == dir+'/pulse-alt.hxc','variation class path');
		check(mixes[1].opponentVoices[0]==dir+'/Voices-echo.ogg','shared voice');
		check(VSliceLibrary.key(mixes[0])!=VSliceLibrary.key(mixes[1]) && VSliceLibrary.key(mixes[1])!=VSliceLibrary.key(lib.songs[1].mixes[1]),'score isolation');
		write('pulse-metadata-alt.json',meta('voice',null));
		var inferred = new VSliceLibrary();
		inferred.scan(root,'pack');
		check(inferred.songs[0].mixes[1].instrumental==dir+'/Inst-alt.ogg','implicit local instrumental');
		write('pulse-metadata-alt.json',meta('voice',''));
		var shared = new VSliceLibrary();
		shared.scan(root,'pack');
		check(shared.songs[0].mixes[1].instrumental==dir+'/Inst.ogg','explicit shared instrumental');
		var authored = meta('voice',null);
		authored.offsets = {instrumental:10,altInstrumentals:{alt:41.5},
			vocals:{voice:5},altVocals:{alt:{voice:122.25,echo:-44}}};
		authored.playData.characters.playerVocals = ['voice','shared','shared','absent'];
		File.saveContent(dir+'/Voices-shared.ogg','');
		write('pulse-metadata-alt.json',authored);
		var stems = new VSliceLibrary();
		stems.scan(root,'pack');
		var aligned = VSliceLibrary.open(stems.songs[0].mixes[1],'hard');
		check(aligned.offset==41.5 && aligned.sereinVocalOffsets.player==122.25 && aligned.sereinVocalOffsets.opponent== -44,'signed offsets of implied instrumental');
		check(aligned.sourceMetadata.playData.characters.instrumental==null,'inferred instrumental does not mutate metadata');
		check(ChartConverter.vocalOffset(authored.offsets,'','voice')==5,'default take uses base offsets');
		check(ChartConverter.vocalOffset(authored.offsets,'missing','voice')==0,'no delay borrowed from base take');
		check(ChartConverter.vocalOffset({vocals:{voice:Math.NaN}},null,'voice')==0,'invalid time is neutral');
		var own = meta('voice','alt');
		own.offsets = {vocals:{voice:0, echo:-8}};
		write('pulse-metadata-alt.json',own);
		var withDelays = new VSliceLibrary();
		withDelays.scan(root,'pack');
		var named = VSliceLibrary.open(withDelays.songs[0].mixes[1],'hard');
		check(named.sereinVocalOffsets.opponent == -8 && named.sereinVocalOffsets.player == 0,'variation-local vocal table');
		check(named.sourceMetadata.offsets.altVocals == null,'preserve original offset tables');
		var tracks = stems.songs[0].mixes[1].playerVoices;
		check(tracks.length == 2 && tracks[0] == dir+'/Voices-voice-alt.ogg' && tracks[1] == dir+'/Voices-shared.ogg','preserve mixed local and shared stems once');
		check(Lambda.exists(stems.issues,issue -> issue.indexOf('absent') >= 0),'missing stem reported');
		var song = VSliceLibrary.open(mixes[1],'hard');
		check(song.sourceMetadata.extra=='authored' && song.sourceChart.notes.cue.length==1 && song.sourceMetadata.timeChanges.length==2,'source preserved');
		check(song.unmappedEvents[0].v.params[0].value=='2','custom event data');
		var rejected=false;
		try VSliceLibrary.open(mixes[1],'easy') catch (_:Dynamic) rejected=true;
		check(rejected,'no difficulty substitution');
	}
	static function movies() {
		var first = Intro.make('scene/test.webm',false,true);
		var second = Intro.make('after',true,false);
		check(Intro.read(Intro.writeQueue([first])).clip==first.clip,'compatibility with v1');
		var encoded = Intro.writeQueue([first,second]);
		var queue = Intro.readQueue(encoded);
		check(Json.parse(encoded).version==2 && queue.length==2 && !queue[0].skippable,'queue round trip');
		check(Intro.forMode(queue,false).length==1 && Intro.forMode(queue,false)[0].clip=='after','freeplay excludes story only clips');
		check(Intro.forMode(queue,true).length==2 && queue[0].clip==first.clip,'story order unaffected by preview');
		check(Intro.readQueue(Intro.writeQueue([for (i in 0...64) first])).length==64,'maximum playlist');
		for (bad in [[],[for (i in 0...65) first],[first,{version:1,clip:'../bad.mp4',skippable:false,storyOnly:true}]]) {
			var refused = false;
			try Intro.writeQueue(bad) catch (_:Dynamic) refused = true;
			check(refused,'invalid queue rejected in full');
		}
		for (mix in ['', 'pico']) for (cursing in [true,false]) {
			var key = PackVideos.tankIntro('stress',mix,cursing);
			var expected = (mix == '' ? 'story/' : 'pico/') + (cursing ? 'cutscene.mkv' : 'cutscene-censored.mkv');
			check(PackVideos.relative('stress',mix,key) == expected,'Stress mix and dialogue');
			check(PackVideos.relative('stress',mix == '' ? 'pico' : '',key) == null,'do not borrow a different movie');
		}
		check(PackVideos.tankIntro('ugh','erect',true) == null,'no implied remix video');
		check(PackVideos.relative('darnell','bf','darnellCutscene') == null,'no borrowed weekend intro');
		check(PackVideos.relative('darnell','','darnellCutsceneCensored') == 'story/cutscene-censored.mp4','censored weekend');
		check(PackVideos.relative('ugh','','../cutscene.mkv') == null,'reject script path');
	}
	static function nativeEvents() {
		var masks:Array<Dynamic> = Json.parse('[[10,[["EnableMask","off",""],["DisableMask","",""],["EnableMask",false,0]]]]');
		var exportedMasks = ChartEventCodec.exportRows(masks);
		check(exportedMasks[0].e=='PsychEvent' && exportedMasks[1].e=='DisableMask','preserve mask switch and native disable');
		var restoredMasks = ChartEventCodec.importRows(cast exportedMasks);
		check(restoredMasks[0][1][0][1]=='off' && restoredMasks[2][1][0][1]==false && restoredMasks[2][1][0][2]==0,'mask round trip preserves types');
		var events:Array<Dynamic> = [
			{t:0.25,e:'BopCameraOnce',v:{camGame:1.5,camHUD:0}},
			{t:0.25,e:'PlayAnimation',v:{target:'RailLamp',anim:'on',force:true}},
			{t:0.25,e:'CustomEvent',v:{name:'sserafimShow',params:[{name:'visible',value:'true, 0, on, yes, false'}],
				duration:8,offset:-10,ease:'quadOut'}},
			{t:0.25,e:'UnknownCommand',v:{opaque:[1,2,3]}},
			{t:0.25,e:'PsychEvent',v:{name:'local',value1:false,value2:12}}
		];
		var rows = ChartEventCodec.importRows(events);
		check(rows.length==5 && rows[3][1][0][0]=='V-Slice Raw Event','unknown event is inert');
		var restored = ChartEventCodec.exportRows(rows);
		check([for (ev in restored) ev.e].join('|')==[for (ev in events) ev.e].join('|'),'stable equal-time export');
		check(restored[0].v.camGame==1.5 && restored[0].v.camHUD==0,'camera multipliers');
		check(restored[1].v.target=='RailLamp' && restored[1].v.force,'case sensitive prop');
		var payload = restored[2].v;
		check(payload.duration==8 && payload.offset == -10 && payload.ease=='quad' && payload.easeDir=='Out','custom timing');
		check(new DinerEvents(payload).flags('visible').join(',')=='true,false,true,true,false','flag list');
		check(restored[3].v.opaque[2]==3 && restored[4].v.value1==false && restored[4].v.value2==12,'typed values');
		var frames:Array<CustomFrame> = [];
		var timeline = new CustomTimeline((ease,p)->p*p, f->{ frames.push(f); });
		timeline.start(payload,100,200,'quadIn');
		for (t in [99,100,100,200,350,400]) timeline.advance(t);
		check(frames.length==3 && frames[0].isFirst && !frames[0].isLast,'first sample once');
		check(frames[1].progress==0.5 && frames[1].eased==0.25 && frames[2].isLast && frames[2].eased==1,'final sample on late frame');
		timeline.start(payload,500,0,'linear');
		timeline.advance(510,true);
		check(frames.length==4 && frames[3].isReplay && frames[3].isFirst && frames[3].isLast,'instant replay');
		timeline.start(payload,520,5,'linear');
		timeline.clear(); timeline.advance(530);
		check(frames.length==4,'cleared timeline');
		check(PackDialogue.key('roses','pico',false)=='roses-pico-censored' && PackDialogue.key('roses','erect',true)==null,'mix and censorship');
		var lines = PackDialogue.read({dialogue:[{speaker:'pico-pixel',text:['a','b']}]});
		check(lines.join('|')==':pico:a|:pico:b','dialogue pages');
		var bundled = PackDialogue.read({dialogue:[{portrait:'senpai-pixel',text:' First: second '},
			{portrait:'bf-pixel',text:'Reply'}, {portrait:'gf',text:' '}]});
		check(bundled.join('|')==':dad:First: second|:bf:Reply','bundled dialogue portraits and punctuation');
	}
	static function main() {
		nativeEvents();
		movies();
		scoring(); taps(); library(Sys.args()[0]);
		Sys.println('PASS '+count+' Preview compatibility checks');
	}
}
