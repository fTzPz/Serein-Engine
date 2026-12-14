package states;

import flixel.graphics.frames.FlxAtlasFrames;
import backend.ui.FoundationVisualMath;

// SEREIN_BLUE_MENU_V1
class MainMenuState extends MusicBeatState
{
    public static var curSelected:Int = 0;
    public static var psychEngineVersion:String = '1.0.6';
    // Legacy Plus Engine modules still read this field (PlayState, Lua, FPSCounter).
    public static var plusEngineVersion:String = '1.0.6';

    #if mobile
    @:keep public var directMenuTouch:Bool = true;
    #end

    var menu:MainMenuModel;
    var labels:Map<String, FlxSprite> = [];
    var icons:Map<String, FlxSprite> = [];
    var cursor:FlxPoint = new FlxPoint();
    var changing:Bool = false;
    var menuWipe:Array<FlxSprite> = [];
    var wipeTime:Float = 0;
    var wipeActive:Bool = false;

    override public function create():Void
    {
        super.create();
        options.OptionsState.onPlayState = false;
        persistentUpdate = false;
        FlxG.camera.bgColor = 0xFF090F20;

        solid(0, 0, FlxG.width, FlxG.height, 0xFF090F20);
        // The strips are deliberately placed by hand; they read as fractured glass.
        for (i in 0...17)
        {
            var sliver = solid(Std.int((i * 211 + 53) % 1420) - 90,
                Std.int((i * 107 + 38) % 800) - 100, 220 + (i % 4) * 69,
                22 + (i % 3) * 27, i % 2 == 0 ? 0xFF163158 : 0xFF13254A);
            sliver.angle = i % 2 == 0 ? -24 : 21;
            sliver.alpha = 0.34;
        }
        solid(226, 21, 658, 119, 0xFF65BFFF);
        solid(230, 25, 650, 111, 0xFF0E1D3B);
        label(232, 28, 650, backend.EngineInfo.NAME.toUpperCase(), 72, 0xFF8CD9FF, true);
        label(912, 15, 340, 'STORY / MUSIC / MODS', 16, 0xFFD8ECFF, false);
        solid(920, 46, 332, 2, 0xFF3C87C5);

        menu = new MainMenuModel(#if ACHIEVEMENTS_ALLOWED true #else false #end, curSelected);
        var atlas = Paths.getSparrowAtlas('mainmenu/serein_menu');
        for (name in menu.entries) addGraphicButton(name, atlas);
        solid(12, 677, 395, 30, 0xFF060B17);
        label(22, 679, 383, backend.EngineInfo.NAME.toUpperCase() + ' ' + backend.EngineInfo.DISPLAY_VERSION + '  /  BLUE UI', 15, 0xFFBDD5ED, false, false);
        label(905, 680, 343, 'ARROWS / ENTER / TOUCH', 14, 0xFF86B5D9, false, false);
        #if desktop
        FlxG.mouse.visible = true;
        #else
        FlxG.mouse.visible = false;
        #end
        if (FlxG.sound.music == null || !FlxG.sound.music.playing)
            FlxG.sound.playMusic(Paths.music('freakyMenu'), 0.7);
        updateHighlight();
    }

    function solid(x:Float, y:Float, w:Int, h:Int, color:Int):FlxSprite
    {
        var sprite = new FlxSprite(x, y).makeGraphic(w, h, color);
        sprite.scrollFactor.set();
        add(sprite);
        return sprite;
    }

    function label(x:Float, y:Float, w:Float, value:String, size:Int,
        color:Int, centered:Bool, ?heavy:Bool = true):FlxText
    {
        var t = new FlxText(x, y, w, value, size);
        t.setFormat(Paths.font(heavy ? 'Inconsolata-Black.ttf' : 'vcr.ttf'),
            size, color, centered ? CENTER : LEFT);
        t.scrollFactor.set();
        t.antialiasing = ClientPrefs.data.antialiasing;
        add(t);
        return t;
    }

    function addGraphicButton(name:String, atlas:FlxAtlasFrames):Void
    {
        var word = new FlxSprite();
        word.frames = atlas;
        word.animation.addByPrefix('idle', name + ' idle', 0, false);
        word.animation.addByPrefix('selected', name + ' selected', 14, false);
        word.scrollFactor.set();
        word.antialiasing = ClientPrefs.data.antialiasing;
        labels[name] = word;
        add(word);

        var icon = new FlxSprite();
        icon.frames = atlas;
        icon.animation.addByPrefix('icon', name + ' icon', 0, false);
        icon.animation.play('icon');
        icon.scrollFactor.set();
        icon.antialiasing = ClientPrefs.data.antialiasing;
        icons[name] = icon;
        add(icon);
    }

    function updateHighlight():Void
    {
        curSelected = menu.selectionIndex();

        for (name => word in labels)
        {
            var selected = name == menu.selected;
            var size = name == 'editors' ? 40 : 54;
            var box = MainMenuModel.bounds(name);
            word.animation.play(selected ? 'selected' : 'idle');
            var scale = Math.min((box.width - 100) / word.frameWidth, (size + (selected ? 6 : 0)) / word.frameHeight);
            word.scale.set(scale, scale);
            word.updateHitbox();
            word.setPosition(box.x + 12, box.y + (box.height - word.height) / 2);

            var icon = icons[name];
            icon.setGraphicSize(name == 'editors' ? 42 : 48);
            icon.updateHitbox();
            icon.setPosition(word.x + word.width + 15, box.y + (box.height - icon.height) / 2);
            icon.color = selected ? 0xFF8CD9FF : 0xFFFFFFFF;
        }
    }

    function move(direction:String):Void
    {
        if (menu.move(direction))
        {
            FlxG.sound.play(Paths.sound('scrollMenu'), 0.35);
            updateHighlight();
        }
    }

    function choose():Void
    {
        if (changing) return;
        changing = true;
        FlxG.sound.play(Paths.sound('confirmMenu'), 0.5);
        FlxG.mouse.visible = false;
        if ((menu.selected == 'story_mode' || menu.selected == 'freeplay')
            && !ClientPrefs.data.lowQuality && !ClientPrefs.data.vanillaTransition)
        {
            beginMenuWipe();
            return;
        }
        finishChoice();
    }

    // Sprite-only effect: no desktop GLSL dependency, including on Android.
    function beginMenuWipe():Void
    {
        wipeTime = 0;
        wipeActive = true;
        var bandHeight = Std.int(Math.ceil(FlxG.height / FoundationVisualMath.BAND_COUNT));
        for (i in 0...FoundationVisualMath.BAND_COUNT)
        {
            var strip = solid(0, i * bandHeight, FlxG.width, bandHeight + 1,
                i % 2 == 0 ? 0xFF163158 : 0xFF0E1D3B);
            strip.x = (i % 2 == 0 ? -1 : 1) * FlxG.width;
            menuWipe.push(strip);
        }
    }

    function updateMenuWipe(elapsed:Float):Void
    {
        wipeTime += Math.max(0, elapsed);
        for (i in 0...menuWipe.length)
        {
            menuWipe[i].x = FoundationVisualMath.wipeOffset(i, wipeTime, FlxG.width);
        }
        if (FoundationVisualMath.wipeComplete(wipeTime))
        {
            wipeActive = false;
            finishChoice();
        }
    }

    function finishChoice():Void
    {
        switch (menu.selected)
        {
            case 'story_mode': MusicBeatState.switchState(new StoryMenuState());
            case 'freeplay': MusicBeatState.switchState(FreeplayStateSelector.create());
            case 'mods':
                #if MODS_ALLOWED
                MusicBeatState.switchState(new SereinModsHubState());
                #else
                MusicBeatState.switchState(new states.editors.ModConverterState());
                #end
            case 'editors': MusicBeatState.switchState(new states.editors.MasterEditorMenu());
            case 'options':
                options.OptionsState.onPlayState = false;
                options.OptionsState.returnToDashboard = true;
                MusicBeatState.switchState(new SereinOptionsState(false, true));
            case 'credits': MusicBeatState.switchState(new CreditsState());
            #if ACHIEVEMENTS_ALLOWED
            case 'achievements': MusicBeatState.switchState(new AchievementsMenuState());
            #end
        }
    }

    function handlePointer(x:Float, y:Float):Bool
    {
        var name = menu.hit(x, y);
        if (name == null) return false;
        menu.select(name);
        updateHighlight();
        choose();
        return true;
    }

    override public function update(elapsed:Float):Void
    {
        if (wipeActive)
        {
            updateMenuWipe(elapsed);
            super.update(elapsed);
            return;
        }
        if (!changing && subState == null)
        {
            if (controls.BACK)
            {
                changing = true;
                FlxG.sound.play(Paths.sound('cancelMenu'));
                MusicBeatState.switchState(new TitleState());
                super.update(elapsed);
                return;
            }
            if (controls.UI_UP_P) move('up');
            if (controls.UI_DOWN_P) move('down');
            if (controls.UI_LEFT_P) move('left');
            if (controls.UI_RIGHT_P) move('right');
            #if desktop
            if (FlxG.keys.justPressed.GRAVEACCENT) { menu.select('editors'); updateHighlight(); choose(); }
            #end
            if (controls.ACCEPT) choose();
            #if desktop
            if (!changing && FlxG.mouse.justPressed)
            {
                FlxG.mouse.getScreenPosition(FlxG.camera, cursor);
                handlePointer(cursor.x, cursor.y);
            }
            #end
            #if mobile
            if (!changing)
                for (touch in FlxG.touches.list)
                    if (touch.justPressed && !mobile.backend.MobileControls.ownsMenuTouch(touch))
                    {
                        touch.getScreenPosition(FlxG.camera, cursor);
                        if (handlePointer(cursor.x, cursor.y)) break;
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
