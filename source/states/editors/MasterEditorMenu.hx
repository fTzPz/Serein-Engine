package states.editors;

import backend.WeekData;
import objects.Character;
import states.MainMenuState;
import states.FreeplayState;

private typedef EditorEntry =
{
    var id:String;
    var title:String;
    var description:String;
}

/** A single list for the authoring tools available in this build. */
class MasterEditorMenu extends MusicBeatState
{
    @:keep public var directMenuTouch:Bool = true;

    static inline var ROW_HEIGHT = 53;
    static inline var FIRST_ROW = 108;
    static inline var ROW_COUNT = 9;
    static inline var PANEL_X = 830;
    static var lastSelected:Int = 0;

    final tools:Array<EditorEntry> = [
        {id:'chart', title:'Chart Editor', description:'Place notes, adjust timing and playtest the chart.'},
        {id:'engine-lab', title:'Engine Lab', description:'Compare independent early/late timing windows and export an isolated profile draft.'},
        {id:'camera', title:'Camera Editor', description:'Edit focus and zoom in the chart timeline. Open Stage Preview to see the scene.'},
        {id:'animation', title:'Animation Editor', description:'Preview character animations and adjust their offsets.'},
        {id:'stage', title:'Stage Editor', description:'Arrange stage objects, layers and character positions.'},
        {id:'event', title:'Event Editor', description:'Edit event markers and their values in the chart timeline.'},
        {id:'stage-preview', title:'Stage Preview', description:'Open the camera tools, load a chart and choose Stage Preview to run the scene.'},
        {id:'song', title:'Song Editor', description:'Edit song settings and preview the instrumental.'},
        {id:'generator', title:'Chart Generator', description:'Generate a draft chart from song audio.'},
        {id:'week', title:'Week Editor', description:'Prepare weeks for Story Mode and Freeplay.'},
        {id:'splash', title:'Note Splash Editor', description:'Edit hit effects, animation offsets and colors.'},
        {id:'menu-character', title:'Menu Character Editor', description:'Edit character portraits used in Story Mode.'},
        {id:'dialogue', title:'Dialogue Editor', description:'Write dialogue lines and preview their timing.'},
        {id:'portrait', title:'Dialogue Portrait Editor', description:'Edit talking portraits and animation offsets.'},
        {id:'cutscene', title:'Cutscene Editor', description:'Preview a song intro video and choose its skip rules.'},
        #if SEREIN_3D
        {id:'3d', title:'3D Scene Preview', description:'Inspect a scene model with the current graphics settings.'},
        #end
        {id:'chart-converter', title:'Chart Converter', description:'Convert a supported chart format for Serein.'},
        {id:'mod-converter', title:'Mod Converter', description:'Import a campaign or prepare mod files for Serein.'},
        {id:'codename', title:'Codename to Psych', description:'Export a converted copy of a Codename mod.'},
        #if desktop
        {id:'logs', title:'Open Crash Logs Folder', description:'Open the folder containing engine crash reports.'}
        #end
    ];

    var selected:Int = 0;
    var first:Int = 0;
    var directories:Array<String> = [''];
    var curDirectory:Int = 0;
    var directoryText:FlxText;
    var heading:FlxText;
    var description:FlxText;
    var position:FlxText;
    var highlights:Array<FlxSprite> = [];
    var names:Array<FlxText> = [];
    var pointer = new FlxPoint();
    var opening = false;
    var inputDelay:Float = 0.15;
    #if mobile
    var touchId = -1;
    var touchStartY:Float = 0;
    #end

    override function create():Void
    {
        super.create();
        #if DISCORD_ALLOWED
        DiscordClient.changePresence('Serein editors', 'Editors');
        #end
        FlxG.camera.bgColor = 0xFF142C49;
        var art = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
        art.setGraphicSize(FlxG.width);
        art.updateHitbox();
        art.screenCenter();
        art.scrollFactor.set();
        art.color = 0xFF558CC6;
        art.alpha = 0.55;
        add(art);
        solid(0, 568, PANEL_X, 152, 0xF00C1D31);
        solid(PANEL_X - 4, 0, 4, FlxG.height, 0xFF6293C0);
        solid(PANEL_X, 0, FlxG.width - PANEL_X, FlxG.height, 0xFF0A1728);
        label(PANEL_X + 25, 16, 280, 'Editors', 31, 0xFFE7F3FF);
        solid(1160, 16, 100, 40, 0xFF23425F);
        label(1181, 25, 66, 'Back', 20, 0xFFE7F3FF);
        solid(PANEL_X + 24, 75, 402, 1, 0xFF345A7A);
        for (slot in 0...ROW_COUNT)
        {
            var y = FIRST_ROW + slot * ROW_HEIGHT;
            highlights.push(solid(PANEL_X + 18, y, 415, ROW_HEIGHT - 5, 0xFF15314D));
            names.push(label(PANEL_X + 39, y + 10, 376, '', 22, 0xFFE7F3FF));
        }

        label(PANEL_X + 27, 603, 56, 'UP', 18, 0xFF97CAF2);
        position = label(PANEL_X + 166, 603, 116, '', 17, 0xFFB7CFEB);
        label(PANEL_X + 362, 603, 66, 'DOWN', 18, 0xFF97CAF2);
        solid(PANEL_X + 24, 637, 402, 1, 0xFF345A7A);
        label(PANEL_X + 24, 649, 36, '<', 25, 0xFF97CAF2);
        directoryText = label(PANEL_X + 62, 654, 340, '', 14, 0xFFC7DEEF);
        label(PANEL_X + 394, 649, 36, '>', 25, 0xFF97CAF2);

        heading = label(36, 587, PANEL_X - 72, '', 30, 0xFFFFFFFF);
        description = label(36, 636, PANEL_X - 72, '', 19, 0xFFD8E9FC);

        #if MODS_ALLOWED
        for (folder in Mods.getModDirectories()) if (!directories.contains(folder)) directories.push(folder);
        var remembered = directories.indexOf(Mods.currentModDirectory);
        if (remembered >= 0) curDirectory = remembered;
        #end
        selected = FlxMath.wrap(lastSelected, 0, tools.length - 1);
        changeDirectory(0, false);
        refresh();
        #if desktop FlxG.mouse.visible = true; #end
    }

    function solid(x:Int, y:Int, width:Int, height:Int, color:Int):FlxSprite
    {
        var sprite = new FlxSprite(x, y).makeGraphic(width, height, color);
        sprite.scrollFactor.set();
        add(sprite);
        return sprite;
    }

    function label(x:Int, y:Int, width:Int, text:String, size:Int, color:Int):FlxText
    {
        var field = EditorTheme.label(x, y, width, text, size, color);
        field.scrollFactor.set();
        add(field);
        return field;
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        inputDelay = Math.max(0, inputDelay - elapsed);
        if (opening || subState != null || inputDelay > 0) return;
        if (controls.BACK) { leave(); return; }
        if (controls.UI_UP_P) move(-1);
        if (controls.UI_DOWN_P) move(1);
        if (controls.UI_LEFT_P || FlxG.keys.justPressed.PAGEUP) changeDirectory(-1);
        if (controls.UI_RIGHT_P || FlxG.keys.justPressed.PAGEDOWN) changeDirectory(1);
        if (controls.ACCEPT) { openSelected(); return; }
        #if desktop
        if (FlxG.mouse.wheel != 0) move(Std.int(-FlxG.mouse.wheel));
        if (FlxG.mouse.justPressed)
        {
            FlxG.mouse.getScreenPosition(FlxG.camera, pointer);
            activateAt(pointer.x, pointer.y);
        }
        #elseif mobile
        for (touch in FlxG.touches.list)
        {
            touch.getScreenPosition(FlxG.camera, pointer);
            if (touch.justPressed && touchId == -1 && !mobile.backend.MobileControls.ownsMenuTouch(touch))
            {
                touchId = touch.touchPointID;
                touchStartY = pointer.y;
            }
            if (touch.touchPointID != touchId || !touch.justReleased) continue;
            touchId = -1;
            var delta = touchStartY - pointer.y;
            if (Math.abs(delta) < 18) activateAt(pointer.x, pointer.y);
            else move(Std.int(delta / ROW_HEIGHT) + (delta > 0 ? 1 : -1));
            break;
        }
        if (FlxG.touches.list.length == 0) touchId = -1;
        #end
    }

    function activateAt(x:Float, y:Float):Void
    {
        if (x >= 1160 && x < 1260 && y >= 16 && y < 56) { leave(); return; }
        if (x < PANEL_X + 18 || x >= 1263) return;
        if (y >= FIRST_ROW && y < FIRST_ROW + ROW_COUNT * ROW_HEIGHT)
        {
            var row = first + Std.int((y - FIRST_ROW) / ROW_HEIGHT);
            if (row < tools.length) { selected = row; refresh(); openSelected(); }
        }
        else if (y >= 588 && y < 636)
        {
            if (x < PANEL_X + 100) move(-1);
            else if (x >= PANEL_X + 338) move(1);
        }
        else if (y >= 641 && y < 695)
        {
            if (x < PANEL_X + 63) changeDirectory(-1);
            else if (x >= PANEL_X + 374) changeDirectory(1);
        }
    }

    function move(delta:Int):Void
    {
        selected = FlxMath.wrap(selected + delta, 0, tools.length - 1);
        refresh();
        FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
    }

    function refresh():Void
    {
        if (selected < first) first = selected;
        if (selected >= first + ROW_COUNT) first = selected - ROW_COUNT + 1;
        lastSelected = selected;
        heading.text = tools[selected].title;
        description.text = tools[selected].description;
        position.text = (selected + 1) + ' / ' + tools.length;
        for (slot in 0...ROW_COUNT)
        {
            var index = first + slot;
            var exists = index < tools.length;
            names[slot].visible = highlights[slot].visible = exists;
            if (!exists) continue;
            var active = selected == index;
            names[slot].text = tools[index].title;
            names[slot].color = active ? 0xFFFFFFFF : 0xFFC5DAEF;
            highlights[slot].color = active ? 0xFF4696DC : 0xFFFFFFFF;
        }
    }

    function changeDirectory(delta:Int, sound:Bool = true):Void
    {
        curDirectory = FlxMath.wrap(curDirectory + delta, 0, directories.length - 1);
        #if MODS_ALLOWED
        WeekData.setDirectoryFromWeek();
        Mods.currentModDirectory = directories[curDirectory];
        #end
        directoryText.text = curDirectory == 0 ? 'Folder: shared assets / mods' : 'Mod: ' + directories[curDirectory];
        if (sound) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
    }

    function leave():Void
    {
        opening = true;
        MusicBeatState.switchState(new MainMenuState());
    }

    function openSelected():Void
    {
        var id = tools[selected].id;
        #if desktop
        if (id == 'logs')
        {
            sys.FileSystem.createDirectory('logs');
            backend.CoolUtil.openFolder('logs');
            return;
        }
        #end
        opening = true;
        FreeplayState.destroyFreeplayVocals();
        if (FlxG.sound.music != null) FlxG.sound.music.volume = 0;
        switch (id)
        {
            case 'chart': LoadingState.loadAndSwitchState(new ChartingState(), false);
            case 'camera', 'event', 'stage-preview': LoadingState.loadAndSwitchState(new ChartingState(true, id), false);
            case 'song': MusicBeatState.switchState(new SongEditorState());
            case 'engine-lab': MusicBeatState.switchState(new EngineLabState());
            case 'generator': MusicBeatState.switchState(new ChartGeneratorState());
            case 'animation': LoadingState.loadAndSwitchState(new CharacterEditorState(Character.DEFAULT_CHARACTER, false));
            case 'stage': LoadingState.loadAndSwitchState(new StageEditorState());
            case 'week': MusicBeatState.switchState(new WeekEditorState());
            case 'splash': MusicBeatState.switchState(new NoteSplashEditorState());
            case 'menu-character': MusicBeatState.switchState(new MenuCharacterEditorState());
            case 'dialogue': LoadingState.loadAndSwitchState(new DialogueEditorState(), false);
            case 'cutscene': MusicBeatState.switchState(new CutsceneEditorState());
            case 'portrait': LoadingState.loadAndSwitchState(new DialogueCharacterEditorState(), false);
            case 'chart-converter': MusicBeatState.switchState(new ChartConverterState());
            case 'mod-converter': MusicBeatState.switchState(new ModConverterState());
            case 'codename': MusicBeatState.switchState(new CodenamePsychConverterState());
            #if SEREIN_3D
            case '3d': MusicBeatState.switchState(new Scene3DPreviewState());
            #end
        }
    }

    override function destroy():Void
    {
        FlxG.mouse.visible = false;
        super.destroy();
    }
}
