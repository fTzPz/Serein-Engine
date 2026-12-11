import haxe.io.Bytes;
import serein.chart.AudioAnalysis;
import serein.chart.ChartGenerator;
import serein.chart.OggVorbisInfo;

class ChartGeneratorTest {
    static var checks=0;
    static function ok(value:Bool,message:String):Void {checks++;if(!value)throw message;}
    static function throws(f:Void->Void,message:String):Void {var failed=false;try f() catch(_:Dynamic)failed=true;ok(failed,message);}
    static function pcm(rate:Int,channels:Int,duration:Float,times:Array<Float>,antiPhase:Bool=false):Bytes {
        var frames=Std.int(rate*duration),bytes=Bytes.alloc(frames*channels*2);
        for(frame in 0...frames) {
            var time=frame/rate,amplitude=0.0;
            for(start in times) if(time>=start && time<start+0.35) amplitude=0.65;
            var value=Std.int(Math.sin(2*Math.PI*440*time)*amplitude*32767);
            for(channel in 0...channels) {
                var v=antiPhase && channel%2==1?-value:value;
                var p=(frame*channels+channel)*2;bytes.set(p,v&255);bytes.set(p+1,(v>>8)&255);
            }
        }
        return bytes;
    }
    static function notes(song:Dynamic):Array<Dynamic> {
        var all:Array<Dynamic>=[];for(section in (cast song.notes:Array<Dynamic>)) for(n in (cast section.sectionNotes:Array<Dynamic>)) all.push(n);
        all.sort((a,b)->Reflect.compare(a[0],b[0]));return all;
    }
    static function main():Void {
        var config=ChartGenerator.defaults('Serein test');config.bpm=120;config.difficulty=2;
        var full=AudioAnalysis.fromPcm(pcm(8000,1,38,[1.0,2.0,35.0]),8000,1,16);
        var result=ChartGenerator.generate(config,[{role:'player',features:full}],full.durationMs);
        var all=notes(result.song);
        ok(all.length>=3,'Detect all three separated vocal phrases');
        for(time in [1000.0,2000.0,35000.0])ok(all.filter(n->Math.abs(n[0]-time)<100).length>0,'Detect phrase at '+time+' ms, including after 30 s');
        ok(result.durationMs==38000,'Use complete decoded duration');
        ok(result.song.audioMode=='split','Persist split audio selection with the generated chart');
        ok(haxe.Json.stringify(result.song)==haxe.Json.stringify(ChartGenerator.generate(config,[{role:'player',features:full}],full.durationMs).song),'Generation must be deterministic');
        var anti=AudioAnalysis.fromPcm(pcm(16000,2,4,[1.0,2.0],true),16000,2,16);
        var stereo=ChartGenerator.generate(config,[{role:'opponent',features:anti},{role:'gf',features:anti}],4000);
        var ns=notes(stereo.song);
        ok(ns.filter(n->n[1]>=4&&n[1]<8).length>=2,'Anti-phase stereo opponent must not cancel');
        ok(ns.filter(n->n[1]>=8&&n[1]<12).length>=2,'Independent GF must retain Serein columns 8..11');
        for(n in ns){ok(n[0]>=0&&n[0]<=4000,'Bound note times');ok(n[2]>=0&&n[0]+n[2]<=4000,'Bound sustains');}
        var silence=AudioAnalysis.fromPcm(Bytes.alloc(8000*2),8000,1,16);
        ok(ChartGenerator.generate(config,[{role:'shared',features:silence}],1000).noteCount==0,'Do not invent notes in silence');
        config.offsetMs=250;
        var shifted=notes(ChartGenerator.generate(config,[{role:'player',features:anti}],4000).song);
        ok(shifted.filter(n->Math.abs(n[0]-1250)<100).length>0,'Apply audio offset once');
        for (offset in [-375.0,0.0,250.0,365.0]) {
            config.offsetMs=offset;
            var timed=ChartGenerator.generate(config,[{role:'player',features:anti}],4000);
            var onsets=notes(timed.song);
            for (rate in [0.5,1.0,1.5,2.0]) {
                #if serein_runtime_offset
                var clockOffset=RuntimeOffset.fromPlaybackRate(timed.song,rate);
                #else
                var clockOffset:Float=timed.song.offset;
                #end
                for (audioOnset in [1000.0,2000.0]) {
                    // Observe the source-audio position where gameplay's conductor
                    // crosses a generated note, allowing only half a snap interval.
                    var nearest=Math.POSITIVE_INFINITY;
                    for (note in onsets) nearest=Math.min(nearest,Math.abs(note[0]-clockOffset-audioOnset));
                    ok(nearest<=62.501,'Audible onset alignment at offset '+offset+' and rate '+rate);
                }
                for (note in onsets) {
                    ok(note[0]>=0 && note[2]>=0,'Offset never creates negative chart time or hold length');
                    ok(note[0]+note[2]-clockOffset<=4000.001,'Offset sustain ends within the instrumental');
                }
            }
        }
        config.offsetMs=-1500;
        var preroll=notes(ChartGenerator.generate(config,[{role:'player',features:anti}],4000).song);
        ok(preroll.length>0 && preroll.filter(n->n[0]<0).length==0,'Discard pre-origin notes while retaining later phrases with negative offset');
        config.offsetMs=0;config.sharedMode='alternate';
        var shared=ChartGenerator.generate(config,[{role:'shared',features:full}],38000);
        ok(shared.song.audioMode=='mixed','Persist mixed audio selection with the generated chart');
        ok(shared.counts.exists('opponent')&&shared.counts.exists('player'),'Shared vocals alternate by four-beat sections');
        throws(()->ChartGenerator.generate(config,[{role:'shared',features:full},{role:'player',features:full}],38000),'Reject doubled shared/split inputs');
        throws(()->ChartGenerator.generate(config,[{role:'player',features:full}],38000,()->true),'Cancellation must interrupt generation');
        throws(()->AudioAnalysis.fromPcm(pcm(8000,1,1,[0.0]),8000,1,16,()->true),'Cancellation must interrupt PCM analysis');
        config.bpm=Math.NaN;
        throws(()->ChartGenerator.generate(config,[{role:'player',features:full}],38000),'Reject NaN BPM');
        config.bpm=120;config.grid=0;
        throws(()->ChartGenerator.generate(config,[{role:'player',features:full}],38000),'Reject invalid snap');
        ok(ChartGenerator.slug('../../my song')=='my-song','Output folder must be a safe component');
        throws(()->OggVorbisInfo.inspect(Bytes.ofString('invalid audio')),'Reject non-audio input');
        if(Sys.args().length>0){
            var ogg=sys.io.File.getBytes(Sys.args()[0]);var info=OggVorbisInfo.inspect(ogg);
            ok(info.sampleRate==22050&&info.channels==1,'Read real Vorbis rate and channels');
            ok(Math.abs(info.durationMs-2000)<50,'Read real Vorbis duration');
            throws(()->OggVorbisInfo.inspect(ogg.sub(0,ogg.length-10)),'Reject truncated audio before native decode');
        }
        Sys.println('PASS: '+checks+' chart generator behavioral checks.');
    }
}
