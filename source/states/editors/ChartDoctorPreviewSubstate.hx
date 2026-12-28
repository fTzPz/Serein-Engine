package states.editors;

import options.OptionsMenuTheme;
import serein.chart.ChartDoctor.ChartDoctorReport;

/** Read-only snapshot of the current editor document. Closing this substate
 * returns to the same chart, selection, undo stack and save destination. */
class ChartDoctorPreviewSubstate extends MusicBeatSubstate
{
    @:keep public var directMenuTouch:Bool = true;
    static inline var PAGE_SIZE:Int = 3;
    var report:ChartDoctorReport;
    var issueText:FlxText;
    var pageText:FlxText;
    var page:Int = 0;
    var pointer:FlxPoint = new FlxPoint();
    var buttons:Array<FlxSprite> = [];
    var delay:Float = 0.15;
    var closed:Bool = false;
    var wasInSubstate:Bool;
    var ownsSubstateFlag:Bool = false;
    #if mobile
    var touchId:Int = -1;
    var pressed:Int = -1;
    #end

    public function new(report:ChartDoctorReport)
    {
        super();
        this.report = report;
    }

    override function create():Void
    {
        wasInSubstate = controls.isInSubstate;
        controls.isInSubstate = true;
        ownsSubstateFlag = true;
        cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
        add(new FlxSprite().makeGraphic(FlxG.width,FlxG.height,0xDD08090D));
        var x = 56;
        var y = 52;
        var width = FlxG.width - 112;
        var height = FlxG.height - 104;
        add(new FlxSprite(x,y).makeGraphic(width,height,OptionsMenuTheme.panelSurfaceColor()));
        add(new FlxSprite(x,y).makeGraphic(width,4,OptionsMenuTheme.current().accent));
        label(x+24,y+22,width-48,'Chart Doctor / Current chart',26);
        label(x+24,y+65,width-48,
            report.validNotes+'/'+report.notes+' valid notes   |   '+report.errors+' errors   |   '+report.warnings+' warnings\n'
            +'Duplicate starts: '+report.duplicateStarts+'   |   Hold overlaps: '+report.overlappingHolds,18);
        label(x+24,y+126,width-48,'Diagnostic snapshot only. No notes or files are changed.',15);
        issueText = label(x+24,y+166,width-48,'',17);
        pageText = label(x+24,y+height-86,width-48,'',15);
        button(x+24,y+height-58,108,'Previous');
        button(x+144,y+height-58,108,'Next');
        button(x+width-152,y+height-58,128,'Close');
        refresh();
        super.create();
    }

    function label(x:Float,y:Float,width:Float,value:String,size:Int):FlxText
    {
        var text = EditorTheme.label(x,y,width,value,size,OptionsMenuTheme.bodyTextColor());
        add(text);
        return text;
    }

    function button(x:Float,y:Float,width:Int,value:String):Void
    {
        var bg = new FlxSprite(x,y).makeGraphic(width,40,OptionsMenuTheme.cardFill(true));
        add(bg);
        buttons.push(bg);
        var text = label(x,y+10,width,value,16);
        text.alignment = CENTER;
    }

    function refresh():Void
    {
        var pages = Std.int(Math.max(1,Math.ceil(report.issues.length / PAGE_SIZE)));
        page = Std.int(Math.max(0,Math.min(pages-1,page)));
        var lines:Array<String> = [];
        for (issue in report.issues.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE))
            lines.push(issue.severity.toUpperCase()+' / '+issue.code+' / '+issue.location+'\n'+issue.detail);
        issueText.text = lines.length == 0 ? 'No structural issues detected. Audio sync and gameplay still require testing.' : lines.join('\n\n');
        pageText.text = 'Page '+(page+1)+' / '+pages
            +(report.omittedIssues > 0 ? '  |  '+report.omittedIssues+' further issues omitted' : '');
        buttons[0].alpha = page > 0 ? 1 : 0.4;
        buttons[1].alpha = page+1 < pages ? 1 : 0.4;
    }

    function hit(x:Float,y:Float):Int
    {
        for (i => b in buttons)
            if (x >= b.x && x < b.x+b.width && y >= b.y && y < b.y+b.height) return i;
        return -1;
    }

    function activate(index:Int):Void
    {
        switch(index)
        {
            case 0: page--; refresh();
            case 1: page++; refresh();
            case 2: close();
            default:
        }
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        delay = Math.max(0,delay-elapsed);
        if (closed || delay > 0) return;
        if (controls.BACK || controls.ACCEPT) { close(); return; }
        if (controls.UI_LEFT_P) activate(0);
        if (controls.UI_RIGHT_P) activate(1);
        #if mobile
        for (touch in FlxG.touches.list)
        {
            if (touch.justPressed && touchId == -1 && !mobile.backend.MobileControls.ownsMenuTouch(touch))
            {
                touch.getScreenPosition(camera,pointer);
                pressed = hit(pointer.x,pointer.y);
                if (pressed >= 0) touchId = touch.touchPointID;
            }
            if (touch.touchPointID == touchId && touch.justReleased)
            {
                touch.getScreenPosition(camera,pointer);
                var index = pressed;
                pressed = touchId = -1;
                if (index == hit(pointer.x,pointer.y)) activate(index);
                break;
            }
        }
        if (FlxG.touches.list.length == 0) pressed = touchId = -1;
        #else
        if (FlxG.mouse.justPressed)
        {
            FlxG.mouse.getScreenPosition(camera,pointer);
            activate(hit(pointer.x,pointer.y));
        }
        if (!closed && FlxG.mouse.wheel != 0) activate(FlxG.mouse.wheel > 0 ? 0 : 1);
        #end
    }

    function restoreControls():Void
    {
        if (ownsSubstateFlag)
        {
            controls.isInSubstate = wasInSubstate;
            ownsSubstateFlag = false;
        }
    }

    override function close():Void
    {
        if (closed) return;
        closed = true;
        restoreControls();
        super.close();
    }

    override function destroy():Void
    {
        restoreControls();
        super.destroy();
    }
}
