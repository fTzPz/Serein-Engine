package backend.chartgen;

import backend.chartgen.AudioAnalysis.AudioFeatures;
import backend.chartgen.AudioAnalysis.AudioOnset;

class ChartGeneratorSettings
{
    public var song:String = 'My Song';
    public var bpm:Float = 120;
    public var autoBpm:Bool = false;
    public var grid:Int = 16;
    public var beatOffset:Float = 0;
    public var speed:Float = 2.6;
    public var density:String = 'Normal';
    public var sensitivity:Float = 0.6;
    public var sustains:Bool = true;
    public var seed:Int = 1;
    public var mixedAssignment:String = 'Alternate';
    public var player:String = 'bf';
    public var opponent:String = 'dad';
    public var girlfriend:String = 'gf';
    public var stage:String = 'stage';
    public var audioMode:String = 'mixed';
    public function new() {}
}

typedef GeneratedChart = {
    var song:Dynamic;
    var counts:Array<Int>;
    var holds:Int;
    var warnings:Array<String>;
    var duration:Float;
}

/** Turns measured vocal attacks into a deterministic, editable draft.
 * It does not pretend to identify singers inside an already mixed track. */
class ChartGenerator
{
    public static function generate(tracks:Map<String, AudioFeatures>, config:ChartGeneratorSettings):GeneratedChart
    {
        validate(config);
        if (tracks == null || !tracks.exists('inst') || tracks.get('inst') == null) throw 'Load Inst.ogg before generating a chart.';
        var instrumental = tracks.get('inst');
        if (!Math.isFinite(instrumental.duration) || instrumental.duration <= 0) throw 'The instrumental is empty.';
        var mode = config.audioMode;
        var roles = mode == 'mixed' ? ['mixed'] : ['player', 'opponent', 'girlfriend'];
        var hasVocals = false;
        for (role in roles) if (tracks.exists(role) && tracks.get(role) != null && tracks.get(role).onsets != null) hasVocals = true;
        if (!hasVocals) throw mode == 'mixed' ? 'Load Vocals.ogg for Mixed mode.' : 'Load at least one BF, GF or Opponent vocal stem.';
        var bpm = config.autoBpm ? estimateBpm(instrumental.onsets, config.bpm) : config.bpm;
        var beat = 60000 / bpm, snap = beat * 4 / config.grid;
        var minimumGap = Math.max(65, config.density == 'Easy' ? beat / 2 : config.density == 'Hard' ? beat / 8 : beat / 4);
        var baseStrength = config.density == 'Easy' ? 0.16 : config.density == 'Hard' ? 0.025 : 0.07;
        // Keep the historical default at 0.6; higher sensitivity accepts quieter attacks.
        var minimumStrength = baseStrength * (1.6 - config.sensitivity);
        var count = Std.int(Math.ceil(instrumental.duration / (beat * 4))) + 1;
        var sections:Array<Dynamic> = [for (_ in 0...count) {sectionNotes:[], sectionBeats:4, mustHitSection:true,
            altAnim:false, gfSection:false, bpm:bpm, changeBPM:false}];
        var result:GeneratedChart = {song:null, counts:[0, 0, 0], holds:0, warnings:[], duration:instrumental.duration};
        
        for (role in roles)
        {
            if (!tracks.exists(role)) continue;
            var track = tracks.get(role);
            if (track == null || track.onsets == null) continue;
            if (Math.abs(track.duration - instrumental.duration) > 1000)
                result.warnings.push(role + ' length differs from Inst by more than one second; check stem alignment.');
            var ordered = track.onsets.copy();
            ordered = ordered.filter(onset -> onset != null && Math.isFinite(onset.time) && Math.isFinite(onset.tone));
            ordered.sort((a, b) -> a.time < b.time ? -1 : a.time > b.time ? 1 : 0);
            var tones = [for (onset in ordered) if (onset.tone > 0) onset.tone];
            var thresholds = [for (p in [0.25, 0.5, 0.75]) AudioAnalysis.percentile(tones, p)];
            var candidates:Array<{time:Float, length:Float, strength:Float, tone:Float}> = [];
            for (onset in ordered)
            {
                if (!Math.isFinite(onset.time) || !Math.isFinite(onset.end) || !Math.isFinite(onset.strength) || !Math.isFinite(onset.tone) || onset.time < 0 || onset.strength < minimumStrength || onset.time >= instrumental.duration) continue;
                var time = config.beatOffset + Math.round((onset.time - config.beatOffset) / snap) * snap;
                if (time < 0 || time >= instrumental.duration) continue;
                var length:Float = 0;
                if (config.sustains)
                {
                    var available = Math.min(instrumental.duration, onset.end) - time;
                    if (available >= Math.max(160, snap * 1.5)) length = Math.max(0, Math.floor(available / snap) * snap - snap * 0.15);
                    length = Math.min(beat * 8, length);
                }
                var item = {time:time, length:length, strength:onset.strength, tone:onset.tone};
                if (candidates.length > 0 && time - candidates[candidates.length - 1].time < minimumGap - 0.01)
                {
                    if (item.strength > candidates[candidates.length - 1].strength) candidates[candidates.length - 1] = item;
                }
                else candidates.push(item);
            }
            var lastLane = -1, repeated = 0;
            for (i in 0...candidates.length)
            {
                var note = candidates[i], sectionIndex = Std.int(note.time / (beat * 4));
                var roleIndex = role == 'player' ? 0 : role == 'opponent' ? 1 : role == 'girlfriend' ? 2
                    : config.mixedAssignment == 'BF' ? 0 : config.mixedAssignment == 'Opponent' ? 1 : sectionIndex % 2;
                var lane = note.tone <= 0 ? (lastLane < 0 ? 0 : (lastLane + 1) % 4) : note.tone < thresholds[0] ? 0
                    : note.tone < thresholds[1] ? 1 : note.tone < thresholds[2] ? 2 : 3;
                if (note.tone <= 0 && lane == lastLane && repeated >= 2) lane = (lane + 1) % 4;
                repeated = lane == lastLane ? repeated + 1 : 1; lastLane = lane;
                if (i + 1 < candidates.length) note.length = Math.min(note.length, Math.max(0, candidates[i + 1].time - note.time - snap * 0.25));
                if (note.length < 100) note.length = 0;
                var column = lane + roleIndex * 4;
                var stored:Array<Dynamic> = [roundMs(note.time), column, roundMs(note.length), ''];
                (cast sections[sectionIndex].sectionNotes:Array<Dynamic>).push(stored);
                result.counts[roleIndex]++;
                if (note.length > 0) result.holds++;
            }
        }
        for (section in sections)
        {
            var notes:Array<Dynamic> = section.sectionNotes;
            notes.sort((a, b) -> a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : Std.int(a[1] - b[1]));
            var player = 0, opponent = 0, gf = 0;
            for (note in notes) if (note[1] < 4) player++; else if (note[1] < 8) opponent++; else gf++;
            // Psych columns 0..3 refer to the active side, not always BF.
            section.mustHitSection = player >= opponent;
            if (!section.mustHitSection)
                for (note in notes) if (note[1] < 8) note[1] = (Std.int(note[1]) + 4) % 8;
            notes.sort((a, b) -> a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : Std.int(a[1] - b[1]));
            section.gfSection = gf > 0 && player == 0 && opponent == 0;
        }
        if (result.counts[0] + result.counts[1] + result.counts[2] == 0)
            result.warnings.push('No vocal attacks were found. Check the files or increase Sensitivity.');
        if (config.autoBpm) result.warnings.push('Estimated BPM: ' + bpm + '. Verify against the instrumental; tempo changes are not inferred.');
        if (mode == 'mixed') result.warnings.push('Mixed vocals use ' + config.mixedAssignment.toLowerCase()
            + ' turn assignment. Review which character sings each phrase.');
        result.song = {song:StringTools.trim(config.song), notes:sections, events:[], bpm:bpm,
            needsVoices:true, speed:config.speed, offset:0, player1:config.player, player2:config.opponent,
            gfVersion:config.girlfriend, stage:config.stage, format:'psych_v1', audioMode:mode,
            arrowSkin:'', splashSkin:'', disableNoteRGB:false,
            sereinGenerator:{version:2, algorithm:'spectral-flux-tone-mapping', beatOffset:config.beatOffset,
                grid:config.grid, density:config.density, sensitivity:config.sensitivity, seed:config.seed, mixedAssignment:config.mixedAssignment}};
        if (result.counts[2] > 0)
            result.song.jsliceStrumLines = [
                {name:'Opponent', type:0, characters:[config.opponent], strumLinePos:0.17, strumScale:0.65, visible:true, inputPlayer:0},
                {name:'BF Player', type:1, characters:[config.player], strumLinePos:0.83, strumScale:0.65, visible:true, inputPlayer:1},
                {name:'GF', type:2, characters:[config.girlfriend], strumLinePos:0.5, strumScale:0.65, visible:true, inputPlayer:0}
            ];
        return result;
    }

    /** Estimate a constant tempo from consecutive measured instrumental attacks.
        Octave ambiguity is resolved toward the supplied reference tempo. */
    public static function estimateBpm(onsets:Array<AudioOnset>, reference:Float = 120):Float
    {
        if (!Math.isFinite(reference) || reference < 30 || reference > 400) reference = 120;
        if (onsets == null) return reference;
        var times = [for (o in onsets) if (o != null && Math.isFinite(o.time) && o.time >= 0) o.time];
        times.sort((a,b) -> a < b ? -1 : a > b ? 1 : 0);
        var votes:Array<Float> = [for (_ in 0...401) 0.0];
        var samples = 0;
        for (i in 1...times.length) {
            var gap = times[i] - times[i-1];
            if (gap < 100 || gap > 2000) continue;
            var tempo = 60000 / gap;
            while (tempo < reference * 0.7071) tempo *= 2;
            while (tempo > reference * 1.4142) tempo /= 2;
            var bin = Math.round(tempo);
            if (bin < 30 || bin > 400) continue;
            votes[bin]++;
            samples++;
        }
        if (samples < 4) return reference;
        var best = Math.round(reference), score:Float = 0;
        for (b in 30...401) {
            var weight = votes[b] + (b > 30 ? votes[b-1] * 0.5 : 0) + (b < 400 ? votes[b+1] * 0.5 : 0);
            if (weight > score || (weight == score && Math.abs(b-reference) < Math.abs(best-reference))) {
                best = b; score = weight;
            }
        }
        return score >= samples * 0.2 ? best : reference;
    }

    public static function validate(config:ChartGeneratorSettings):Void
    {
        if (config == null || config.song == null || StringTools.trim(config.song) == '') throw 'Enter a song name.';
        if (!Math.isFinite(config.bpm) || config.bpm < 30 || config.bpm > 400) throw 'BPM must be between 30 and 400.';
        if ([4, 8, 16, 32].indexOf(config.grid) < 0) throw 'Choose a 1/4, 1/8, 1/16 or 1/32 note grid.';
        if (!Math.isFinite(config.beatOffset) || Math.abs(config.beatOffset) > 5000) throw 'Beat offset must be within five seconds.';
        if (!Math.isFinite(config.speed) || config.speed < 0.1 || config.speed > 10) throw 'Scroll speed must be between 0.1 and 10.';
        if (['Easy', 'Normal', 'Hard'].indexOf(config.density) < 0) throw 'Choose a density preset.';
        if (!Math.isFinite(config.sensitivity) || config.sensitivity < 0 || config.sensitivity > 1) throw 'Sensitivity must be between zero and one.';
        if (['mixed', 'split'].indexOf(config.audioMode) < 0) throw 'Choose Mixed or Split vocals.';
        if (['Alternate', 'BF', 'Opponent'].indexOf(config.mixedAssignment) < 0) throw 'Choose a mixed-vocal turn assignment.';
    }
    static function roundMs(value:Float):Float return Math.round(value * 1000) / 1000;
}

