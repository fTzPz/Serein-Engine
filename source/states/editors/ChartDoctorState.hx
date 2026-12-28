package states.editors;

import backend.EditorFilePicker;
import serein.chart.ChartDoctor;
import serein.chart.ChartDoctor.ChartDoctorReport;

/** Local, report-only chart inspection; the source JSON is never saved or changed. */
class ChartDoctorState extends MusicBeatState
{
    @:keep public var directMenuTouch:Bool = true;

    static inline var PAGE_SIZE:Int = 5;
    var picker:EditorFilePicker;
    var result:ChartDoctorReport;
    var summary:FlxText;
    var issues:FlxText;
    var notice:FlxText;
    var pageLabel:FlxText;
    var page:Int = 0;
    var buttons:Array<{x:Float,y:Float,w:Int,h:Int,action:Void->Void}> = [];
    var pointer = new FlxPoint();
    #if mobile
    var touchId = -1;
    var pressedButton = -1;
    #end

    override function create():Void
    {
        super.create();
        FlxG.camera.bgColor = 0xFF0A1728;
        FlxG.mouse.visible = true;
        picker = new EditorFilePicker();
        add(picker);
        title(36,28,FlxG.width-72,'SEREIN / CHART DOCTOR',30);
        title(36,74,FlxG.width-72,'Read-only structural diagnostics for Serein, Psych and V-Slice charts',17);
        add(new FlxSprite(36,112).makeGraphic(FlxG.width-72,120,0xFF142A41));
        summary = title(54,125,FlxG.width-108,'Open a local JSON chart to begin.',20);
        add(new FlxSprite(36,246).makeGraphic(FlxG.width-72,340,0xFF102338));
        issues = title(54,264,FlxG.width-108,'The report will list errors and possible conflicts.\nNo chart, script, resource or score data is modified.',18);
        pageLabel = title(846,598,FlxG.width-882,'',16);
        notice = title(36,598,790,'Reports are not gameplay acceptance tests.',15);
        button(36,640,210,'Open chart',openChart);
        button(258,640,210,'Export report',exportReport);
        button(480,640,170,'Previous',() -> move(-1));
        button(662,640,170,'Next',() -> move(1));
        button(844,640,170,'Back',leave);
    }

    function title(x:Float,y:Float,w:Float,text:String,size:Int):FlxText
    {
        var field = EditorTheme.label(x,y,w,text,size,0xFFE0EEFC);
        add(field);
        return field;
    }

    function button(x:Float,y:Float,w:Int,text:String,action:Void->Void):Void
    {
        var h = 44;
        add(new FlxSprite(x,y).makeGraphic(w,h,0xFF284863));
        var label = title(x,y+11,w,text,18);
        label.alignment = CENTER;
        buttons.push({x:x,y:y,w:w,h:h,action:action});
    }

    function openChart():Void
    {
        if (picker.busy) return;
        picker.openJson(file -> {
            result = file.bytes.length > ChartDoctor.MAX_INPUT_BYTES
                ? ChartDoctor.inspect(null) : ChartDoctor.inspect(file.bytes.toString());
            page = 0;
            refresh();
            notice.text = 'Inspection complete. Original chart unchanged.';
        },() -> notice.text = 'Open cancelled.',error -> notice.text = 'Open failed: '+error);
    }

    function exportReport():Void
    {
        if (picker.busy) return;
        if (result == null) { notice.text = 'Open a chart first.'; return; }
        // Only the structural report is exported; no source chart contents.
        picker.saveJson(haxe.Json.stringify(result,null,'  '),'serein-chart-doctor.json',
            _ -> notice.text = 'Report exported.',
            () -> notice.text = 'Export cancelled.',
            error -> notice.text = 'Export failed: '+error);
    }

    function move(delta:Int):Void
    {
        if (result == null) return;
        var last = Std.int(Math.max(0,Math.ceil(result.issues.length / PAGE_SIZE)-1));
        page = Std.int(Math.max(0,Math.min(last,page+delta)));
        refresh();
    }

    function refresh():Void
    {
        if (result == null) return;
        var r = result;
        summary.text = r.format + (r.song == '' ? '' : ' / '+r.song) + '\n'
            + 'Notes: '+r.validNotes+'/'+r.notes+' valid   Holds: '+r.sustains+'   Event commands: '+r.eventCommands+'\n'
            + 'Errors: '+r.errors+'   Warnings: '+r.warnings+'   Duplicate starts: '+r.duplicateStarts+'   Hold overlaps: '+r.overlappingHolds;
        var shown = r.issues.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE);
        var lines:Array<String> = [];
        for (entry in shown)
            lines.push(entry.severity.toUpperCase()+' / '+entry.code+' / '+entry.location+'\n'+entry.detail);
        issues.text = lines.length == 0
            ? 'No structural issues detected within the inspected scope.\nAudio sync, assets, scripts and gameplay still require testing.'
            : lines.join('\n');
        var pages = Std.int(Math.max(1,Math.ceil(r.issues.length / PAGE_SIZE)));
        pageLabel.text = 'Page '+(page+1)+' / '+pages+(r.omittedIssues > 0 ? '   +'+r.omittedIssues+' omitted' : '');
    }

    function buttonAt(x:Float,y:Float):Int
    {
        for (i => b in buttons)
            if (x >= b.x && x < b.x+b.w && y >= b.y && y < b.y+b.h) return i;
        return -1;
    }

    function activate(index:Int):Void
    {
        if (!picker.busy && index >= 0 && index < buttons.length) buttons[index].action();
    }

    function leave():Void
        if (!picker.busy) MusicBeatState.switchState(new MasterEditorMenu());

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        if (picker.busy || subState != null)
        {
            #if mobile
            touchId = pressedButton = -1;
            #end
            return;
        }
        if (controls.BACK) { leave(); return; }
        if (controls.UI_LEFT_P) move(-1);
        if (controls.UI_RIGHT_P) move(1);
        #if mobile
        for (touch in FlxG.touches.list)
        {
            if (touch.justPressed && touchId == -1 && !mobile.backend.MobileControls.ownsMenuTouch(touch))
            {
                touch.getScreenPosition(FlxG.camera,pointer);
                pressedButton = buttonAt(pointer.x,pointer.y);
                if (pressedButton >= 0) touchId = touch.touchPointID;
            }
            if (touch.touchPointID == touchId && touch.justReleased)
            {
                touch.getScreenPosition(FlxG.camera,pointer);
                var index = pressedButton;
                touchId = pressedButton = -1;
                if (index == buttonAt(pointer.x,pointer.y)) activate(index);
                break;
            }
        }
        if (FlxG.touches.list.length == 0) touchId = pressedButton = -1;
        #else
        if (FlxG.mouse.justPressed)
        {
            FlxG.mouse.getScreenPosition(FlxG.camera,pointer);
            activate(buttonAt(pointer.x,pointer.y));
        }
        if (FlxG.mouse.wheel != 0) move(FlxG.mouse.wheel > 0 ? -1 : 1);
        #end
    }

    override function destroy():Void
    {
        FlxG.mouse.visible = false;
        super.destroy();
    }
}
