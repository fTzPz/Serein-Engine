import haxe.Json;
import serein.chart.ChartDoctor;

class ChartDoctorTest
{
    static var checks:Int = 0;
    static function check(value:Bool, label:String):Void
    {
        if (!value) throw label;
        checks++;
    }

    static function main():Void
    {
        var input = '{"song":{"song":"fixture","bpm":120,"format":"psych_v1","notes":[{"sectionNotes":[[0,0,100],[25,0,0],[25,0,0],[25,1,0],[100,0,0],[20,12,-1]],"mustHitSection":true},{"sectionNotes":[[200,4,0],[201,4,-1],[202,2.5,0]]}],"events":[[1,[["A",0,false]],[["B",{},null]]],[2,[]]]}}';
        var chart = ChartDoctor.inspect(input);
        check(chart.format == 'Psych / Serein sectioned','sectioned format');
        check(chart.notes == 9 && chart.validNotes == 6,'valid note count');
        check(chart.duplicateStarts == 1 && chart.overlappingHolds == 1,'same lane conflicts only');
        check(chart.sustains == 1,'hold count');
        check(chart.eventRows == 2 && chart.eventCommands == 2,'multi-block event commands');
        check(chart.errors == 4,'three invalid notes and one event error');
        check(chart.issues.length == chart.errors+chart.warnings,'issue accounting');

        var legacy = ChartDoctor.inspect('{"song":"legacy","bpm":120,"notes":[{"mustHitSection":true,"sectionNotes":[[0,0,200],[10,-1,"Flash","1",""]]},{"mustHitSection":false,"sectionNotes":[[120,4,0],[120,0,0]]}]}');
        check(legacy.errors == 0 && legacy.notes == 3 && legacy.eventCommands == 1,'legacy embedded event');
        check(legacy.overlappingHolds == 1,'legacy role remapping across sections');

        var flat = ChartDoctor.inspect('{"format":"psych_v2","song":"x","bpm":120,"bpmChanges":[{"time":2,"bpm":0}],"notes":[{"t":0,"d":0,"l":10},{"t":10,"d":0}],"events":[{"t":3,"name":"Custom"}]}');
        check(flat.validNotes == 2 && flat.overlappingHolds == 0 && flat.errors == 1,'flat note and tempo validation');

        var vs = ChartDoctor.inspect('{"version":"2.0.0","scrollSpeed":{"normal":1},"notes":{"normal":[{"t":10,"d":1}],"hard":[{"t":10,"d":1},{"t":11,"d":8}]},"events":[{"t":0,"e":"CustomEvent","v":{"x":1}}]}');
        check(vs.format == 'V-Slice' && vs.difficulties.join(',') == 'hard,normal','deterministic difficulty listing');
        check(vs.duplicateStarts == 0 && vs.validNotes == 2 && vs.errors == 1,'no collision across difficulties');
        check(vs.eventCommands == 1 && vs.warnings == 1,'metadata boundary');
        check(ChartDoctor.inspect('{bad json').errors == 1,'broken JSON');
        check(ChartDoctor.inspect('{"strumLines":[]}').errors == 1,'unsupported file');
        var many = {song:'many',bpm:120,notes:[{sectionNotes:[for(i in 0...205) [i,-2,0]]}],format:'psych_v1'};
        var limited = ChartDoctor.inspect(Json.stringify(many));
        check(limited.errors == 205 && limited.issues.length == 200 && limited.omittedIssues == 5,'bounded issue report');
        Sys.println('PASS: '+checks+' Chart Doctor model checks');
    }
}
