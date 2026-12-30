package states;

import backend.SettingsRuntime;
import backend.SettingsValue;
import flixel.addons.ui.FlxInputText;
import objects.MenuCharacter;
import states.editors.content.Prompt;
import options.SereinOptionsPreview;
#if SEREIN_3D
import backend.serein3d.SceneModelCatalog;
import states.editors.Scene3DPreviewState;
#end

/** Category picker and detailed settings use the same preferences and preview. */
class SereinOptionsState extends MusicBeatState
{
    // MobileControls reads this marker to leave native tap targets unobstructed.
    @:keep public var directMenuTouch:Bool = true;
    static var lastCategory:Int = 0;
    static var lastSelected:Int = 0;
    final categories = ['Gameplay', 'Video', 'Customize', 'Accessibility'];
    final categorySections = [[2, 3, 6], [0], [1, 4, 5], [7]];
    final sectionNames = ['Video', 'Customize', 'Gameplay', 'Controls', 'Note Skins', 'Audio', 'Serein', 'Accessibility'];
    final categoryCharacters = ['bf', 'senpai', 'gf', 'dad'];
    final categoryDescriptions = [
        'Input, play rules and engine compatibility.',
        'Display, shaders, 3D and framerate.',
        'HUD, note skins and audio.',
        'Flashing effects and camera motion.'
    ];
    var pages:Array<Array<Dynamic>> = [];
    var category:Int = 0;
    var selected:Int = 0;
    var offset:Int = 0;
    var query:String = '';
    var leaving:Bool = false;
    var visibleRows:Array<Dynamic> = [];
    var previousCategory:FlxText;
    var nextCategory:FlxText;
    var bars:Array<FlxSprite> = [];
    var rowNames:Array<FlxText> = [];
    var rowValues:Array<FlxText> = [];
    var header:FlxText;
    var detailTitle:FlxText;
    var rowCount:FlxText;
    var selectionFrames:Array<FlxSprite> = [];
    var scrollThumb:FlxSprite;
    var preview:SereinOptionsPreview;
    var previewKey:String = '';
    var draggingScroll:Bool = false;
    #if mobile
    var touchId:Int = -1;
    var touchStartX:Float = 0;
    var touchStartY:Float = 0;
    var touchLastY:Float = 0;
    var touchScrolled:Bool = false;
    #end
    static inline var ROW_X:Int = 76;
    static inline var ROW_RIGHT:Int = 1198;
    static inline var ROW_Y:Int = 201;
    static inline var ROW_STEP:Int = 57;
    static inline var ROW_COUNT:Int = 6;
    var searchInput:FlxInputText;
    var searchPlaceholder:FlxText;
    var details:FlxText;
    var selectedHint:FlxText;
    var cursor:FlxPoint = new FlxPoint();
    var rememberedSplashAlpha:Float = 0.6;
    var navigationDelay:Float = 0.15;
    var pickerOpen:Bool;
    final pickerElements:Array<FlxSprite> = [];
    final pickerPortraits:Array<MenuCharacter> = [];
    var videoMonitor:FlxSprite;
    var monitorSlot:Int = -1;
    final portraitCenters = [211, 640, 1069];
    var pickerShift:Float = 0;
    var pickerPrevious:FlxText;
    var pickerCurrent:FlxText;
    var pickerNext:FlxText;
    var pickerDescription:FlxText;

    var fromGameplay:Bool;
    public function new(?fromGameplay:Null<Bool>, startWithCategories:Bool = false)
    {
        super();
        this.fromGameplay = fromGameplay == null ? options.OptionsState.onPlayState : fromGameplay;
        pickerOpen = startWithCategories;
    }

    override public function create():Void
    {
        super.create();
        options.OptionsState.clearSubstateTransition();
        options.OptionsState.onPlayState = fromGameplay;
        options.OptionsState.returnToDashboard = true;
        category = FlxMath.wrap(lastCategory, 0, categories.length - 1);
        selected = lastSelected;
        if (ClientPrefs.data.splashAlpha > 0) rememberedSplashAlpha = ClientPrefs.data.splashAlpha;
        FlxG.camera.bgColor = 0xFF121827;
        pages = [
            [
                item('Low Quality', 'lowQuality', 'toggle', 'Reduce visual effects to help slower devices.'),
                item('Anti-Aliasing', 'antialiasing', 'toggle', 'Smooth character and UI edges.'),
                item('Shaders', 'shaders', 'toggle', 'Enable supported visual shader effects.'),
                #if SEREIN_3D
                item('2.5D Perspective', 'serein3DMode', 'toggle', 'Allow the optional perspective floor only in stages that request it. Does not change ordinary songs or control 3D models.'),
                item('3D Rendering', 'scene3dEnabled', 'toggle', 'Enable 3D scenes in supported songs. Applies when opening or restarting the scene/song.'),
                choices('3D Model', 'scene3dModel', modelChoices(), 'Choose a model for scenes that allow selection. Reopen the scene or song to apply.'),
                action('Open 3D Preview', '3DPreview', 'Inspect the selected model and test its animations in the 3D viewer.'),
                #end
                #if (mobile && !lime_bgfx)
                choices('Shader Precision', 'mobileShaderPrecision', ['High', 'Medium'], 'High preserves effect precision. Medium can improve compatibility on older GPUs. Reopen the song to apply.'),
                #end
                choices('FPS Counter', 'fpsCounterMode', ['Hidden', 'Visible No Background', 'Visible with Background', 'Basic Debug', 'Extended Debug'], 'Extended Debug shows input, dropped taps and the two most costly script callbacks. Profiling is off in lighter modes.'),
                choices('Frame Pacing', 'framerateMode', ['Psych', 'Fixed', 'Interpolated'], 'Choose how updates and rendering are scheduled.'),
                slider('Framerate', 'framerate', 'Update rate. Applied immediately; rendering also follows the frame pacing setting.', 30, 240, 15, true),
                action('All Graphics Settings', 'Graphics', 'Open every graphics setting, including display and color accessibility.')
            ],
            [
                item('Note Splashes', 'splashAlpha', 'splashToggle', 'Show hit splashes. Re-enabling restores the previous opacity.'),
                item('Hide HUD', 'hideHud', 'toggle', 'Hide gameplay HUD elements.'),
                choices('Gameplay Profile', 'gameplayProfile', serein.play.GameplayRules.choices.copy(), 'Auto uses the native chart or pack declaration. Overrides take effect on song start.'),
                choices('Time Bar', 'timeBarType', ['Time Left', 'Time Elapsed', 'Song Name', 'Disabled'], 'Choose which time information is shown.'),
                slider('Health Bar Opacity', 'healthBarAlpha', 'Opacity of the health bar.', 0, 1, 0.1),
                slider('Note Splash Opacity', 'splashAlpha', 'Opacity of note splash effects; zero disables them.', 0, 1, 0.1),
                action('All Appearance Settings', 'Visuals', 'Configure every HUD element, notes, splashes and menu theme.')
            ],
            [
                item('Ghost Tapping', 'ghostTapping', 'toggle', 'Miss taps without notes do not penalize.'),
                item('Downscroll', 'downScroll', 'toggle', 'Move the strumline to the bottom.'),
                item('Middlescroll', 'middleScroll', 'toggle', 'Center the player strumline.'),
                item('Opponent Notes', 'opponentStrums', 'toggle', 'Show the opponent strumline.'),
                item('Auto Song Preview', 'autoFreeplayPreview', 'toggle', 'Preview the highlighted instrumental in the new Freeplay menu. Manual playback stays available.'),
                item('Psych Freeplay Menu', 'usePsychFreeplay', 'toggle', 'Select the classic freeplay menu for the next visit.'),
                choices('Restart Style', 'restartStyle', ['V-Slice', 'Psych'], 'Skip restart transitions or use the classic Psych restart.'),
                #if VIDEOS_ALLOWED
                item('Freeplay Pack Videos', 'freeplayPackVideos', 'toggle', 'Show available Week 7 and Weekend videos from the selected native pack in both Freeplay menus.'),
                #end
                item('Cursing', 'cursing', 'toggle', 'Allow uncensored dialogue and cutscenes when available.'),
                action('All Gameplay Settings', 'Gameplay', 'Open timing, judgement, gameplay and camera preferences.')
            ],
            [
                action('Keyboard & Gamepad', 'Controls', 'Open keyboard and controller bindings.'),
                #if android action('Mobile Controls / Touch Lab', 'TouchLab', 'Adjust lane appearance and test both layouts at full screen.'), #end
                #if mobile action('Android & Input Settings', 'Mobile', 'Configure storage, input bindings and Android settings.'), #end
                slider('Input Offset', 'noteOffset', 'Audio/input latency compensation in milliseconds.', -200, 200, 5, true),
                action('Delay & Combo Calibration', 'Adjust Delay and Combo', 'Calibrate timing and position the rating/combo display.'),
                action('Reset Key Bindings', 'ResetBindings', 'Restore default keyboard and controller bindings after confirmation.')
            ],
            [
                action('Note Colors', 'Note Colors', 'Open the note-color customizer.'),
                choices('Note Skin', 'noteSkin', skinChoices(false), 'Choose an installed note skin. The preview uses the selected skin.'),
                choices('Note Splash Skin', 'splashSkin', skinChoices(true), 'Choose an installed note splash skin.'),
                action('Preview Splashes', 'Visuals', 'Open the splash preview and detailed appearance settings.', 'splashSkin'),
                action('Note Splash Editor', 'SplashEditor', 'Edit splash animations, offsets and colors.')
            ],
            [
                #if lime_miniaudio
                item('Stream Song Audio', 'streamSongAudio', 'toggle', 'Stream loose tracks in gameplay and Freeplay previews. Turn off for slow storage.'),
                #end
                slider('Music Volume', 'musicVolume', 'Volume of menu music and song tracks. Applied immediately.', 0, 1, 0.05),
                slider('Instrumental', 'instrumentalVolume', 'Song instrumental gain relative to Music Volume.', 0, 1, 0.05),
                slider('Player Vocals', 'playerVoiceVolume', 'Player or combined vocal track.', 0, 1, 0.05),
                slider('Opponent Vocals', 'opponentVoiceVolume', 'Separate opponent vocal track.', 0, 1, 0.05),
                slider('Backing Vocals', 'backingVoiceVolume', 'Separate backing vocal track.', 0, 1, 0.05),
                slider('Sound Effects', 'sfxVolume', 'Volume of menu sounds and sound effects. Applied immediately.', 0, 1, 0.05),
                slider('Hitsound Volume', 'hitsoundVolume', 'Volume of the sound played when a note is hit.', 0, 1, 0.05),
                action('Audio / Input Calibration', 'Adjust Delay and Combo', 'Measure timing and adjust the input offset for your device.'),
                action('Pause Music', 'Visuals', 'Choose the soundtrack for the pause menu.', 'pauseMusic')
            ],
            [
                item('Isolate Script Errors', 'isolateScriptErrors', 'toggle', 'Stop retrying a failing Lua, Iris, SScript or HScript callback until its script reloads. Other callbacks keep running.'),
                action('Script Compatibility', 'Scripts', 'Configure HScript, SScript and Lua compatibility.'),
                #if MODS_ALLOWED action('Mod Directories', 'Mods', 'Enable, order and import installed mods.'), #end
                action('Codename to Psych Converter', 'Converter', 'Convert a Codename mod ZIP or folder.'),
                action('Legacy Settings', 'Legacy', 'Open compatibility and legacy gameplay preferences.'),
                #if MODCHARTS_NOTITG_ALLOWED action('Modchart Settings', 'Modchart', 'Configure modchart behavior.'), #end
                #if TRANSLATIONS_ALLOWED action('Language', 'Language', 'Choose the interface language.'), #end
            ],
            [
                item('Flashing Lights', 'flashing', 'toggle', 'Enable flash effects.'),
                item('Camera Zooms', 'camZooms', 'toggle', 'Enable camera zoom effects on beats.'),
                slider('Camera Pulse Strength', 'cameraPulseStrength', 'Scale beat and impact zooms without changing authored camera framing. Camera Zooms must be on.', 0, 1, 0.05),
                slider('HUD Pulse Strength', 'hudPulseStrength', 'Reduce movement of notes and HUD during camera pulses. Set to 0 to keep the HUD steady.', 0, 1, 0.05),
                item('Beat Zoom', 'beatZoom', 'toggle', 'Use configurable beat pulses when the chart has no authored bopping pattern. Camera Zooms must be on. Applies on song start.'),
                slider('Beat Zoom: Game', 'beatZoomGame', 'Game camera pulse amplitude. Chart-specific settings take precedence.', 0, 1, 0.01),
                slider('Beat Zoom: HUD', 'beatZoomHUD', 'HUD pulse amplitude, independent from the game camera.', 0, 1, 0.005),
                slider('Beat Zoom: Every N Beats', 'beatZoomInterval', 'Number of beats between native pulses.', 1, 64, 1, true),
                slider('Beat Zoom: Decay', 'beatZoomDecay', 'Native pulse return speed in inverse song seconds. Higher is faster.', 0.1, 30, 0.5),
                slider('Camera Base Zoom', 'cameraBaseZoom', '0 uses stage framing; authored zoom events retain control.', 0, 4, 0.05),
                action('Visual Accessibility', 'Graphics', 'Open display and color accessibility settings.')
            ]
        ];
        buildBackdrop(0xFF090F20);
        header = label(300, 41, 680, '', 62, 0xFFF1F8FF, true);
        previousCategory = label(76, 131, 224, '', 20, 0xFF80C6E8, false);
        nextCategory = label(300, 131, 224, '', 20, 0xFF80C6E8, true);
        solid(ROW_X, 179, ROW_RIGHT - ROW_X, 2, 0xFF387BA9);
        solid(800, 119, 239, 42, 0xFF16314D);
        searchInput = new FlxInputText(812, 130, 212, '', 17, 0xFFD8EBFA, 0xFF16314D);
        searchInput.setFormat(Paths.font('vcr.ttf'), 17, 0xFFD8EBFA);
        searchInput.maxLength = 64;
        searchInput.scrollFactor.set();
        searchInput.callback = function(text:String, action:String) {
            query = StringTools.trim(text);
            selected = offset = 0;
            if (action == FlxInputText.ENTER_ACTION)
            {
                searchInput.hasFocus = false;
                navigationDelay = 0.15;
            }
            refresh();
        };
        add(searchInput);
        searchPlaceholder = label(812, 130, 212, 'SEARCH SETTINGS...', 17, 0xFF95AEC8, false);
        solid(1050, 119, 148, 42, 0xFF213F60);
        label(1050, 130, 148, 'RESET CATEGORY', 15, 0xFFD4E9FA, true);
        for (i in 0...ROW_COUNT)
        {
            var y = ROW_Y + i * ROW_STEP;
            bars.push(solid(ROW_X, y, ROW_RIGHT - ROW_X, ROW_STEP - 3, 0xFF102541));
            selectionFrames.push(solid(ROW_X, y, 4, ROW_STEP - 3, 0xFF8FDEFF));
            rowNames.push(label(ROW_X + 23, y + 12, 718, '', 32, 0xFFE8F2FC, false));
            var valueText = label(800, y + 15, 375, '', 25, 0xFFA1DCFF, false);
            valueText.alignment = RIGHT;
            rowValues.push(valueText);
        }
        solid(1213, ROW_Y, 3, ROW_COUNT * ROW_STEP - 3, 0xFF16334E);
        scrollThumb = solid(1212, ROW_Y, 5, 44, 0xFF79CFFF);
        solid(ROW_X, 555, ROW_RIGHT - ROW_X, 2, 0xFF387BA9);
        detailTitle = label(ROW_X, 573, 720, '', 22, 0xFFF3F9FF, false);
        details = label(ROW_X, 606, 704, '', 18, 0xFFBFD1E4, false);
        rowCount = label(624, 672, 184, '', 15, 0xFF86A4C2, true);
        preview = new SereinOptionsPreview(840, 566);
        preview.scale.set(0.82, 0.82);
        add(preview);
        label(ROW_X, 670, 152, '< Categories', 20, 0xFF9DE3FF, false);
        selectedHint = label(234, 672, 374, '', 13, 0xFF9ABAD5, false);
        #if desktop FlxG.mouse.visible = true; #else FlxG.mouse.visible = false; #end
        refresh();
        buildCategoryPicker();
        showCategoryPicker(pickerOpen);
    }

    function buildCategoryPicker():Void
    {
        for (layer in buildBackdrop(0xFF091728)) pickerElements.push(layer);
        pickerElements.push(label(368, 58, 544, 'Options', 70, 0xFFE9F6FF, true));
        videoMonitor = buildVideoMonitor();
        pickerElements.push(videoMonitor);
        for (i in 0...3)
        {
            var portrait = new MenuCharacter(0, '');
            portrait.scrollFactor.set();
            add(portrait);
            pickerPortraits.push(portrait);
            pickerElements.push(portrait);
        }
        pickerPrevious = label(55, 489, 312, '', 29, 0xFFACC9E2, true);
        pickerCurrent = label(388, 493, 504, '', 60, 0xFFEAF7FF, true);
        pickerNext = label(913, 489, 312, '', 29, 0xFFACC9E2, true);
        pickerDescription = label(262, 591, 756, '', 20, 0xFFBED9EF, true);
        for (field in [pickerPrevious,pickerCurrent,pickerNext,pickerDescription]) pickerElements.push(field);
        pickerElements.push(solid(480, 573, 320, 3, 0xFF4FADCC));
        pickerElements.push(label(340, 656, 600, #if mobile 'Swipe to choose · Tap the center to open' #else 'Left / Right to choose · Enter to open' #end, 17, 0xFF94B7D6, true));
        pickerElements.push(label(99, 637, 176, '< Back', 22, 0xFFDCEFFF, false));
    }

    // One cached bezel follows the Video portrait through all three slots.
    function buildVideoMonitor():FlxSprite
    {
        var bitmap = new openfl.display.BitmapData(420, 340, true, 0);
        function rect(x:Int, y:Int, w:Int, h:Int, color:UInt):Void
            bitmap.fillRect(new openfl.geom.Rectangle(x, y, w, h), color);
        rect(10, 12, 410, 320, 0xFF030915);
        rect(0, 0, 412, 322, 0xFF030915);
        rect(7, 7, 398, 308, 0xFF397AC5);
        rect(7, 7, 398, 6, 0xFF91F8FF);
        rect(16, 16, 380, 274, 0xFF091728);
        rect(22, 22, 368, 262, 0xFF18305A);
        for (i in 0...32) rect(22, 24 + i * 8, 368, 2, 0xFF213E69);
        for (i in 0...7) rect(22 + i * 11, 298, 6, 10, 0xFF091728);
        rect(361, 298, 25, 9, 0xFF9AFFD3);
        var bezel = new FlxSprite().loadGraphic(bitmap);
        bezel.scrollFactor.set();
        add(bezel);
        return bezel;
    }

    function buildBackdrop(color:Int):Array<FlxSprite>
    {
        var layers = [solid(0, 0, FlxG.width, FlxG.height, color)];
        for (i in 0...13)
        {
            var shard = solid((i * 217 + 83) % 1370 - 110, (i * 119 + 23) % 800 - 100,
                230 + i % 3 * 80, 26 + i % 4 * 16, i % 2 == 0 ? 0xFF163158 : 0xFF13254A);
            shard.angle = i % 2 == 0 ? -24 : 21;
            shard.alpha = 0.32;
            layers.push(shard);
        }
        return layers;
    }

    function showCategoryPicker(active:Bool):Void
    {
        pickerOpen = active;
        searchInput.hasFocus = false;
        searchInput.active = !active;
        pickerShift = 0;
        for (element in pickerElements) element.visible = active;
        if (active) refreshPicker();
        else for (portrait in pickerPortraits) portrait.active = false;
    }

    function refreshPicker():Void
    {
        var previous = FlxMath.wrap(category - 1, 0, categories.length - 1);
        var next = FlxMath.wrap(category + 1, 0, categories.length - 1);
        pickerPrevious.text = categories[previous];
        pickerCurrent.text = categories[category];
        pickerNext.text = categories[next];
        pickerDescription.text = categoryDescriptions[category];

        var entries = [previous, category, next];
        monitorSlot = -1;
        videoMonitor.visible = false;
        for (i => portrait in pickerPortraits)
        {
            portrait.changeCharacter(categoryCharacters[entries[i]]);
            portrait.visible = portrait.animation.getByName('idle') != null && portrait.frameWidth > 0 && portrait.frameHeight > 0;
            portrait.active = portrait.visible && !ClientPrefs.data.lowQuality;
            if (!portrait.visible) continue;
            var height = i == 1 ? 340 : 205;
            var width = i == 1 ? 490 : 262;
            var baseline:Float = i == 1 ? 484 : 465;
            var isVideo = portrait.character == 'senpai';
            if (isVideo)
            {
                monitorSlot = i;
                var zoom = height / 340.0;
                videoMonitor.scale.set(zoom, zoom);
                videoMonitor.updateHitbox();
                videoMonitor.y = baseline - videoMonitor.height;
                videoMonitor.visible = true;
                videoMonitor.alpha = i == 1 ? 1 : 0.58;
                width = Std.int(360 * zoom);
                height = Std.int(256 * zoom);
            }
            var fit = Math.min(width, portrait.frameWidth * height / portrait.frameHeight);
            portrait.setGraphicSize(Std.int(Math.max(1, fit)), 0);
            portrait.updateHitbox();
            portrait.y = isVideo ? videoMonitor.y + 153 * videoMonitor.scale.y - portrait.height / 2 : baseline - portrait.height;
            portrait.alpha = i == 1 ? 1 : 0.58;
        }
        layoutPicker();
    }

    function layoutPicker():Void
    {
        if (monitorSlot >= 0)
            videoMonitor.x = portraitCenters[monitorSlot] + pickerShift - 206 * videoMonitor.scale.x;
        for (i => portrait in pickerPortraits)
            portrait.x = portraitCenters[i] + pickerShift - portrait.width / 2;
        pickerPrevious.x = 55 + pickerShift;
        pickerCurrent.x = 388 + pickerShift;
        pickerNext.x = 913 + pickerShift;
    }

    function solid(x:Float, y:Float, w:Int, h:Int, color:Int):FlxSprite
    {
        var s = new FlxSprite(x, y).makeGraphic(w, h, 0xFFFFFFFF);
        s.color = color;
        s.scrollFactor.set(); add(s); return s;
    }
    function label(x:Float, y:Float, w:Float, value:String, size:Int, color:Int, center:Bool):FlxText
    {
        var t = new FlxText(x, y, w, value, size);
        t.setFormat(Paths.font(size >= 21 ? 'Inconsolata-Black.ttf' : 'vcr.ttf'), size, color, center ? CENTER : LEFT);
        t.antialiasing = ClientPrefs.data.antialiasing;
        t.scrollFactor.set(); add(t); return t;
    }
    function skinChoices(splash:Bool):Array<String>
    {
        var defaults = splash ? ClientPrefs.defaultData.splashSkin : ClientPrefs.defaultData.noteSkin;
        var current = splash ? ClientPrefs.data.splashSkin : ClientPrefs.data.noteSkin;
        var stem = splash ? 'noteSplashes' : 'noteSkins';
        var suffix = ClientPrefs.data.noteRGB ? '' : 'NoRGB';
        var choices:Array<String> = [defaults];
        var installed = Mods.mergeAllTextsNamed('images/' + stem + suffix + '/list.txt');
        if (installed.length == 0)
            installed = Mods.mergeAllTextsNamed('images/' + stem + (suffix == '' ? 'NoRGB' : '') + '/list.txt');
        for (entry in installed)
        {
            entry = StringTools.trim(entry);
            if (entry != '' && choices.indexOf(entry) < 0) choices.push(entry);
        }
        // Preserve a selected custom skin even when its mod omitted list.txt.
        if (current != null && current != '' && choices.indexOf(current) < 0) choices.push(current);
        return choices;
    }
    #if SEREIN_3D
    function modelChoices():Array<String>
    {
        ClientPrefs.data.scene3dModel = SceneModelCatalog.normalizeSelection(ClientPrefs.data.scene3dModel);
        var models = SceneModelCatalog.choices();
        if (models.indexOf(ClientPrefs.data.scene3dModel) < 0) models.push(ClientPrefs.data.scene3dModel);
        return models;
    }
    #end
    static function compact(value:String, limit:Int = 23):String
        return value.length <= limit ? value : value.substr(0, limit - 3) + '...';
    function item(name:String, key:String, kind:String, help:String):Dynamic
        return {name:name, key:key, kind:kind, help:help};
    function slider(name:String, key:String, help:String, min:Float, max:Float, step:Float, integer:Bool = false):Dynamic
        return {name:name, key:key, kind:'slider', help:help, min:min, max:max, step:step, integer:integer};
    function choices(name:String, key:String, values:Array<String>, help:String):Dynamic
        return {name:name, key:key, kind:'choice', help:help, options:values};
    function action(name:String, target:String, help:String, ?variable:String):Dynamic
        return {name:name, key:null, kind:'action', help:help, target:target, variable:variable};
    function isAvailable(row:Dynamic):Bool
        return row.key != null && Reflect.fields(ClientPrefs.data).contains(row.key);

    function value(row:Dynamic):String
    {
        if (row.kind == 'action') return 'OPEN  >';
        #if SEREIN_3D
        if (row.key == 'scene3dModel') return '< ' + compact(SceneModelCatalog.label(ClientPrefs.data.scene3dModel)) + ' >';
        #end
        if (!isAvailable(row)) return 'UNAVAILABLE';
        var current:Dynamic = Reflect.field(ClientPrefs.data, row.key);
        return switch (row.kind)
        {
            case 'toggle': current == true ? 'ON' : 'OFF';
            case 'splashToggle': current > 0 ? 'ON' : 'OFF';
            case 'slider':
                var shown = row.max == 1 ? Std.string(Math.round(current * 100)) + '%' : Std.string(Math.round(current * 100) / 100);
                if (row.key == 'framerate') shown += ' FPS';
                if (row.key == 'noteOffset') shown += ' ms';
                '< ' + shown + ' >';
            default: '< ' + compact(Std.string(current)) + ' >';
        };
    }
    function filtered():Array<Dynamic>
    {
        var out:Array<Dynamic> = [];
        var search = query.toLowerCase();
        for (i in 0...pages.length)
        {
            if (search == '' && !categorySections[category].contains(i)) continue;
            for (row in pages[i])
                if (search == '' || row.name.toLowerCase().indexOf(search) >= 0 || sectionNames[i].toLowerCase().indexOf(search) >= 0)
                    out.push({data:row, section:i});
        }
        return out;
    }
    function refresh():Void
    {
        visibleRows = filtered();
        if (visibleRows.length == 0) { selected = 0; offset = 0; }
        else selected = Std.int(Math.max(0, Math.min(selected, visibleRows.length - 1)));
        offset = Std.int(Math.max(0, Math.min(offset, Math.max(0, visibleRows.length - ROW_COUNT))));
        if (selected < offset) offset = selected;
        if (selected >= offset + ROW_COUNT) offset = selected - ROW_COUNT + 1;
        header.text = query == '' ? categories[category] : 'Search results';
        previousCategory.text = '<  ' + categories[FlxMath.wrap(category - 1, 0, categories.length - 1)];
        nextCategory.text = categories[FlxMath.wrap(category + 1, 0, categories.length - 1)] + '  >';
        searchPlaceholder.visible = searchInput.text.length == 0 && !searchInput.hasFocus;
        for (i in 0...ROW_COUNT)
        {
            var at = offset + i;
            var exists = at < visibleRows.length;
            bars[i].visible = exists; rowNames[i].visible = exists; rowValues[i].visible = exists;
            selectionFrames[i].visible = exists && at == selected;
            if (!exists) continue;
            var row:Dynamic = visibleRows[at].data;
            bars[i].color = at == selected ? 0xFF255179 : 0xFF102541;
            rowNames[i].text = row.name;
            rowNames[i].antialiasing = rowValues[i].antialiasing = ClientPrefs.data.antialiasing;
            rowValues[i].text = value(row);
            rowValues[i].color = at == selected ? 0xFFC7F1FF : 0xFFA1C8E6;
        }
        if (visibleRows.length == 0)
        {
            detailTitle.text = 'No matching settings';
            details.text = 'Try a different search, or press Back to clear the query.';
            previewKey = '';
        }
        else
        {
            var chosen:Dynamic = visibleRows[selected].data;
            detailTitle.text = chosen.name;
            details.text = Std.string(chosen.help);
            previewKey = chosen.key == null ? Std.string(chosen.target) : Std.string(chosen.key);
        }
        var section = visibleRows.length == 0 ? -1 : visibleRows[selected].section;
        preview.visible = [1, 4, 5].contains(section)
            || ['scene3dModel', 'scene3dEnabled', '3DPreview', 'downScroll'].contains(previewKey);
        if (preview.visible) preview.refresh(previewKey, sectionNames[section]);
        rowCount.text = visibleRows.length == 0 ? '0 SETTINGS' : (selected + 1) + ' / ' + visibleRows.length + ' SETTINGS';
        scrollThumb.visible = visibleRows.length > ROW_COUNT;
        scrollThumb.y = ROW_Y + (visibleRows.length <= ROW_COUNT ? 0 : offset / (visibleRows.length - ROW_COUNT) * (ROW_COUNT * ROW_STEP - 48));
        selectedHint.text = #if mobile 'SWIPE: scroll   TAP: change / open'
            #else 'LEFT / RIGHT: value   ENTER: open / toggle\nQ / E or LB / RB: category' #end;
        if (query == '') { lastCategory = category; lastSelected = selected; }
    }
    function categoryChange(next:Int):Void
    {
        var direction = next - category;
        category = FlxMath.wrap(next, 0, categories.length - 1);
        selected = offset = 0;
        query = ''; searchInput.text = ''; searchInput.hasFocus = false;
        refresh();
        if (pickerOpen)
        {
            if (direction != 0 && !ClientPrefs.data.lowQuality)
                pickerShift = direction > 0 ? 105 : -105;
            refreshPicker();
        }
    }
    function move(dir:Int):Void
    {
        if (visibleRows.length == 0) return;
        selected = FlxMath.wrap(selected + dir, 0, visibleRows.length - 1);
        refresh();
    }
    function applySettings():Void
    {
        ClientPrefs.saveSettings();
        SettingsRuntime.apply();
        refresh();
    }
    function resetCategory():Void
    {
        searchInput.hasFocus = false;
        var target = category;
        openSubState(new Prompt('Reset ' + categories[target] + ' settings to defaults?', function() {
            var resetSplash = false;
            for (section in categorySections[target]) for (row in pages[section])
                if (isAvailable(row) && Reflect.fields(ClientPrefs.defaultData).contains(row.key))
                {
                    Reflect.setField(ClientPrefs.data, row.key, Reflect.field(ClientPrefs.defaultData, row.key));
                    if (row.key == 'splashAlpha') resetSplash = true;
                }
            if (resetSplash) rememberedSplashAlpha = ClientPrefs.defaultData.splashAlpha;
            applySettings();
        }, null, 'Reset', 'Cancel'));
    }
    function openAction(row:Dynamic):Void
    {
        if (row.target == 'ResetBindings')
        {
            openSubState(new Prompt('Restore default keyboard and gamepad bindings?', function() {
                ClientPrefs.resetKeys();
                ClientPrefs.reloadVolumeKeys();
                ClientPrefs.saveSettings();
            }, null, 'Reset', 'Cancel'));
            return;
        }
        #if android
        if (row.target == 'TouchLab')
        {
            searchInput.hasFocus = false;
            openSubState(new mobile.options.MobileControlsPreviewSubState());
            return;
        }
        #end
        leaving = true;
        searchInput.hasFocus = false;
        FlxG.mouse.visible = false;
        switch (row.target)
        {
            case 'Converter':
                var next = new states.editors.CodenamePsychConverterState();
                next.returnToOptions = true;
                MusicBeatState.switchState(next);
            #if SEREIN_3D
            case '3DPreview':
                MusicBeatState.switchState(new Scene3DPreviewState(true, true));
            #end
            case 'SplashEditor':
                var next = new states.editors.NoteSplashEditorState();
                next.returnToOptions = true;
                MusicBeatState.switchState(next);
            #if MODS_ALLOWED
            case 'Mods':
                var next = new ModsMenuState();
                next.returnToOptions = true;
                MusicBeatState.switchState(next);
            #end
            default:
                MusicBeatState.switchState(new options.OptionsState(row.target == 'Advanced' ? null : row.target, true, row.variable));
        }
    }
    function activate(dir:Int, open:Bool = false):Void
    {
        if (visibleRows.length == 0 || leaving) return;
        var row:Dynamic = visibleRows[selected].data;
        if (row.kind == 'action') { if (open) openAction(row); return; }
        if (!isAvailable(row)) return;
        #if SEREIN_3D
        if (open && row.key == 'scene3dModel')
        {
            openAction(action('3D Preview', '3DPreview', ''));
            return;
        }
        #end
        var current:Dynamic = Reflect.field(ClientPrefs.data, row.key);
        switch (row.kind)
        {
            case 'toggle': Reflect.setField(ClientPrefs.data, row.key, current != true);
            case 'splashToggle':
                if (current > 0) { rememberedSplashAlpha = current; ClientPrefs.data.splashAlpha = 0; }
                else ClientPrefs.data.splashAlpha = rememberedSplashAlpha;
            case 'slider': Reflect.setField(ClientPrefs.data, row.key, SettingsValue.number(current, dir, row.step, row.min, row.max, row.integer));
            case 'choice': Reflect.setField(ClientPrefs.data, row.key, SettingsValue.choice(Std.string(current), dir, row.options));
        }
        applySettings();
    }
    function scrollBy(delta:Int):Void
    {
        if (visibleRows.length == 0) return;
        selected = Std.int(FlxMath.bound(selected + delta, 0, visibleRows.length - 1));
        refresh();
    }
    function scrollbarAt(y:Float):Void
    {
        if (visibleRows.length <= ROW_COUNT) return;
        var amount = FlxMath.bound((y - ROW_Y - 22) / (ROW_COUNT * ROW_STEP - 48), 0, 1);
        offset = Std.int(Math.round(amount * (visibleRows.length - ROW_COUNT)));
        selected = Std.int(FlxMath.bound(selected, offset, offset + ROW_COUNT - 1));
        refresh();
    }
    function pointer(x:Float, y:Float):Void
    {
        if (pickerOpen)
        {
            if (x >= 76 && x < 274 && y >= 605 && y < 692) leaveOptions();
            else if (x >= 36 && x < 368 && y >= 212 && y < 556) categoryChange(category - 1);
            else if (x >= 912 && x < 1244 && y >= 212 && y < 556) categoryChange(category + 1);
            else if (x >= 368 && x < 912 && y >= 143 && y < 573) openCategory();
            return;
        }
        if (y >= 119 && y < 161 && x >= 800 && x < 1039)
        {
            searchInput.hasFocus = true; refresh(); return;
        }
        searchInput.hasFocus = false;
        if (y >= 119 && y < 161)
        {
            if (x >= 76 && x < 300) categoryChange(category - 1);
            else if (x >= 300 && x < 524) categoryChange(category + 1);
            else if (x >= 1050 && x < 1198) resetCategory();
            return;
        }
        if (y >= ROW_Y && y < ROW_Y + ROW_STEP * ROW_COUNT && x >= ROW_X && x < ROW_RIGHT)
        {
            var at = offset + Std.int((y - ROW_Y) / ROW_STEP);
            if (at < visibleRows.length)
            {
                selected = at; refresh();
                var row = visibleRows[at].data;
                if (row.kind == 'action') activate(1, true);
                else if (row.kind == 'toggle' || row.kind == 'splashToggle') activate(1);
                else if (x >= 800) activate(x < 1000 ? -1 : 1);
            }
            return;
        }
        if (x >= ROW_RIGHT && x < 1238 && y >= ROW_Y && y < ROW_Y + ROW_STEP * ROW_COUNT) { scrollbarAt(y); return; }
        #if SEREIN_3D
        if (x >= 840 && x < ROW_RIGHT && y >= 566 && y < 710 && (previewKey == 'scene3dEnabled' || previewKey == 'scene3dModel' || previewKey == '3DPreview'))
        { openAction(action('3D Preview', '3DPreview', '')); return; }
        #end
        if (y >= 653 && y < 708 && x >= ROW_X && x < 228) { back(); return; }
        refresh();
    }
    function back():Void
    {
        if (searchInput.hasFocus) { searchInput.hasFocus = false; refresh(); return; }
        if (query != '') { categoryChange(category); return; }
        if (!pickerOpen)
        {
            showCategoryPicker(true);
            navigationDelay = 0.15;
            return;
        }
        leaveOptions();
    }

    function openCategory():Void
    {
        showCategoryPicker(false);
        navigationDelay = 0.15;
        refresh();
    }

    function leaveOptions():Void
    {
        if (leaving) return;
        leaving = true;
        ClientPrefs.saveSettings();
        FlxG.mouse.visible = false;
        if (fromGameplay)
        {
            backend.StageData.loadDirectory(PlayState.SONG);
            states.LoadingState.loadAndSwitchState(new PlayState());
            if (FlxG.sound.music != null) FlxG.sound.music.volume = 0;
        }
        else MusicBeatState.switchState(new MainMenuState());
    }
    override public function update(elapsed:Float):Void
    {
        if (pickerOpen && pickerShift != 0)
        {
            pickerShift *= Math.max(0, 1 - elapsed * 11);
            if (Math.abs(pickerShift) < 0.5) pickerShift = 0;
            layoutPicker();
        }
        if (navigationDelay > 0)
        {
            navigationDelay = Math.max(0, navigationDelay - elapsed);
            super.update(elapsed);
            return;
        }
        if (!leaving && subState == null)
        {
            searchPlaceholder.visible = searchInput.text.length == 0 && !searchInput.hasFocus;
            if (searchInput.hasFocus)
            {
                if (controls.BACK) { searchInput.hasFocus = false; refresh(); }
            }
            else
            {
                if (controls.BACK) { back(); super.update(elapsed); return; }
                if (!pickerOpen && FlxG.keys.justPressed.TAB)
                {
                    searchInput.hasFocus = true;
                    refresh();
                    super.update(elapsed);
                    return;
                }
                if (FlxG.keys.justPressed.Q) categoryChange(category - 1);
                if (FlxG.keys.justPressed.E) categoryChange(category + 1);
                var pad = FlxG.gamepads.firstActive;
                if (pad != null)
                {
                    if (pad.justPressed.LEFT_SHOULDER) categoryChange(category - 1);
                    if (pad.justPressed.RIGHT_SHOULDER) categoryChange(category + 1);
                }
                if (pickerOpen)
                {
                    if (controls.UI_LEFT_P) categoryChange(category - 1);
                    if (controls.UI_RIGHT_P) categoryChange(category + 1);
                    if (controls.ACCEPT) { openCategory(); super.update(elapsed); return; }
                }
                else
                {
                    if (controls.UI_UP_P) move(-1);
                    if (controls.UI_DOWN_P) move(1);
                    if (controls.UI_LEFT_P) activate(-1);
                    if (controls.UI_RIGHT_P) activate(1);
                    if (controls.ACCEPT) activate(1, true);
                }
            }
            #if desktop
            if (!leaving && FlxG.mouse.justPressed)
            {
                FlxG.mouse.getScreenPosition(FlxG.camera, cursor);
                draggingScroll = !pickerOpen && cursor.x >= ROW_RIGHT && cursor.x < 1238 && cursor.y >= ROW_Y && cursor.y < ROW_Y + ROW_STEP * ROW_COUNT;
                pointer(cursor.x, cursor.y);
            }
            if (!FlxG.mouse.pressed) draggingScroll = false;
            if (draggingScroll && FlxG.mouse.pressed)
            {
                FlxG.mouse.getScreenPosition(FlxG.camera, cursor);
                scrollbarAt(cursor.y);
            }
            if (!searchInput.hasFocus && FlxG.mouse.wheel != 0)
            {
                if (pickerOpen) categoryChange(category - Std.int(FlxG.mouse.wheel));
                else scrollBy(Std.int(-FlxG.mouse.wheel));
            }
            #end
            #if mobile
            var trackedTouchFound = false;
            for (touch in FlxG.touches.list)
            {
                if (leaving) break;
                touch.getScreenPosition(FlxG.camera, cursor);
                if (touch.justPressed && touchId == -1 && !mobile.backend.MobileControls.ownsMenuTouch(touch))
                {
                    touchId = touch.touchPointID;
                    touchStartX = cursor.x; touchStartY = touchLastY = cursor.y; touchScrolled = false;
                }
                if (touch.touchPointID != touchId) continue;
                trackedTouchFound = true;
                if (!pickerOpen && touchStartX >= ROW_X && touchStartX < 1238 && touchStartY >= ROW_Y && touchStartY < ROW_Y + ROW_STEP * ROW_COUNT)
                {
                    if (Math.abs(cursor.y - touchStartY) > 18) touchScrolled = true;
                    if (touchScrolled && Math.abs(cursor.y - touchLastY) >= ROW_STEP)
                    {
                        scrollBy(cursor.y < touchLastY ? 1 : -1);
                        touchLastY = cursor.y;
                    }
                }
                if (touch.justReleased)
                {
                    var horizontal = cursor.x - touchStartX;
                    var vertical = cursor.y - touchStartY;
                    if (pickerOpen && touchStartY >= 143 && touchStartY < 573 && Math.abs(horizontal) > 60 && Math.abs(vertical) < 70)
                        categoryChange(category + (horizontal < 0 ? 1 : -1));
                    else if (!touchScrolled && Math.abs(horizontal) < 24 && Math.abs(vertical) < 24)
                        pointer(cursor.x, cursor.y);
                    touchId = -1;
                }
            }
            if (!trackedTouchFound) touchId = -1;
            #end
        }
        super.update(elapsed);
    }
    override public function closeSubState():Void
    {
        super.closeSubState();
        controls.isInSubstate = false;
        navigationDelay = 0.15;
        refresh();
    }
    override public function destroy():Void
    {
        if (searchInput != null) searchInput.hasFocus = false;
        FlxG.mouse.visible = false;
        super.destroy();
    }
}
