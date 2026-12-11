package options;

import objects.Note;
import shaders.RGBPalette;

/** Small, isolated HUD preview. Never changes PlayState, song assets or global note palettes. */
class SereinOptionsPreview extends FlxSpriteGroup
{
    var notes:Array<FlxSprite> = [];
    var healthBack:FlxSprite;
    var healthBarPreview:FlxSprite;
    var timeBar:FlxSprite;
    var caption:FlxText;
    var badge:FlxText;
    var lastSkin:String = '';
    var audioBars:Array<FlxSprite> = [];
    var mode:String = '';

    public function new(x:Float, y:Float)
    {
        super(x, y);
        block(0, 0, 358, 174, 0xFF081426);
        for (i in 0...9) block(20 + i * 40, 16, 1, 130, 0xFF112A44);
        for (i in 0...4) block(16, 22 + i * 36, 326, 1, 0xFF112A44);
        timeBar = block(90, 14, 178, 3, 0xFF80D2FF);
        for (i in 0...4)
        {
            var note = new FlxSprite(0, 0);
            note.scrollFactor.set();
            notes.push(note);
            add(note);
        }
        healthBack = block(42, 130, 274, 7, 0xFF8658B5);
        healthBarPreview = block(151, 130, 165, 7, 0xFF70CEFA);
        for (i in 0...16)
        {
            var bar = block(36 + i * 18, 45, 10, 62, 0xFF70CEFA);
            audioBars.push(bar);
        }
        caption = text(12, 147, 334, 'HUD PREVIEW', 13, 0xFF8FABC6);
        badge = text(18, 42, 322, '', 25, 0xFFB8E6FF);
    }

    function block(x:Float, y:Float, width:Int, height:Int, color:Int):FlxSprite
    {
        var sprite = new FlxSprite(x, y).makeGraphic(width, height, 0xFFFFFFFF);
        sprite.color = color;
        sprite.scrollFactor.set();
        add(sprite);
        return sprite;
    }

    function text(x:Float, y:Float, width:Float, value:String, size:Int, color:Int):FlxText
    {
        var label = new FlxText(x, y, width, value, size);
        label.setFormat(Paths.font('vcr.ttf'), size, color, CENTER);
        label.scrollFactor.set();
        add(label);
        return label;
    }

    public function refresh(key:String, category:String):Void
    {
        mode = category == 'Audio' ? 'audio' : (key == 'scene3dModel' || key == 'scene3dEnabled' || key == '3DPreview' ? '3d' : 'hud');
        var skin = Note.resolveNoteSkinPath(null, false);
        var prefixes = ['arrowLEFT', 'arrowDOWN', 'arrowUP', 'arrowRIGHT'];
        for (i in 0...4)
        {
            var note = notes[i];
            if (skin != lastSkin)
            {
                try
                {
                    note.frames = Paths.getSparrowAtlas(skin);
                    note.animation.addByPrefix('preview', prefixes[i], 24, true);
                    note.animation.play('preview', true);
                    note.setGraphicSize(48);
                    note.updateHitbox();
                }
                catch (error:Dynamic)
                {
                    // A broken mod skin must not prevent settings from opening.
                    note.makeGraphic(40, 40, 0xFF70CEFA);
                }
            }
            note.antialiasing = ClientPrefs.data.antialiasing;
            note.shader = null;
            if (ClientPrefs.data.noteRGB && skin.toLowerCase().indexOf('notitg') < 0)
            {
                var palette = new RGBPalette();
                var colors = ClientPrefs.data.arrowRGB[i];
                if (colors != null && colors.length >= 3)
                {
                    palette.r = colors[0]; palette.g = colors[1]; palette.b = colors[2];
                    note.shader = palette.shader;
                }
            }
            note.x = x + 48 + i * 66;
            note.y = y + (ClientPrefs.data.downScroll ? 78 : 43);
            note.visible = mode == 'hud' && !ClientPrefs.data.hideHud;
        }
        lastSkin = skin;
        healthBarPreview.visible = healthBack.visible = mode == 'hud' && !ClientPrefs.data.hideHud;
        healthBarPreview.alpha = healthBack.alpha = ClientPrefs.data.healthBarAlpha;
        timeBar.visible = mode == 'hud' && !ClientPrefs.data.hideHud && ClientPrefs.data.timeBarType != 'Disabled';
        badge.visible = mode == '3d';
        badge.text = '3D SCENE\n\nOPEN PREVIEW  >';
        caption.text = switch (mode)
        {
            case '3d': ClientPrefs.data.scene3dEnabled ? 'SCENE RENDERING: ON' : 'SCENE RENDERING: OFF';
            case 'audio': 'MUSIC                         SFX';
            default: ClientPrefs.data.hideHud ? 'HUD HIDDEN' : 'NOTE SKIN: ' + ClientPrefs.data.noteSkin.toUpperCase();
        };
        for (i in 0...audioBars.length)
        {
            var bar = audioBars[i];
            bar.visible = mode == 'audio';
            var volume = i < 8 ? ClientPrefs.data.musicVolume : ClientPrefs.data.sfxVolume;
            bar.scale.y = Math.max(0.025, volume * (0.35 + ((i * 7) % 9) / 14));
            bar.alpha = volume > 0 ? 1 : 0.2;
        }
    }
}
