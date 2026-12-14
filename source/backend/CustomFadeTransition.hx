package backend;

import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.util.FlxGradient;
import objects.SereinLoadingView;
import backend.ui.FoundationVisualMath;

/** Serein's blue fade/slide transition. The optional vanilla wipe keeps its
 * original setting; both paths share one callback and one owned camera. */
class CustomFadeTransition extends MusicBeatSubstate
{
    public static var finishCallback:Void->Void;
    public static var isTransitioning:Bool = false;
    public static var currentTransition:CustomFadeTransition;
    var duration:Float;
    var isTransIn:Bool;
    var closed:Bool = false;
    var destroyed:Bool = false;
    var cancelled:Bool = false;
    var ownedCamera:FlxCamera;
    var scene:SereinLoadingView;
    var tween:FlxTween;
    var gradient:FlxSprite;
    var cover:FlxSprite;
    var menuStyle:String;
    var menuBands:Array<FlxSprite> = [];
    var menuElapsed:Float = 0;

    public static function initCustomTransitionScript():Void {}

    public static function cancelCurrentTransition():Void
    {
        var old = currentTransition;
        finishCallback = null;
        if (old != null)
        {
            old.cancelled = true;
            old.close();
        }
        if (currentTransition == old)
        {
            currentTransition = null;
            isTransitioning = false;
        }
    }

    public function new(duration:Float = 0.5, isTransIn:Bool, ?menuStyle:String)
    {
        if (currentTransition != null) cancelCurrentTransition();
        this.duration = Math.max(0.01, duration);
        this.isTransIn = isTransIn;
        this.menuStyle = menuStyle;
        super();
        currentTransition = this;
        isTransitioning = true;
    }

    override function create():Void
    {
        super.create();
        if (currentTransition != this || cancelled) { close(); return; }
        ownedCamera = new FlxCamera();
        ownedCamera.bgColor = 0;
        FlxG.cameras.add(ownedCamera, false);
        cameras = [ownedCamera];
        if (menuStyle != null && !ClientPrefs.data.lowQuality && !ClientPrefs.data.vanillaTransition)
        {
            // Story uses vertical panels, the other menus horizontal bands.
            // These are scaled solid sprites, so no custom shader or large
            // intermediate render target is necessary.
            var vertical = menuStyle == 'story';
            var cross = vertical ? FlxG.width : FlxG.height;
            var band = Std.int(Math.ceil(cross / FoundationVisualMath.BAND_COUNT));
            for (i in 0...FoundationVisualMath.BAND_COUNT)
            {
                var sprite = new FlxSprite().makeGraphic(1, 1, i % 2 == 0 ? 0xFF163158 : 0xFF0E1D3B);
                sprite.setGraphicSize(vertical ? band + 1 : FlxG.width, vertical ? FlxG.height : band + 1);
                sprite.updateHitbox();
                sprite.scrollFactor.set();
                sprite.antialiasing = false;
                menuBands.push(sprite);
                add(sprite);
            }
            positionMenuBands();
            objects.GlobalLoadingOverlay.hide(true);
        }
        else if (ClientPrefs.data.vanillaTransition)
        {
            gradient = FlxGradient.createGradientFlxSprite(FlxG.width, FlxG.height,
                isTransIn ? [0x00000000, 0xFF000000] : [0xFF000000, 0x00000000]);
            gradient.scrollFactor.set();
            cover = new FlxSprite().makeGraphic(FlxG.width, FlxG.height + 400, 0xFF000000);
            cover.scrollFactor.set();
            gradient.y = isTransIn ? -cover.height : -gradient.height;
            add(gradient); add(cover);
        }
        else
        {
            scene = new SereinLoadingView(FlxG.width, FlxG.height, false);
            scene.alpha = isTransIn ? 1 : 0;
            scene.x = isTransIn ? 0 : -24;
            add(scene);
            objects.GlobalLoadingOverlay.hide(true);
            tween = FlxTween.tween(scene, {alpha:isTransIn ? 0 : 1, x:isTransIn ? 24 : 0}, duration,
                {ease:FlxEase.cubeInOut, onComplete:function(_) complete()});
        }
    }

    function positionMenuBands():Void
    {
        var vertical = menuStyle == 'story';
        var cross = vertical ? FlxG.width : FlxG.height;
        var band = Math.ceil(cross / FoundationVisualMath.BAND_COUNT);
        var extent = vertical ? FlxG.height : FlxG.width;
        for (i in 0...menuBands.length)
        {
            var offset = FoundationVisualMath.menuBandOffset(i, menuElapsed, extent, isTransIn);
            menuBands[i].setPosition(vertical ? i * band : offset, vertical ? offset : i * band);
        }
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        if (closed || cancelled) return;
        if (menuBands.length > 0)
        {
            menuElapsed += Math.max(0, elapsed);
            positionMenuBands();
            if (FoundationVisualMath.wipeComplete(menuElapsed)) complete();
            return;
        }
        if (gradient == null) return;
        var target = gradient.height + 50;
        gradient.y += (FlxG.height + target) * elapsed / duration;
        cover.y = isTransIn ? gradient.y + gradient.height : gradient.y - cover.height;
        if (gradient.y >= target) complete();
    }

    function complete():Void
    {
        if (closed || cancelled || currentTransition != this) return;
        if (isTransIn) { close(); return; }
        // Release this transition before switching; the destination can create
        // its own incoming transition without the old destroy clearing it.
        var callback = finishCallback;
        finishCallback = null;
        currentTransition = null;
        isTransitioning = false;
        if (callback != null) callback();
        else close();
    }

    override function close():Void
    {
        if (closed) return;
        closed = true;
        if (tween != null) tween.cancel();
        if (currentTransition == this)
        {
            currentTransition = null;
            isTransitioning = false;
            finishCallback = null;
        }
        super.close();
    }

    override function destroy():Void
    {
        if (destroyed) return;
        destroyed = true;
        if (tween != null) { tween.cancel(); tween = null; }
        if (currentTransition == this)
        {
            currentTransition = null;
            isTransitioning = false;
            finishCallback = null;
        }
        if (ownedCamera != null)
        {
            FlxG.cameras.remove(ownedCamera, true);
            ownedCamera = null;
        }
        // FlxSubState owns the child sprites. Destroy them once, even when
        // close() ran first, so repeated menu visits do not leave cameras/UI.
        super.destroy();
    }
}
