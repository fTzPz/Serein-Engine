package mobile.objects;

import flixel.util.FlxSignal.FlxTypedSignal;
import serein.ui.MobileLayout;
import serein.ui.MobileLayout.TouchRect;

/** Psych 1.0.4-style rendering with Serein's existing lane/action IDs. */
class Hitbox extends MobileInputManager implements IMobileControls
{
    public var buttonLeft:TouchButton;
    public var buttonDown:TouchButton;
    public var buttonUp:TouchButton;
    public var buttonRight:TouchButton;
    public var buttonExtra:TouchButton;
    public var buttonExtra2:TouchButton;
    public var instance:MobileInputManager;
    public var onButtonDown:FlxTypedSignal<TouchButton->Void> = new FlxTypedSignal<TouchButton->Void>();
    public var onButtonUp:FlxTypedSignal<TouchButton->Void> = new FlxTypedSignal<TouchButton->Void>();
    var lanes:Array<TouchButton> = [];
    var extraMode:ExtraActions;
    var arrows:Bool;
    var preview:Bool;
    var previewArea:TouchRect;
    public var inputAllowed:FlxPoint->Bool = null;

    public function new(?extraMode:ExtraActions = NONE, ?arrowsLayout:Bool = false, preview:Bool = false, ?previewArea:TouchRect)
    {
        super();
        instance = this;
        #if !android
        active = visible = false;
        #else
        this.extraMode = extraMode;
        this.arrows = arrowsLayout;
        this.preview = preview;
        this.previewArea = previewArea;
        instance = this;
        scrollFactor.set();
        refresh();
        #end
    }

    public function refresh():Void
    {
        #if android
        if(buttonExtra != null && members.indexOf(buttonExtra) < 0) buttonExtra.destroy();
        if(buttonExtra2 != null && members.indexOf(buttonExtra2) < 0) buttonExtra2.destroy();
        for(button in members.copy()) if(button != null) { remove(button,true); button.destroy(); }
        lanes = [];
        var extras = extraMode == DOUBLE ? 2 : (extraMode == SINGLE ? 1 : 0);
        var area = previewArea ?? {x:0., y:0., width:FlxG.width * 1., height:FlxG.height * 1.};
        var width = Std.int(area.width);
        var height = Std.int(area.height);
        var rects = MobileLayout.lanes(width,height,extras,ClientPrefs.data.hitboxPos);
        var ids:Array<Array<MobileInputID>> = [
            [HITBOX_LEFT,NOTE_LEFT],[HITBOX_DOWN,NOTE_DOWN],[HITBOX_UP,NOTE_UP],[HITBOX_RIGHT,NOTE_RIGHT]];
        for(i in 0...4)
        {
            var region = rects[i];
            var rect = region;
            if(arrows || ClientPrefs.data.hitboxMode == 'Arrows') {
                rect = MobileLayout.arrow(rect,height);
            }
            var button = new TouchButton(area.x+rect.x,area.y+rect.y,ids[i]);
            button.loadGraphic(HitboxStyle.createLaneBitmap(
                ClientPrefs.data.hitboxStyle,
                Std.int(rect.width),Std.int(rect.height),i));
            if(!preview) button.touchRegion = {x:area.x+region.x,y:area.y+region.y,width:region.width,height:region.height};
            setup(button);
            button.repeatTouchPresses = !preview;
            if ((arrows || ClientPrefs.data.hitboxMode == 'Arrows') && ClientPrefs.data.hitboxStyle != 'Arrows') {
                var marker = new FlxText(0,0,rect.width,['<','v','^','>'][i],Std.int(rect.height*0.4));
                marker.setFormat(Paths.font('vcr.ttf'),Std.int(rect.height*0.4),FlxColor.WHITE,CENTER);
                button.label = marker;
            }
            button.color = laneColor(i);
            lanes.push(button);
            add(button);
        }
        buttonLeft=lanes[0];buttonDown=lanes[1];buttonUp=lanes[2];buttonRight=lanes[3];
        buttonExtra = new TouchButton(0,0,[EXTRA_1]);
        buttonExtra2 = new TouchButton(0,0,[EXTRA_2]);
        if(extras > 0) {
            for(i in 0...extras) {
                var button = i == 0 ? buttonExtra : buttonExtra2;
                var rect = MobileLayout.extra(width,height,extras,i,ClientPrefs.data.hitboxPos);
                button.setPosition(area.x+rect.x,area.y+rect.y);
                button.makeGraphic(Std.int(rect.width),Std.int(rect.height),i == 0 ? 0xFF0066FF : 0xFFA6FF00);
                if(!preview) button.touchRegion = {x:area.x+rect.x,y:area.y+rect.y,width:rect.width,height:rect.height};
                setup(button);
                button.repeatTouchPresses = false;
                var caption = i == 0 ? 'DODGE' : 'ATTACK';
                var key = i == 0 ? ClientPrefs.data.mobileExtra1Key : ClientPrefs.data.mobileExtra2Key;
                var size = Std.int(Math.max(10, Math.min(24, Math.min(rect.height * 0.42, rect.width / 12))));
                var label = new FlxText(0, 0, rect.width, caption + '  [' + key + ']', size);
                label.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER);
                label.setBorderStyle(OUTLINE, FlxColor.BLACK, 1.5);
                button.label = label;
                add(button);
            }
        }
        updateTrackedButtons();
        #end
    }

    public function extraAt(pointer:flixel.input.FlxPointer):Int
    {
        if (preview || extraMode == NONE) return -1;
        for (i in 0...2) {
            var button = i == 0 ? buttonExtra : buttonExtra2;
            if (button == null || !button.exists || !button.visible || !button.active || members.indexOf(button) < 0) continue;
            for (camera in button.cameras) if (button.acceptsPointer(pointer,camera)) return i;
        }
        return -1;
    }

    public function heldExtras():Int
    {
        if (preview || extraMode == NONE) return 0;
        var mask = 0;
        for (touch in FlxG.touches.list) {
            if (buttonExtra != null && buttonExtra.acceptsHeldTouch(touch)) mask |= 1;
            if (extraMode == DOUBLE && buttonExtra2 != null && buttonExtra2.acceptsHeldTouch(touch)) mask |= 2;
        }
        return mask;
    }

    /** Extra actions never participate in note replay. */
    public function laneAt(pointer:flixel.input.FlxPointer):Int
    {
        for (index => button in lanes)
        {
            if (button == null || !button.exists || !button.visible || !button.active) continue;
            for (camera in button.cameras)
                if (button.acceptsPointer(pointer, camera)) return index;
        }
        return -1;
    }

    function setup(button:TouchButton):Void
    {
        button.statusIndicatorType = NONE;
        button.inputAllowed = point -> inputAllowed == null || inputAllowed(point);
        button.statusAlphas = [];
        button.alpha = idleAlpha();
        button.holdWhileTouched = true;
        button.immovable = button.multiTouch = true;
        button.solid = button.moves = false;
        button.scrollFactor.set();
        button.onDown.callback = function() onButtonDown.dispatch(button);
        button.onUp.callback = button.onOut.callback = function() onButtonUp.dispatch(button);
    }

    override public function update(elapsed:Float):Void
    {
        super.update(elapsed);
        var idle = idleAlpha();
        for(button in members) if(button != null) {
            var target = button.pressed ? (preview ? Math.max(0.52, ClientPrefs.data.controlsAlpha) : ClientPrefs.data.controlsAlpha) : idle;
            if(ClientPrefs.data.hitboxInvisible && !preview) target = 0.00001;
            // Press feedback must be visible on the first rendered frame.
            if(button.pressed) button.alpha = target;
            else button.alpha += (target-button.alpha)*(1-Math.exp(-Math.max(0,elapsed)*12));
        }
        for(i in 0...lanes.length) lanes[i].color = laneColor(i);
    }

    function idleAlpha():Float
    {
        if (ClientPrefs.data.hitboxInvisible && !preview) return 0.00001;
        if (preview) return Math.max(0.26, ClientPrefs.data.controlsAlpha * 0.4);
        var strength = arrows || ClientPrefs.data.hitboxMode == 'Arrows' ? 0.32
            : ClientPrefs.data.hitboxStyle == 'Serein Glow' ? 0.20 : 0.12;
        return Math.max(0.00001, ClientPrefs.data.controlsAlpha * strength);
    }

    function laneColor(i:Int):FlxColor
        return ClientPrefs.data.hitboxStyle == 'Image' && HitboxStyle.hasImage()
            && !ClientPrefs.data.hitboxImageTint ? FlxColor.WHITE : HitboxStyle.laneColor(i);

    override public function destroy():Void
    {
        // Extra buttons may be allocated without being part of the group.
        if(buttonExtra != null && members.indexOf(buttonExtra) < 0) buttonExtra.destroy();
        if(buttonExtra2 != null && members.indexOf(buttonExtra2) < 0) buttonExtra2.destroy();
        onButtonDown.destroy();onButtonUp.destroy();
        super.destroy();
    }
}
