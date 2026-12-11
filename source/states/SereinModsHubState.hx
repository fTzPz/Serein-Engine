package states;

#if MODS_ALLOWED
class SereinModsHubState extends MusicBeatState
{
    @:keep public var directMenuTouch:Bool = true;

    final names = ['Installed mods', 'Codename mods'];
    final subtitles = ['Enable and order Serein-compatible mods.', 'Open songs and difficulties from installed Codename folders.'];
    final cards:Array<FlxSprite> = [];
    var pointer = new FlxPoint();
    var selected = 0;
    var leaving = false;
    var inputDelay:Float = 0.15;

    override function create():Void
    {
        super.create();
        FlxG.camera.bgColor = 0xFF0A1728;
        text(116, 105, 550, 'Mods', 54);
        for (i in 0...names.length)
        {
            var y = 229 + i * 133;
            var card = new FlxSprite(112, y).makeGraphic(1056, 112, FlxColor.WHITE);
            cards.push(card);
            add(card);
            text(142, y + 15, 995, names[i], 32);
            text(144, y + 65, 995, subtitles[i], 20);
        }
        add(new FlxSprite(112, 607).makeGraphic(140, 50, 0xFF1F3C57));
        text(137, 618, 100, 'Back', 20);
        refresh();
        #if desktop FlxG.mouse.visible = true; #end
    }

    function text(x:Int, y:Int, width:Int, value:String, size:Int):Void
    {
        var label = new FlxText(x, y, width, value, size);
        label.setFormat(Paths.font('vcr.ttf'), size, 0xFFE7F3FF, LEFT);
        add(label);
    }

    function refresh():Void
    {
        for (i => card in cards) card.color = selected == i ? 0xFF2C6495 : 0xFF162E49;
    }

    function openSelected():Void
    {
        leaving = true;
        if (selected == 0)
        {
            var next = new ModsMenuState();
            next.returnToModsHub = true;
            MusicBeatState.switchState(next);
        }
        else MusicBeatState.switchState(new CodenameModsState());
    }

    function back():Void
    {
        leaving = true;
        MusicBeatState.switchState(new MainMenuState());
    }

    function activateAt(x:Float, y:Float):Void
    {
        if (x >= 112 && x < 252 && y >= 607 && y < 657) { back(); return; }
        for (i => card in cards)
        {
            if (x < card.x || x >= card.x + card.width || y < card.y || y >= card.y + card.height) continue;
            selected = i;
            refresh();
            openSelected();
            return;
        }
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        inputDelay = Math.max(0, inputDelay - elapsed);
        if (leaving || inputDelay > 0) return;
        if (controls.BACK) { back(); return; }
        if (controls.UI_UP_P || controls.UI_DOWN_P) { selected = 1 - selected; refresh(); }
        if (controls.ACCEPT) { openSelected(); return; }
        #if desktop
        if (FlxG.mouse.justPressed)
        {
            FlxG.mouse.getScreenPosition(FlxG.camera, pointer);
            activateAt(pointer.x, pointer.y);
        }
        #elseif mobile
        for (touch in FlxG.touches.list)
        {
            if (!touch.justPressed || mobile.backend.MobileControls.ownsMenuTouch(touch)) continue;
            touch.getScreenPosition(FlxG.camera, pointer);
            activateAt(pointer.x, pointer.y);
            break;
        }
        #end
    }

    override function destroy():Void
    {
        FlxG.mouse.visible = false;
        super.destroy();
    }
}
#end
