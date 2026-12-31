package serein.converter;

import haxe.Json;
using StringTools;

typedef ConversionResult = {
    var sourceFormat:String;
    var charts:Map<String, Dynamic>;
    var warnings:Array<String>;
    var unsupported:Array<Dynamic>;
    var noteCount:Int;
}

/** Pure chart conversion; no scripts are executed and the source objects are never edited. */
class ChartConverter {
    static inline var MAX_TIME:Float = 86400000;
    static inline var MAX_SECTIONS:Int = 50000;
    static inline var MAX_NOTES:Int = 1000000;

    public static function parse(text:String):Dynamic {
        if (text == null || text.length > 64 * 1024 * 1024) throw 'Chart is missing or exceeds 64 MiB.';
        text = text.trim();
        if (text.charCodeAt(0) == 0xFEFF) text = text.substr(1);
        try return Json.parse(text) catch (e:Dynamic) { throw 'Invalid JSON: ' + Std.string(e); }
    }

    public static function detect(raw:Dynamic):String {
        if (raw == null) throw 'Empty chart.';
        if (Std.isOfType(raw.strumLines, Array)) return 'Codename';
        var song = unwrap(raw);
        if (Std.isOfType(song.notes, Array)) {
            var notes = list(song.notes);
            if (notes.length == 0 || notes[0].sectionNotes != null) return 'Psych';
        }
        if (raw.notes != null && !Std.isOfType(raw.notes, Array) && raw.scrollSpeed != null) return 'V-Slice';
        throw 'Unrecognized chart. Select a Psych, Codename or V-Slice chart JSON.';
    }

    public static function convert(raw:Dynamic, ?metadata:Dynamic):ConversionResult {
        var format = detect(raw);
        // Parse into an independent object graph. Do not normalize via BasicChart:
        // Serein needs the original lane numbers, hold lengths and custom event payloads.
        #if moonchart
        if (format == 'V-Slice') {
            if (metadata == null) throw 'V-Slice requires matching metadata.';
            var parsed = new moonchart.formats.fnf.FNFVSlice().fromJson(Json.stringify(raw), Json.stringify(metadata));
            raw = parsed.data;
            metadata = parsed.meta;
        } else
        #end
        {
            raw = Json.parse(Json.stringify(raw));
            metadata = metadata == null ? null : Json.parse(Json.stringify(metadata));
        }
        var result:ConversionResult = {sourceFormat:format, charts:[], warnings:[], unsupported:[], noteCount:0};
        switch (result.sourceFormat) {
            case 'Psych': result.charts.set('normal', psych(unwrap(raw), result));
            case 'Codename': result.charts.set('normal', codename(raw, metadata, result));
            case 'V-Slice': vslice(raw, metadata, result);
        }
        for (song in result.charts) for (section in list(song.notes)) result.noteCount += list(section.sectionNotes).length;
        if (result.noteCount > MAX_NOTES) throw 'Chart exceeds the one million note limit.';
        if (result.unsupported.length > 0) warn(result, 'Unmapped events are preserved in unsupported-events.json; they are not activated automatically.');
        warn(result, 'Chart conversion does not port Lua/HScript, stages, shaders, characters or audio.');
        return result;
    }

    static function unwrap(raw:Dynamic):Dynamic
        return raw.song != null && !Std.isOfType(raw.song, String) ? raw.song : raw;

    static function list(v:Dynamic):Array<Dynamic> return Std.isOfType(v, Array) ? cast v : [];
    static function num(v:Dynamic, label:String, ?fallback:Null<Float>):Float {
        if (v == null && fallback != null) return fallback;
        if (!Std.isOfType(v, Int) && !Std.isOfType(v, Float)) throw label + ' must be a number.';
        var n:Float = v;
        if (!Math.isFinite(n)) throw label + ' must be finite.';
        return n;
    }
    static function positive(v:Dynamic, label:String, ?fallback:Null<Float>):Float {
        var n = num(v, label, fallback);
        if (n <= 0) throw label + ' must be positive.';
        return n;
    }
    static function time(v:Dynamic, label:String):Float {
        var n = num(v, label);
        if (n < 0 || n > MAX_TIME) throw label + ' is outside 0..24 hours.';
        return n;
    }
    static function lane(v:Dynamic, max:Int):Int {
        var n = num(v, 'Note lane');
        if (n < 0 || n > max || n != Math.floor(n)) throw 'Unsupported note lane: ' + n;
        return Std.int(n);
    }
    static function str(v:Dynamic, fallback:String):String return Std.isOfType(v, String) ? cast v : fallback;
    static function warn(r:ConversionResult, text:String):Void { if (!r.warnings.contains(text)) r.warnings.push(text); }
    static function compare(a:Float, b:Float):Int return a < b ? -1 : a > b ? 1 : 0;
    static function typeName(v:Dynamic):String {
        if (v == null || v == false) return '';
        if (Std.isOfType(v, String)) return v;
        if (v == true) return 'Alt Animation';
        var names = ['', 'Alt Animation', 'Hey!', 'Hurt Note', 'GF Sing', 'No Animation'];
        var i = lane(v, names.length - 1);
        return names[i];
    }
    static function note(t:Dynamic, d:Dynamic, len:Dynamic, kind:Dynamic):Array<Dynamic> {
        var at = time(t, 'Note time'), hold = num(len, 'Sustain', 0);
        if (hold < 0 || at + hold > MAX_TIME) throw 'Invalid sustain length.';
        return [at, lane(d, 11), hold, typeName(kind)];
    }

    static function psych(song:Dynamic, r:ConversionResult):Dynamic {
        var bpm = positive(song.bpm, 'BPM'), initial = bpm, at:Float = 0;
        var absolute = str(song.format, '').startsWith('psych_v1');
        var sections:Array<Dynamic> = [], events:Array<Dynamic> = list(song.events).copy();
        if (list(song.notes).length > MAX_SECTIONS) throw 'Too many sections.';
        for (sec in list(song.notes)) {
            if (!Std.isOfType(sec.sectionNotes, Array)) throw 'Section has no sectionNotes array.';
            if (sec.changeBPM == true) bpm = positive(sec.bpm, 'Section BPM');
            var beats = sec.sectionBeats != null ? positive(sec.sectionBeats, 'Section beats') : positive(sec.lengthInSteps, 'Section steps', 16) / 4;
            var out:Dynamic = {sectionNotes:[], sectionBeats:beats, mustHitSection:sec.mustHitSection == true,
                changeBPM:sec.changeBPM == true, bpm:bpm, gfSection:false, altAnim:false};
            for (value in list(sec.sectionNotes)) {
                var n = list(value);
                if (n.length < 3) throw 'Malformed Psych note.';
                if (num(n[1], 'Note lane') < 0) {
                    if (n.length < 5) throw 'Malformed legacy event note.';
                    events.push([time(n[0], 'Event time'), [[n[2], n[3], n[4]]]]); continue;
                }
                var d = lane(n[1], 11);
                var player = absolute ? d < 4 : (d < 4) == (sec.mustHitSection == true);
                var gf = d >= 8 || (sec.gfSection == true && player == (sec.mustHitSection == true));
                var converted = note(n[0], gf ? d % 4 + 8 : d % 4 + (player ? 0 : 4), n[2], n.length > 3 ? n[3] : null);
                if (sec.altAnim == true && !player && converted[3] == '') converted[3] = 'Alt Animation';
                out.sectionNotes.push(converted);
            }
            sections.push(out); at += beats * 60000 / bpm;
            if (at > MAX_TIME) throw 'Chart exceeds 24 hours.';
        }
        for (e in events) {
            var entry = list(e);
            if (entry.length < 2 || !Std.isOfType(entry[1], Array)) throw 'Malformed Psych event.';
            time(entry[0], 'Event time');
            for (detail in list(entry[1])) if (list(detail).length < 3) throw 'Malformed Psych event values.';
        }
        haxe.ds.ArraySort.sort(events,(a,b) -> compare(a[0], b[0]));
        song.notes = sections; song.events = events; song.bpm = initial; song.format = 'psych_v1';
        song.song = str(song.song, 'converted-song'); song.speed = positive(song.speed, 'Scroll speed', 1);
        song.needsVoices = song.needsVoices != false; song.offset = num(song.offset, 'Offset', 0);
        song.player1 = str(song.player1, 'bf'); song.player2 = str(song.player2, 'dad');
        song.gfVersion = str(song.gfVersion, str(song.player3, 'gf')); song.stage = str(song.stage, 'stage');
        return song;
    }

    static function timing(changes:Array<Dynamic>):Array<Dynamic> {
        if (changes.length == 0) throw 'Metadata needs at least one BPM change.';
        for (c in changes) { c.t = time(c.t, 'BPM time'); c.bpm = positive(c.bpm, 'BPM'); }
        changes.sort((a,b) -> compare(a.t,b.t));
        if (changes[0].t != 0) throw 'Initial BPM must start at 0 ms.';
        for (i in 1...changes.length) if (changes[i].t == changes[i-1].t) throw 'Conflicting BPM changes at the same time.';
        return changes;
    }

    /** Split sections exactly at BPM and camera changes, including changes inside a measure. */
    static function build(notes:Array<Dynamic>, changes:Array<Dynamic>, cameras:Array<Dynamic>, events:Array<Dynamic>, info:Dynamic):Dynamic {
        changes = timing(changes);
        notes.sort((a,b) -> compare(a[0], b[0])); haxe.ds.ArraySort.sort(cameras,(a,b) -> compare(a.t,b.t));
        var end:Float = 0;
        for (n in notes) end = Math.max(end, n[0] + n[2]);
        for (c in changes) end = Math.max(end, c.t);
        for (c in cameras) end = Math.max(end, c.t);
        for (e in events) end = Math.max(end, e[0]);
        var sections:Array<Dynamic> = [], at:Float = 0, ci = 0, ni = 0, fi = 0, focus = 0, previous:Float = -1;
        while (at <= end) {
            if (sections.length >= MAX_SECTIONS) throw 'Chart would create too many sections.';
            while (ci + 1 < changes.length && changes[ci + 1].t <= at) ci++;
            while (fi < cameras.length && cameras[fi].t <= at) focus = cameras[fi++].role;
            var bpm:Float = changes[ci].bpm, finish = at + 240000 / bpm;
            if (ci + 1 < changes.length) finish = Math.min(finish, changes[ci + 1].t);
            if (fi < cameras.length) finish = Math.min(finish, cameras[fi].t);
            if (finish <= at) throw 'Timing cannot advance.';
            var sec:Dynamic = {sectionNotes:[], sectionBeats:(finish-at)*bpm/60000,
                mustHitSection:focus == 0, gfSection:focus == 2, changeBPM:bpm != previous, bpm:bpm};
            // GF notes have their own lane; gfSection would make the focused main side sing too.
            sec.gfSection = false;
            while (ni < notes.length && notes[ni][0] < finish) sec.sectionNotes.push(notes[ni++]);
            sections.push(sec); previous = bpm; at = finish;
        }
        info.notes = sections; info.events = events; info.bpm = changes[0].bpm;
        info.format = 'psych_v1'; info.needsVoices = true; info.offset = 0;
        return info;
    }

    static function codename(raw:Dynamic, external:Dynamic, r:ConversionResult):Dynamic {
        var meta:Dynamic = external == null ? {} : external;
        if (raw.meta != null) for (key in Reflect.fields(raw.meta)) Reflect.setField(meta,key,Reflect.field(raw.meta,key));
        if (num(meta.stepsPerBeat, 'Steps per beat', 4) != 4 || num(meta.beatsPerMeasure, 'Beats per measure', 4) != 4)
            throw 'Only 4/4 Codename time signatures are supported.';
        var changes:Array<Dynamic> = [{t:0.0,bpm:positive(meta.bpm,'Metadata BPM')}], notes:Array<Dynamic> = [], cameras:Array<Dynamic> = [], events:Array<Dynamic> = [];
        var seen = new Map<Int,Bool>(), chars = ['dad','bf','gf'];
        for (line in list(raw.strumLines)) {
            var role = lane(line.type,2);
            if (seen.exists(role)) throw 'Multiple strumlines for one role need a manual port; they will not be merged.';
            seen.set(role,true);
            if (num(line.keyCount,'Key count',4) != 4) throw 'Only four keys per strumline are supported.';
            if (list(line.characters).length > 1) warn(r,'Only the first character of a Codename strumline is selected.');
            if (list(line.characters).length > 0) chars[role] = str(line.characters[0],chars[role]);
            for (n in list(line.notes)) {
                var kind:Dynamic = n.type == null ? 0 : n.type;
                if (!Std.isOfType(kind,String)) {
                    var id = lane(kind,list(raw.noteTypes).length);
                    kind = id == 0 ? '' : list(raw.noteTypes)[id-1];
                }
                notes.push(note(n.time,lane(n.id,3)+(role == 1 ? 0 : role == 0 ? 4 : 8),n.sLen,kind));
            }
        }
        if (!seen.exists(1)) throw 'Codename chart has no player strumline.';
        for (e in list(raw.events)) {
            var at = time(e.time,'Event time'), params = list(e.params);
            switch (str(e.name,'')) {
                case 'BPM Change':
                    var bpm = positive(params[0],'Event BPM');
                    if (at == 0) changes[0].bpm = bpm; else changes.push({t:at,bpm:bpm});
                case 'Camera Movement':
                    var index = lane(params[0],list(raw.strumLines).length-1);
                    var role = lane(raw.strumLines[index].type,2);
                    if (role == 2) { r.unsupported.push(e); warn(r,'GF camera targeting requires manual setup.'); }
                    else cameras.push({t:at,role:role == 1 ? 0 : 1});
                case 'Continuous BPM Change', 'Time Signature Change': throw 'Continuous BPM/time signature changes need a manual port.';
                default: r.unsupported.push(e);
            }
        }
        return build(notes,changes,cameras,events,{song:str(meta.name,'converted-song'),speed:positive(raw.scrollSpeed,'Scroll speed',1),
            player1:chars[1],player2:chars[0],gfVersion:chars[2],stage:str(raw.stage,'stage')});
    }

    static function vslice(raw:Dynamic, meta:Dynamic, r:ConversionResult):Void {
        if (meta == null || meta.playData == null) throw 'V-Slice needs its matching metadata JSON. Load metadata, then analyze again.';
        if (str(meta.timeFormat,'ms') != 'ms') throw 'Only millisecond V-Slice timing is supported.';
        var changes:Array<Dynamic> = [];
        for (c in list(meta.timeChanges)) {
            if (num(c.n,'Time signature numerator',4) != 4 || num(c.d,'Time signature denominator',4) != 4 ||
                (c.tuplet != null && Json.stringify(c.tuplet) != '[4,4,4,4]') ||
                (c.bt != null && Json.stringify(c.bt) != '[4,4,4,4]')) throw 'Unsupported V-Slice time signature/beat divisions.';
            changes.push({t:c.t,bpm:c.bpm});
        }
        changes = timing(changes);
        var cameras:Array<Dynamic> = [], events:Array<Dynamic> = [];
        for (e in list(raw.events)) {
            var at = time(e.t,'Event time');
            if (e.e == 'RenderDistance') warn(r,'Render Distance requires the Serein gameplay event.');
            if (e.e == 'FocusCamera') {
                var target = VSliceEvents.classicFocus(e.v);
                if (target == 0 || target == 1)
                    cameras.push({t:at,role:target});
            }
        }
        var difficulties = Reflect.fields(raw.notes); difficulties.sort(Reflect.compare);
        if (difficulties.length == 0) throw 'No difficulties found in V-Slice chart.';
        var chars:Dynamic = meta.playData.characters == null ? {} : meta.playData.characters;
        for (diff in difficulties) {
            if (!Std.isOfType(Reflect.field(raw.notes,diff),Array)) throw 'Invalid difficulty notes: '+diff;
            var notes:Array<Dynamic> = [];
            for (n in list(Reflect.field(raw.notes,diff))) {
                var kind:Dynamic = n.k == 'normal' ? '' : n.k == 'mom' ? 'Alt Animation' : n.k == 'noanim' ? 'No Animation' : n.k;
                notes.push(note(n.t,lane(n.d,7),n.l,kind));
            }
            var speed:Dynamic = Std.isOfType(raw.scrollSpeed,Int) || Std.isOfType(raw.scrollSpeed,Float) ? raw.scrollSpeed : Reflect.field(raw.scrollSpeed,diff);
            if (speed == null) speed = Reflect.field(raw.scrollSpeed, 'default');
            var stage = str(meta.playData.stage,'stage');
            stage = switch(stage) { case 'mainStage':'stage'; case 'spookyMansion':'spooky'; case 'phillyTrain':'philly';
                case 'limoRide':'limo'; case 'mallXmas':'mall'; case 'tankmanBattlefield':'tank'; default:stage; };
            var info:Dynamic = {song:str(meta.songName,'converted-song'),speed:positive(speed,'Scroll speed',1),
                player1:str(chars.player,'bf'),player2:str(chars.opponent,'dad'),gfVersion:str(chars.girlfriend,'gf'),stage:stage,
                artist:str(meta.artist,''),charter:str(meta.charter,'')};
            // Absolute scroll-speed events depend on each difficulty's initial speed.
            var mapped=VSliceEvents.convert(list(raw.events),info.speed);
            if(diff==difficulties[0])for(e in (cast mapped.unsupported:Array<Dynamic>))r.unsupported.push(e);
            var song=build(notes,changes.copy(),cameras.copy(),mapped.events,info);
            if (meta.offsets != null) {
                var offset:Dynamic = meta.offsets.instrumental;
                var instrumental = str(chars.instrumental,'').trim();
                var alternatives = meta.offsets.altInstrumentals;
                if (instrumental != '' && alternatives != null && Reflect.hasField(alternatives, instrumental))
                    offset = Reflect.field(alternatives, instrumental);
                song.offset = num(offset,'Instrumental offset',0);
                var player = vocalOffset(meta.offsets,instrumental,chars.player);
                var opponent = vocalOffset(meta.offsets,instrumental,chars.opponent);
                if (player != 0 || opponent != 0)
                    song.sereinVocalOffsets = {player:player, opponent:opponent};
            }
            r.charts.set(diff,song);
        }
    }

    /** Milliseconds relative to the selected instrumental. A named take has its own table. */
    public static function vocalOffset(offsets:Dynamic, instrumental:String, actor:String):Float {
        if (actor == null || actor == '') return 0;
        if (Type.typeof(offsets) != TObject) return 0;
        var table:Dynamic = offsets.vocals;
        if (instrumental != null && instrumental != '') {
            if (Type.typeof(offsets.altVocals) != TObject) return 0;
            table = Reflect.field(offsets.altVocals,instrumental);
        }
        if (Type.typeof(table) != TObject) return 0;
        var value:Dynamic = Reflect.field(table,actor);
        return (Std.isOfType(value,Float) || Std.isOfType(value,Int)) && Math.isFinite(value) ? value : 0;
    }

    /** Legacy Psych uses section-relative lanes; Serein uses absolute player/opponent/GF lanes. */
    public static function exportChart(song:Dynamic, legacy:Bool):Dynamic {
        var copy:Dynamic = Json.parse(Json.stringify(song));
        if (!legacy) return copy;
        for (sec in list(copy.notes)) for (n in list(sec.sectionNotes)) {
            if (n[1] >= 8) throw 'Independent GF lanes require Serein export; legacy Psych cannot preserve them.';
            n[1] = Std.int(n[1]) % 4 + ((n[1] < 4) == (sec.mustHitSection == true) ? 0 : 4);
        }
        copy.format = 'psych_legacy';
        return {song:copy};
    }

    public static function slug(value:String):String {
        var out = ~/[^a-z0-9_-]+/g.replace(value.toLowerCase(),'-');
        while (out.startsWith('-')) out=out.substr(1);
        while (out.endsWith('-')) out=out.substr(0,out.length-1);
        return out.length == 0 ? 'converted-song' : out.substr(0,100);
    }
}
