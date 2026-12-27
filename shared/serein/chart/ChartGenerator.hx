package serein.chart;

import serein.chart.AudioAnalysis.AudioFeatures;

typedef GeneratorConfig = {
    var songName:String;
    var bpm:Float;
    @:optional var autoBpm:Bool;
    var speed:Float;
    var offsetMs:Float;
    var grid:Int;
    var difficulty:Int;
    var sensitivity:Float;
    var sustains:Bool;
    var sharedMode:String;
}
typedef GeneratorTrack = { var role:String; var features:AudioFeatures; }
typedef GeneratorResult = {
    var song:Dynamic;
    var noteCount:Int;
    var counts:Map<String, Int>;
    var durationMs:Float;
    var warnings:Array<String>;
}
private typedef Candidate = { var time:Float; var end:Float; var strength:Float; var brightness:Float; var role:String; }

/** Original Serein generator. Onset/energy heuristics create an editable chart, not a transcription guarantee. */
class ChartGenerator {
    public static function defaults(?songName:String = 'generated-song'):GeneratorConfig {
        return {songName:songName,bpm:120,speed:1,offsetMs:0,grid:16,difficulty:1,sensitivity:1,sustains:true,sharedMode:'alternate'};
    }
    static inline function finite(value:Float):Bool return !Math.isNaN(value) && Math.isFinite(value);
    public static function validate(config:GeneratorConfig):Void {
        if (config == null || config.songName == null || StringTools.trim(config.songName).length == 0) throw 'Enter a song name.';
        if (!finite(config.bpm) || config.bpm < 30 || config.bpm > 400) throw 'BPM must be between 30 and 400.';
        if (!finite(config.speed) || config.speed < 0.25 || config.speed > 5) throw 'Scroll speed must be between 0.25 and 5.';
        if (!finite(config.offsetMs) || Math.abs(config.offsetMs) > 5000) throw 'Offset must be between -5000 and 5000 ms.';
        if ([4,8,16,32].indexOf(config.grid) < 0) throw 'Snap must be 1/4, 1/8, 1/16 or 1/32.';
        if (config.difficulty < 0 || config.difficulty > 2) throw 'Choose Easy, Normal or Hard.';
        if (!finite(config.sensitivity) || config.sensitivity < 0.5 || config.sensitivity > 2) throw 'Sensitivity must be between 0.5 and 2.';
        if (['alternate','player','opponent'].indexOf(config.sharedMode) < 0) throw 'Choose how to assign shared vocals.';
    }

    public static function estimateTempo(f:AudioFeatures, reference:Float):Float
        return tempoReport(f,reference).bpm;

    /** A fallback is not a detection. Group neighbouring bins to tolerate hop rounding. */
    public static function tempoReport(f:AudioFeatures, reference:Float):{bpm:Float,detected:Bool,intervals:Int} {
        if (!finite(reference) || reference < 30 || reference > 400) reference = 120;
        var fallback = {bpm:reference,detected:false,intervals:0};
        if (f == null || f.flux == null || !finite(f.hopMs) || f.hopMs <= 0) return fallback;
        var peak = 0.0;
        for (v in f.flux) if (finite(v)) peak = Math.max(peak,v);
        if (peak <= 0) return fallback;
        var times:Array<Float> = [];
        for (i in 1...f.flux.length-1) {
            var v = f.flux[i];
            if (v >= peak*0.12 && v > f.flux[i-1] && v >= f.flux[i+1]
                && (times.length == 0 || i*f.hopMs-times[times.length-1]>=100)) times.push(i*f.hopMs);
        }
        var votes:Array<Int> = [for (_ in 0...401) 0];
        var total = 0;
        for (i in 1...times.length) {
            var gap = times[i]-times[i-1];
            if (!finite(gap) || gap < 100 || gap > 2000) continue;
            var bpm = 60000/gap;
            while (bpm < reference*0.7071) bpm *= 2;
            while (bpm > reference*1.4142) bpm /= 2;
            var bin = Math.round(bpm);
            if (bin >= 30 && bin <= 400) {votes[bin]++;total++;}
        }
        fallback.intervals = total;
        if (total < 4) return fallback;
        var best = reference, score = 0;
        for (i in 30...401) {
            if (votes[i] == 0) continue;
            var radius = Std.int(Math.max(1, Math.min(8, Math.ceil(i*i*f.hopMs/60000))));
            var first = Std.int(Math.max(30,i-radius));
            var end = Std.int(Math.min(401,i+radius+1));
            var hits = 0, weighted = 0.0;
            for (bin in first...end) {
                hits += votes[bin];
                weighted += bin*votes[bin];
            }
            var candidate = weighted / hits;
            if (hits > score || (hits == score && Math.abs(candidate-reference) < Math.abs(best-reference))) {
                best = candidate;
                score = hits;
            }
        }
        if (score < Math.max(3, total*0.25)) return fallback;
        return {bpm:Math.round(best*10)/10,detected:true,intervals:total};
    }

    public static function generate(config:GeneratorConfig, tracks:Array<GeneratorTrack>, durationMs:Float,
        ?cancelled:Void->Bool):GeneratorResult {
        validate(config);
        if (!finite(durationMs) || durationMs <= 0) throw 'The instrumental has no duration.';
        if (tracks == null || tracks.length == 0) throw 'Load Vocals.ogg or separate BF and Opponent vocals.';
        var result:GeneratorResult = {song:null,noteCount:0,counts:new Map(),durationMs:durationMs,warnings:[]};
        var beat = 60000 / config.bpm;
        var snap = beat * 4 / config.grid;
        var minGap = Math.max(snap, [250.0,125.0,83.333333][config.difficulty]);
        // Filter strongest competing onsets first; low-level noise cannot displace a nearby vocal attack.
        var all:Array<Candidate> = [];
        var seenRoles = new Map<String,Bool>();
        for (track in tracks) {
            if (track == null || ['shared','player','opponent','gf'].indexOf(track.role) < 0 || seenRoles.exists(track.role))
                throw 'Invalid or duplicate vocal role.';
            seenRoles.set(track.role,true);
            var f = track.features;
            if (f == null || !finite(f.hopMs) || f.hopMs <= 0 || !finite(f.durationMs) || f.durationMs <= 0
                || f.rms.length != f.flux.length || f.rms.length != f.brightness.length || f.rms.length == 0)
                throw 'Invalid audio analysis for ' + track.role + '.';
            if (Math.abs(f.durationMs - durationMs) > 1000)
                result.warnings.push(track.role + ' length differs from Inst.ogg by more than 1 second; check alignment.');
            var maxEnergy = 0.0, maxFlux = 0.0;
            for (i in 0...f.rms.length) {
                if (!finite(f.rms[i]) || !finite(f.flux[i]) || !finite(f.brightness[i]) || f.rms[i] < 0 || f.flux[i] < 0)
                    throw 'Invalid audio feature value.';
                maxEnergy = Math.max(maxEnergy,f.rms[i]); maxFlux = Math.max(maxFlux,f.flux[i]);
            }
            if (maxEnergy < 0.0005) {result.warnings.push(track.role + ' is silent; no notes were generated for it.');continue;}
            var floor = Math.max(0.0005,maxEnergy * 0.045 / config.sensitivity);
            var radius = Std.int(Math.max(1,Math.round(20 / f.hopMs)));
            var localRadius = Std.int(Math.max(2,Math.round(180 / f.hopMs)));
            var prefix = [0.0];
            for (v in f.flux) prefix.push(prefix[prefix.length-1] + v);
            for (i in 0...f.rms.length) {
                if (i % 64 == 0 && cancelled != null && cancelled()) throw 'Generation cancelled.';
                if (i * f.hopMs >= durationMs || f.rms[i] < floor) continue;
                var a = Std.int(Math.max(0,i-localRadius)), b = Std.int(Math.min(f.rms.length,i+localRadius+1));
                var mean = (prefix[b]-prefix[a]) / (b-a);
                var threshold = Math.max(maxFlux * 0.045, mean * 1.55) / config.sensitivity;
                // Include a phrase's first audible frame even when its attack is very gradual.
                var phraseStart = i == 0 || (i >= 3 && f.rms[i-1] < floor && f.rms[i-2] < floor && f.rms[i-3] < floor);
                if (!phraseStart && (f.flux[i] <= threshold || f.flux[i] <= 0.00002)) continue;
                var peak = true;
                if (!phraseStart) for (j in Std.int(Math.max(0,i-radius))...Std.int(Math.min(f.rms.length,i+radius+1))) {
                    if (f.flux[j] > f.flux[i] || (j < i && f.flux[j] == f.flux[i])) {peak=false;break;}
                }
                if (!peak) continue;
                var end = i + 1, quiet = 0;
                var holdFloor = Math.max(floor,f.rms[i] * 0.22);
                var maximum = Std.int(Math.min(f.rms.length, i + Math.ceil(4 * beat / f.hopMs)));
                while (end < maximum) {
                    if (f.rms[end] < holdFloor) quiet++; else quiet=0;
                    if (quiet * f.hopMs >= 60) {end-=quiet;break;}
                    end++;
                }
                var time = Math.round((i * f.hopMs + config.offsetMs) / snap) * snap;
                // Negative offsets can legitimately put the first onset before the playable chart.
                if (time < 0 || time >= durationMs || time - config.offsetMs >= durationMs) continue;
                var role = track.role;
                if (role == 'shared') role = config.sharedMode == 'alternate'
                    ? (Std.int(Math.floor(time / (beat * 4))) % 2 == 0 ? 'opponent' : 'player') : config.sharedMode;
                all.push({time:time,end:Math.min(durationMs,Math.min(durationMs,end*f.hopMs)+config.offsetMs),
                    strength:f.flux[i]+f.rms[i]*0.1,brightness:f.brightness[i],role:role});
            }
        }
        if (seenRoles.exists('shared') && (seenRoles.exists('player') || seenRoles.exists('opponent') || seenRoles.exists('gf')))
            throw 'Use shared vocals or separate stems, not both at once.';
        if (seenRoles.exists('shared')) result.warnings.push('Shared vocals use '+config.sharedMode+' assignment. Singer separation is not inferred from a mixed track.');
        all.sort((a,b)->a.strength==b.strength ? (a.time<b.time?-1:a.time>b.time?1:Reflect.compare(a.role,b.role)) : (a.strength>b.strength?-1:1));
        var accepted:Array<Candidate> = [];
        var bins = new Map<String,Array<Float>>();
        for (candidate in all) {
            if (cancelled != null && cancelled()) throw 'Generation cancelled.';
            var bin = Std.int(Math.floor(candidate.time/minGap));
            var blocked = false;
            for (i in bin-1...bin+2) {
                var nearby = bins.get(candidate.role+':'+i);
                if (nearby != null) for (time in nearby) if (Math.abs(time-candidate.time)<minGap-0.01) {blocked=true;break;}
            }
            if (blocked) continue;
            var key=candidate.role+':'+bin;
            if (!bins.exists(key)) bins.set(key,[]);
            bins.get(key).push(candidate.time); accepted.push(candidate);
        }
        accepted.sort((a,b)->a.time==b.time ? Reflect.compare(a.role,b.role) : (a.time<b.time?-1:1));
        var sectionCount=Std.int(Math.max(1,Math.ceil(Math.max(0,durationMs+config.offsetMs)/(beat*4))));
        var sections:Array<Dynamic>=[for (_ in 0...sectionCount) {sectionNotes:[],sectionBeats:4.0,mustHitSection:true,gfSection:false,bpm:config.bpm,changeBPM:false,altAnim:false}];
        var previousLane=new Map<String,Int>(), run=new Map<String,Int>(), sequence=new Map<String,Int>();
        var nextOnset=new Map<String,Float>();
        var nextTimes:Array<Float>=[];nextTimes.resize(accepted.length);
        var index=accepted.length;
        while(index-->0) {var n=accepted[index];nextTimes[index]=nextOnset.exists(n.role)?nextOnset.get(n.role):durationMs;nextOnset.set(n.role,n.time);}
        var pattern=[0,1,2,3,2,1,3,0];
        for (i in 0...accepted.length) {
            var candidate=accepted[i], role=candidate.role;
            var step=sequence.exists(role)?sequence.get(role):0;sequence.set(role,step+1);
            // Brightness influences a reproducible pattern; this is intentionally not labelled pitch transcription.
            var lane=(pattern[step%pattern.length]+Std.int(Math.max(0,Math.min(1,candidate.brightness))*3))%4;
            var repeats=previousLane.exists(role)&&previousLane.get(role)==lane ? run.get(role)+1:1;
            if (repeats>2) {lane=(lane+1+(step%2))%4;repeats=1;}
            previousLane.set(role,lane);run.set(role,repeats);
            var end=Math.min(candidate.end,nextTimes[i]-snap);
            var sustain=config.sustains ? Math.floor((end-candidate.time)/snap)*snap:0;
            if (sustain<Math.max(beat*0.5,snap*2)) sustain=0;
            sustain=Math.max(0,Math.min(sustain,durationMs-candidate.time));
            var column=lane+(role=='player'?0:role=='opponent'?4:8);
            var section=Std.int(Math.floor(candidate.time/(beat*4)));
            if(section>=sections.length) continue;
            (cast sections[section].sectionNotes:Array<Dynamic>).push([roundMs(candidate.time),column,roundMs(sustain),'']);
            result.counts.set(role,(result.counts.exists(role)?result.counts.get(role):0)+1);result.noteCount++;
        }
        for(section in sections) {
            var player=0,opponent=0;
            for(note in (cast section.sectionNotes:Array<Dynamic>)) {if(note[1]<4)player++;else if(note[1]<8)opponent++;}
            section.mustHitSection=player>=opponent; // Camera focus only; psych_v1 columns remain absolute.
        }
        result.song={song:StringTools.trim(config.songName),notes:sections,events:[],bpm:config.bpm,needsVoices:true,
            audioMode:seenRoles.exists('shared')?'mixed':'split',
            speed:config.speed,offset:config.offsetMs,player1:'bf',player2:'dad',gfVersion:'gf',stage:'stage',format:'psych_v1',
            sereinGenerator:{version:1,method:'multiband-onsets',difficulty:['easy','normal','hard'][config.difficulty],grid:config.grid}};
        if(result.noteCount==0) result.warnings.push('No vocal onsets passed the threshold. Check the stems or increase sensitivity.');
        return result;
    }
    static inline function roundMs(value:Float):Float return Math.round(value*1000)/1000;
    public static function slug(name:String):String {
        var result=~/[^a-z0-9_-]+/g.replace(StringTools.trim(name).toLowerCase(),'-');
        while(StringTools.startsWith(result,'-'))result=result.substr(1);
        while(StringTools.endsWith(result,'-'))result=result.substr(0,result.length-1);
        result=result.length==0?'generated-song':result.substr(0,80);
        // These names are device handles even when used as directory components on Windows.
        if(~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])$/.match(result))result+='-song';
        return result;
    }
}
