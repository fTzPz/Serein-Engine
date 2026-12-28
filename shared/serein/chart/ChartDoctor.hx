package serein.chart;

import haxe.Json;
using StringTools;

typedef ChartDoctorIssue = {
    var severity:String;
    var code:String;
    var location:String;
    var detail:String;
}

typedef ChartDoctorReport = {
    var schema:Int;
    var format:String;
    var song:String;
    var difficulties:Array<String>;
    var sections:Int;
    var notes:Int;
    var validNotes:Int;
    var sustains:Int;
    var eventRows:Int;
    var eventCommands:Int;
    var duplicateStarts:Int;
    var overlappingHolds:Int;
    var errors:Int;
    var warnings:Int;
    var omittedIssues:Int;
    var issues:Array<ChartDoctorIssue>;
}

private typedef DoctorNote = {
    var time:Float;
    var lane:Int;
    var hold:Float;
    var location:String;
    var order:Int;
}

/** Read-only structural diagnostics, not conversion or a proof of playability.
 * Never resolves assets, executes scripts, changes the parsed chart, or saves it. */
class ChartDoctor
{
    public static inline var MAX_INPUT_BYTES:Int = 8 * 1024 * 1024;
    static inline var MAX_NOTES:Int = 200000;
    static inline var MAX_ISSUES:Int = 200;
    static inline var MAX_TIME:Float = 86400000;

    public static function inspect(text:String):ChartDoctorReport
    {
        var report:ChartDoctorReport = {
            schema:1, format:'Unknown', song:'', difficulties:[], sections:0,
            notes:0, validNotes:0, sustains:0, eventRows:0, eventCommands:0,
            duplicateStarts:0, overlappingHolds:0, errors:0, warnings:0,
            omittedIssues:0, issues:[]
        };
        if (text == null || text.length == 0 || text.length > MAX_INPUT_BYTES)
        {
            issue(report, 'error', 'input-size', 'file', 'Expected a JSON chart up to 8 MiB.');
            return report;
        }

        try
        {
            text = text.trim();
            if (text.length > 0 && text.charCodeAt(0) == 0xFEFF) text = text.substr(1);
            var raw:Dynamic = Json.parse(text);
            if (!object(raw)) throw 'Expected a chart JSON object.';
            var wrapped = Reflect.field(raw, 'song');
            var chart:Dynamic = object(wrapped) ? wrapped : raw;
            var name = Reflect.field(chart, 'song');
            report.song = Std.isOfType(name, String) ? shortText(name, 100) : '';
            var notes:Dynamic = Reflect.field(chart, 'notes');
            var format:Dynamic = Reflect.field(chart, 'format');
            if (Std.isOfType(notes, Array))
            {
                if (format == 'psych_v2')
                {
                    report.format = 'Serein psych_v2';
                    checkBpm(report, Reflect.field(chart,'bpm'), 'song');
                    tempoChanges(report, Reflect.field(chart,'bpmChanges'));
                    flat(report, cast notes, 'chart', 127);
                    flatEvents(report, Reflect.field(chart,'events'), 'name');
                }
                else
                {
                    report.format = 'Psych / Serein sectioned';
                    checkBpm(report, Reflect.field(chart,'bpm'), 'song');
                    sectioned(report, chart, cast notes, Std.isOfType(format,String) && (cast format:String).startsWith('psych_v1'));
                    groupedEvents(report, Reflect.field(chart,'events'));
                }
            }
            else if (object(notes) && Reflect.hasField(chart,'scrollSpeed'))
            {
                report.format = 'V-Slice';
                issue(report,'warning','external-metadata','file','Matching V-Slice metadata and audio are outside this chart-only inspection.');
                var names = Reflect.fields(notes);
                names.sort(Reflect.compare);
                if (names.length == 0) issue(report,'error','no-difficulties','notes','No difficulty note arrays.');
                if (names.length > 100) throw 'Chart exceeds the 100 difficulty inspection limit.';
                for (difficulty in names)
                {
                    var value:Dynamic = Reflect.field(notes,difficulty);
                    var label = shortText(difficulty, 48);
                    report.difficulties.push(label);
                    if (!Std.isOfType(value,Array))
                        issue(report,'error','note-list','difficulty '+label,'Expected a note array.');
                    else flat(report, cast value, 'difficulty '+label, 7);
                }
                flatEvents(report, Reflect.field(chart,'events'), 'e');
            }
            else issue(report, 'error', 'unsupported-format', 'file',
                'Select a sectioned Psych/Serein, psych_v2 or V-Slice chart. Convert other formats first.');
            if (report.format != 'Unknown' && report.notes == 0)
                issue(report,'warning','empty-chart','notes','No playable note entries were inspected.');
        }
        catch (error:Dynamic)
        {
            issue(report,'error','inspection-stopped','file',shortText(Std.string(error),160));
        }
        return report;
    }

    static function object(value:Dynamic):Bool
        return value != null && Reflect.isObject(value) && !Std.isOfType(value,Array) && !Std.isOfType(value,String);

    static function number(value:Dynamic):Bool
        return ChartEvents.validTime(value);

    static function issue(r:ChartDoctorReport, severity:String, code:String, location:String, detail:String):Void
    {
        if (severity == 'error') r.errors++; else r.warnings++;
        if (r.issues.length < MAX_ISSUES)
            r.issues.push({severity:severity,code:code,location:location,detail:detail});
        else r.omittedIssues++;
    }

    static function shortText(value:String, limit:Int):String
    {
        if (value == null) return '';
        var clean = ~/[\x00-\x1F\x7F]/g.replace(value,' ');
        return clean.length <= limit ? clean : clean.substr(0,limit-3)+'...';
    }

    static function checkBpm(r:ChartDoctorReport, value:Dynamic, location:String):Void
    {
        if (!number(value) || value <= 0 || !Math.isFinite(15000 / value) || 15000 / value <= 0)
            issue(r,'error','invalid-bpm',location,'BPM must be finite and greater than zero.');
    }

    static function tempoChanges(r:ChartDoctorReport, raw:Dynamic):Void
    {
        if (raw == null) return;
        if (!Std.isOfType(raw,Array))
        {
            issue(r,'error','tempo-list','bpmChanges','Expected an array of tempo changes.');
            return;
        }
        var entries:Array<Dynamic> = cast raw;
        for (i => entry in entries)
        {
            var location = 'tempo change '+(i+1);
            if (!object(entry) || !validEventTime(Reflect.field(entry,'time')))
                issue(r,'error','tempo-time',location,'Expected a finite tempo change time.');
            if (object(entry)) checkBpm(r,Reflect.field(entry,'bpm'),location);
        }
    }

    static function sectioned(r:ChartDoctorReport, chart:Dynamic, sections:Array<Dynamic>, absolute:Bool):Void
    {
        if (sections.length > 50000) throw 'Chart exceeds the 50,000 section inspection limit.';
        r.sections = sections.length;
        var lines:Dynamic = Reflect.field(chart,'jsliceStrumLines');
        var maxLane = 11;
        if (absolute && Std.isOfType(lines,Array))
        {
            var count:Int = (cast lines:Array<Dynamic>).length;
            if (count > 32) issue(r,'error','strumlines','song','Serein supports at most 32 four-key strumlines.');
            if (count >= 3) maxLane = Std.int(Math.min(32,count))*4-1;
        }
        var found:Array<DoctorNote> = [];
        for (index => section in sections)
        {
            var scope = 'section '+(index+1);
            if (!object(section) || !Std.isOfType(Reflect.field(section,'sectionNotes'),Array))
            {
                issue(r,'error','section-notes',scope,'Missing sectionNotes array.');
                continue;
            }
            if (Reflect.field(section,'changeBPM') == true) checkBpm(r,Reflect.field(section,'bpm'),scope);
            var beats:Dynamic = Reflect.field(section,'sectionBeats');
            var steps:Dynamic = Reflect.field(section,'lengthInSteps');
            var length:Dynamic = beats == null ? steps : beats;
            if (length != null && (!number(length) || length <= 0))
                issue(r,'error','section-length',scope,'Section length must be finite and positive.');
            var list:Array<Dynamic> = cast Reflect.field(section,'sectionNotes');
            var mustHit = Reflect.field(section,'mustHitSection') == true;
            var gfSection = Reflect.field(section,'gfSection') == true;
            for (i => entry in list)
            {
                var location = scope+', note '+(i+1);
                if (!Std.isOfType(entry,Array) || (cast entry:Array<Dynamic>).length < 2)
                {
                    countNote(r);
                    issue(r,'error','note-shape',location,'Expected [time, lane, sustain, ...].');
                    continue;
                }
                var row:Array<Dynamic> = cast entry;
                var lane = row[1];
                // Legacy Psych stored event commands as negative-lane notes.
                if (number(lane) && lane < 0 && lane == Math.floor(lane) && !absolute)
                {
                    r.eventRows++;
                    if (row.length < 5 || !validEventTime(row[0]) || !nonempty(row[2]))
                        issue(r,'error','legacy-event',location,'Malformed embedded legacy event.');
                    else r.eventCommands++;
                    continue;
                }
                var mapped:Dynamic = lane;
                // Same role mapping as the Psych converter, without changing the source.
                if (number(lane) && lane >= 0 && lane <= 11 && lane == Math.floor(lane))
                {
                    var d = Std.int(lane);
                    var player = absolute ? d < 4 : (d < 4) == mustHit;
                    var gf = d >= 8 || (!absolute && gfSection && player == mustHit);
                    mapped = d % 4 + (gf ? 8 : player ? 0 : 4);
                }
                note(r,found,row[0],mapped,row.length > 2 ? row[2] : null,location,maxLane);
            }
        }
        collisions(r,found);
    }

    static function flat(r:ChartDoctorReport, entries:Array<Dynamic>, scope:String, maxLane:Int):Void
    {
        var found:Array<DoctorNote> = [];
        for (i => entry in entries)
        {
            var location = scope+', note '+(i+1);
            if (!object(entry))
            {
                countNote(r);
                issue(r,'error','note-shape',location,'Expected an object with t, d and optional l.');
                continue;
            }
            note(r,found,Reflect.field(entry,'t'),Reflect.field(entry,'d'),Reflect.field(entry,'l'),location,maxLane);
        }
        collisions(r,found);
    }

    static function countNote(r:ChartDoctorReport):Void
    {
        if (r.notes >= MAX_NOTES) throw 'Chart exceeds the 200,000 note inspection limit; report is incomplete.';
        r.notes++;
    }

    static function note(r:ChartDoctorReport, found:Array<DoctorNote>, at:Dynamic, lane:Dynamic, length:Dynamic, location:String,maxLane:Int):Void
    {
        countNote(r);
        var hold:Dynamic = length == null ? 0 : length;
        if (!number(at) || Math.abs(at) > MAX_TIME)
            issue(r,'error','note-time',location,'Note time must be finite and within 24 hours.');
        else if (!number(lane) || lane < 0 || lane > maxLane || lane != Math.floor(lane))
            issue(r,'error','note-lane',location,'Expected an integer lane in 0..'+maxLane+'.');
        else if (!number(hold) || hold < 0 || hold > MAX_TIME || at + hold > MAX_TIME)
            issue(r,'error','note-sustain',location,'Sustain must be nonnegative and within the supported time range.');
        else
        {
            r.validNotes++;
            if (hold > 0) r.sustains++;
            if (at < 0) issue(r,'warning','pre-roll-note',location,'Negative onset: verify intentional pre-roll.');
            found.push({time:at,lane:Std.int(lane),hold:hold,location:location,order:found.length});
        }
    }

    static function collisions(r:ChartDoctorReport, found:Array<DoctorNote>):Void
    {
        found.sort((a,b) -> a.lane != b.lane ? a.lane-b.lane : a.time < b.time ? -1 : a.time > b.time ? 1 : a.order-b.order);
        var lane = -1;
        var last:Float = Math.NEGATIVE_INFINITY;
        var furthestEnd:Float = Math.NEGATIVE_INFINITY;
        for (entry in found)
        {
            if (entry.lane != lane)
            {
                lane = entry.lane;
                last = furthestEnd = Math.NEGATIVE_INFINITY;
            }
            if (entry.time == last)
            {
                r.duplicateStarts++;
                issue(r,'warning','duplicate-start',entry.location,'Same onset and lane as a previous note.');
            }
            else if (entry.time < furthestEnd)
            {
                r.overlappingHolds++;
                issue(r,'warning','hold-overlap',entry.location,'Starts in an earlier sustain on the same lane.');
            }
            last = entry.time;
            furthestEnd = Math.max(furthestEnd,entry.time+entry.hold);
        }
    }

    static function validEventTime(value:Dynamic):Bool
        return number(value) && Math.abs(value) <= MAX_TIME;

    static function nonempty(value:Dynamic):Bool
        return Std.isOfType(value,String) && (cast value:String).trim().length > 0;

    static function groupedEvents(r:ChartDoctorReport, raw:Dynamic):Void
    {
        if (raw == null) return;
        if (!Std.isOfType(raw,Array))
        {
            issue(r,'error','event-list','events','Expected an array of event rows.');
            return;
        }
        var entries:Array<Dynamic> = cast raw;
        for (i => entry in entries)
        {
            var location = 'event row '+(i+1);
            r.eventRows++;
            try
            {
                var normalized = ChartEvents.normalize([entry]);
                if (!validEventTime(normalized[0][0])) throw 'Event time is outside the supported range.';
                var commands:Array<Dynamic> = cast normalized[0][1];
                for (command in commands)
                {
                    if (!nonempty(command[0])) issue(r,'error','event-name',location,'Event name is empty.');
                    else r.eventCommands++;
                }
            }
            catch (error:Dynamic) issue(r,'error','event-row',location,shortText(Std.string(error),140));
        }
    }

    static function flatEvents(r:ChartDoctorReport, raw:Dynamic, nameField:String):Void
    {
        if (raw == null) return;
        if (!Std.isOfType(raw,Array))
        {
            issue(r,'error','event-list','events','Expected an array of events.');
            return;
        }
        var entries:Array<Dynamic> = cast raw;
        for (i => entry in entries)
        {
            r.eventRows++;
            if (!object(entry) || !validEventTime(Reflect.field(entry,'t')) || !nonempty(Reflect.field(entry,nameField)))
                issue(r,'error','event-row','event '+(i+1),'Expected a finite event time and name.');
            else r.eventCommands++;
        }
    }
}
