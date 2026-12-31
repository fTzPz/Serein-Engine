package states.editors;

#if SEREIN_3D
import backend.serein3d.SceneDefinition;
import backend.serein3d.Scene3DRuntime;
import backend.serein3d.SceneModelCatalog;

/** A built-in preview that exercises the same renderer used by songs. */
class Scene3DPreviewState extends MusicBeatState
{
    var scene:Scene3DRuntime;
    var status:FlxText;
    var errorText:FlxText;
    var errorBackground:FlxSprite;
    var seconds:Float = 0;
    var playing:Bool = true;
    var yaw:Float = 0;
    var elevation:Float = 280;
    var leaving:Bool = false;
    var error:String = '';
    var displayedError:String = null;
    var expectedModels:Array<String> = [];
    var loadedModels:Array<String> = [];
    var modelLabel:String = '';
    var returnToGraphics:Bool;
    var returnToDashboard:Bool;
    var navigationDelay:Float = 0.2;
    var reportedReady:Bool = false;

    public function new(returnToGraphics:Bool = false, returnToDashboard:Bool = false)
    {
        super();
        this.returnToGraphics = returnToGraphics;
        this.returnToDashboard = returnToDashboard;
    }

    override function create():Void
    {
        super.create();
        controls.isInSubstate = false;
        FlxG.camera.bgColor = 0xFF101827;
        var selected = SceneModelCatalog.normalizeSelection(ClientPrefs.data.scene3dModel);
        if (selected != ClientPrefs.data.scene3dModel)
        {
            ClientPrefs.data.scene3dModel = selected;
            ClientPrefs.saveSettings();
        }
        var fullModelLabel = SceneModelCatalog.label(selected);
        modelLabel = fullModelLabel.length > 80 ? fullModelLabel.substr(0, 38) + '...' + fullModelLabel.substr(fullModelLabel.length - 39) : fullModelLabel;
        try
        {
            var definition = SceneDefinition.parse(Paths.getTextFromFile('stages3d/serein3d-demo.json', returnToGraphics));
            definition = SceneModelCatalog.applySelection(definition, selected);
            for (object in cast(definition.objects, Array<Dynamic>))
                if (object.type == 'model') expectedModels.push(object.id);

            // An explicit preview remains available when gameplay 3D rendering is disabled.
            var previewScene = new Scene3DRuntime(definition, FlxG.camera);
            scene = previewScene;
            scene.onError = function(message:String) {
                if (!leaving && scene == previewScene) error = message;
            };
            scene.onModelLoaded = function(id:String) {
                if (!leaving && scene == previewScene && expectedModels.indexOf(id) >= 0 && loadedModels.indexOf(id) < 0)
                    loadedModels.push(id);
            };
            if (scene.lastError != '') error = scene.lastError;
        }
        catch (exception:Dynamic) error = Std.string(exception);

        var headerBackground = new FlxSprite(12, 12).makeGraphic(FlxG.width - 24, 182, 0xDC101827);
        headerBackground.scrollFactor.set();
        add(headerBackground);
        var title = new FlxText(28, 24, FlxG.width - 56, returnToGraphics ? '3D MODEL PREVIEW' : '3D SCENE PREVIEW', 28);
        title.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
        title.scrollFactor.set();
        add(title);
        status = new FlxText(28, 64, FlxG.width - 56, '', 18);
        status.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
        status.fieldHeight = 88;
        status.scrollFactor.set();
        add(status);
        var scope = new FlxText(28, 164, FlxG.width - 56,
            'For scenes that allow model selection. Reopen or restart the scene/song to apply.', 15);
        scope.setFormat(Paths.font('vcr.ttf'), 15, 0xFFA7C8E8, LEFT, OUTLINE, FlxColor.BLACK);
        scope.scrollFactor.set();
        add(scope);
        errorBackground = new FlxSprite(12, 204).makeGraphic(FlxG.width - 24, 108, 0xEA3B1720);
        errorBackground.scrollFactor.set();
        add(errorBackground);
        errorText = new FlxText(28, 216, FlxG.width - 56, '', 18);
        errorText.setFormat(Paths.font('vcr.ttf'), 18, 0xFFFFA8A8, LEFT, OUTLINE, FlxColor.BLACK);
        errorText.fieldHeight = 84;
        errorText.scrollFactor.set();
        add(errorText);
        var help = new FlxText(250, FlxG.height - 82, FlxG.width - 500,
            'LEFT/RIGHT: orbit    UP/DOWN: height\nACCEPT / A: pause    BACK / B: ' + (returnToGraphics ? 'graphics settings' : 'editors'), 16);
        help.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
        help.scrollFactor.set();
        add(help);
        addTouchPad('LEFT_FULL', 'A_B');
        refreshStatus();
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        if (leaving) return;
        if (!Math.isFinite(elapsed) || elapsed < 0) return;
        if (navigationDelay > 0) navigationDelay = Math.max(0, navigationDelay - elapsed);
        else
        {
            if (controls.BACK)
            {
                leaving = true;
                disposeScene();
                FlxG.sound.play(Paths.sound('cancelMenu'));
                if (returnToGraphics)
                    MusicBeatState.switchState(new options.OptionsState('Graphics', returnToDashboard, 'scene3dModel'));
                else
                {
                    MusicBeatState.switchState(new MasterEditorMenu());
                    if (FlxG.sound.music != null) FlxG.sound.music.volume = 0.7;
                }
                return;
            }
            if (controls.ACCEPT) playing = !playing;
            if (controls.UI_LEFT) yaw -= elapsed;
            if (controls.UI_RIGHT) yaw += elapsed;
            if (controls.UI_UP) elevation += elapsed * 250;
            if (controls.UI_DOWN) elevation -= elapsed * 250;
        }
        elevation = Math.max(-400, Math.min(1200, elevation));
        yaw %= Math.PI * 2;
        if (playing) seconds += elapsed;
        if (scene != null)
        {
            try
            {
                scene.setCamera([Math.sin(yaw) * 950, elevation, -Math.cos(yaw) * 950], [0, 40, 120]);
                scene.update((seconds * 2) % 16, seconds * 1000);
            }
            catch (exception:Dynamic)
            {
                error = Std.string(exception);
                disposeScene();
            }
        }
        refreshStatus();
    }

    function refreshStatus():Void
    {
        // Query state as well as listening for events: a small embedded model
        // may complete before the preview installs its callback.
        if (scene != null)
            for (id in expectedModels)
                if (scene.modelState(id) == 'ready' && loadedModels.indexOf(id) < 0) loadedModels.push(id);
        var modelState = expectedModels.length > 0 ? loadedModels.length + '/' + expectedModels.length + ' loaded' : 'unavailable';
        var graphicsState = scene == null ? 'unavailable' : (scene.ready ? 'ready' : 'waiting');
        status.text = 'Selected model: ' + modelLabel
            + '\nModel load: ' + modelState + '    Graphics context: ' + graphicsState
            + '\nGameplay 3D: ' + (ClientPrefs.data.scene3dEnabled ? 'ON' : 'OFF (preview remains enabled)')
            + '    Animation: ' + (playing ? 'playing' : 'paused');
        errorBackground.visible = errorText.visible = error != '';
        if (displayedError != error)
        {
            displayedError = error;
            // Fit the actual wrapped glyphs inside the panel; retain the complete diagnostic in error.
            var message = StringTools.replace(StringTools.replace(error, '\r', ''), '\n', ' ');
            var visibleLength = Std.int(Math.min(message.length, 360));
            errorText.text = '3D ERROR: ' + message.substr(0, visibleLength) + (visibleLength < message.length ? '...' : '');
            while (errorText.textField.textHeight > 80 && visibleLength > 0)
            {
                visibleLength = Std.int(Math.max(0, visibleLength - 12));
                errorText.text = '3D ERROR: ' + message.substr(0, visibleLength) + '...';
            }
        }
    }

    function disposeScene():Void
    {
        var previous = scene;
        scene = null;
        if (previous != null)
        {
            previous.onError = null;
            previous.onModelLoaded = null;
            previous.dispose();
        }
    }

    override function draw():Void
    {
        if (scene != null)
        {
            scene.render();
            if (scene.ready && !reportedReady)
            {
                reportedReady = true;
                trace('Serein 3D preview ready');
            }
        }
        super.draw();
    }

    override function destroy():Void
    {
        leaving = true;
        disposeScene();
        super.destroy();
    }
}
#end
