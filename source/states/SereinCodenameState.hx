package states;

// This is a compatibility-layout browser, not a claim that Codename scripts
// can already execute in Serein on either target.
class SereinCodenameState extends MusicBeatState
{
    var platform:Int = 0;
    var info:FlxText;
    var platformTitle:FlxText;
    var cursor:FlxPoint = new FlxPoint();
    var leaving:Bool = false;

    override public function create():Void
    {
        super.create();
        FlxG.camera.bgColor = 0xFF0A1428;
        solid(0, 0, FlxG.width, FlxG.height, 0xFF0A1428);
        solid(50, 60, 1180, 590, 0xFF10284A);
        solid(50, 60, 1180, 4, 0xFF6CC7FF);
        label(76, 86, 1030, 'CODENAME ENGINE', 46, 0xFFE6F6FF);
        label(75, 154, 1000, #if mobile 'ASSETS + MODS / PC + ANDROID' #else 'ASSETS + MODS / PC' #end, 24, 0xFF7CCBFF);
        solid(77, 225, 525, 68, 0xFF2676B3);
        label(97, 238, 493, 'PC / WINDOWS', 29, 0xFFFFFFFF);
        #if mobile
        solid(615, 225, 525, 68, 0xFF1B4D7C);
        label(635, 238, 480, 'ANDROID', 29, 0xFFFFFFFF);
        #end
        platformTitle = label(80, 315, 1050, '', 26, 0xFFFFFFFF);
        info = label(80, 373, 1070, '', 21, 0xFFB9D5EB);
        solid(77, 509, 530, 48, 0xFF2676B3);
        label(91, 519, 520, 'CONVERT CODENAME TO PSYCH  >', 22, 0xFFFFFFFF);
        label(80, 566, 1060, 'Codename mods may require manual adaptation. No automatic script compatibility is promised.', 17, 0xFF8DB6D1);
        label(75, 664, 1080, #if mobile '<< BACK       LEFT/RIGHT: PLATFORM        ENTER: CONVERT' #else '<< BACK       ENTER: CONVERT' #end, 22, 0xFFE7F2FF);
        #if desktop FlxG.mouse.visible = true; #else FlxG.mouse.visible = false; #end
        refresh();
    }

    function solid(x:Float,y:Float,w:Int,h:Int,color:Int):FlxSprite
    {
        var s=new FlxSprite(x,y).makeGraphic(w,h,color);
        s.scrollFactor.set(); add(s); return s;
    }

    function label(x:Float,y:Float,w:Float,value:String,size:Int,color:Int):FlxText
    {
        var t=new FlxText(x,y,w,value,size);
        t.setFormat(Paths.font('vcr.ttf'),size,color,LEFT);
        t.scrollFactor.set();add(t);return t;
    }

    function refresh():Void
    {
        #if mobile
        platformTitle.text = platform == 0 ? 'DESKTOP FOLDER LAYOUT' : 'ANDROID IMPORT LAYOUT';
        info.text = platform == 0
          ? 'codename/pc/assets/\n\ncodename/pc/mods/\n\nKeep each installed mod in its own subfolder.'
          : 'codename/android/assets/\n\ncodename/android/mods/\n\nCopy/import these folders to accessible app storage; APK assets are read-only.';
        #else
        platformTitle.text = 'DESKTOP FOLDER LAYOUT';
        info.text = 'codename/pc/assets/\n\ncodename/pc/mods/\n\nKeep each installed mod in its own subfolder.';
        #end
    }

    function back():Void
    {
        if (leaving) return;
        leaving = true;
        FlxG.mouse.visible = false;
        MusicBeatState.switchState(new MainMenuState());
    }

    function openConverter():Void
    {
        if (leaving) return;
        leaving = true;
        FlxG.mouse.visible = false;
        var next = new states.editors.CodenamePsychConverterState();
        next.returnToCodename = true;
        MusicBeatState.switchState(next);
    }

    function pointer(x:Float, y:Float):Void
    {
        #if mobile
        if (x >= 77 && x < 1140 && y >= 225 && y < 300)
        {
            platform = x < 610 ? 0 : 1;
            refresh();
        }
        else
        #end
        if (x >= 77 && x < 607 && y >= 509 && y < 558) openConverter();
        else if (x >= 50 && x < 300 && y >= 650) back();
    }

    override public function update(elapsed:Float):Void
    {
        if (!leaving && subState == null)
        {
            if (controls.BACK) { back(); super.update(elapsed); return; }
            #if mobile
            if (controls.UI_LEFT_P || controls.UI_RIGHT_P)
            {
                platform = 1 - platform;
                refresh();
            }
            #end
            if (controls.ACCEPT || FlxG.keys.justPressed.C) openConverter();
            #if desktop
            if (!leaving && FlxG.mouse.justPressed)
            {
                FlxG.mouse.getScreenPosition(FlxG.camera, cursor);
                pointer(cursor.x, cursor.y);
            }
            #end
            #if mobile
            for (touch in FlxG.touches.list)
                if (!leaving && touch.justPressed && !mobile.backend.MobileControls.ownsMenuTouch(touch))
                {
                    touch.getScreenPosition(FlxG.camera, cursor);
                    pointer(cursor.x, cursor.y);
                    break;
                }
            #end
        }
        super.update(elapsed);
    }

    override public function destroy():Void
    {
        FlxG.mouse.visible = false;
        super.destroy();
    }
}
