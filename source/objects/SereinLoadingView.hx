package objects;

import backend.EngineInfo;
import flixel.group.FlxSpriteGroup;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.display.CapsStyle;
import openfl.display.JointStyle;

/** Original Serein loading artwork: a blue flowing S, quiet orbital motion
 * and a left-aligned wordmark. No borrowed loading-screen textures or shaders. */
class SereinLoadingView extends FlxSpriteGroup
{
    public static inline var BACKGROUND:Int = 0xFF061426;
    public static inline var BLUE:Int = 0xFF53C8FF;
    public static inline var TRACK:Int = 0xFF183B5B;
    public var progressText(default, null):FlxText;
    public var statusText(default, null):FlxText;
    var satellite:FlxSprite;
    var secondSatellite:FlxSprite;
    var centerX:Float;
    var centerY:Float;
    var radius:Float;
    var elapsedTime:Float = 0;

    public function new(width:Int, height:Int, progress:Bool = true)
    {
        super();
        scrollFactor.set();
        add(new FlxSprite().makeGraphic(width, height, BACKGROUND));
        // The slim upper rule and generous margins stay clear of phone insets.
        block(width * 0.08, height * 0.12, 36, 3, BLUE);
        label(width * 0.08 + 50, height * 0.12 - 8, width * 0.5, 'SEREIN  /  ENGINE', 16, 0xFF83B6DC);
        var titleSize = Std.int(Math.max(36, Math.min(76, width * 0.060)));
        label(width * 0.08, height * 0.37, width * 0.58, 'SEREIN', titleSize, 0xFFF0F8FF);
        label(width * 0.083, height * 0.37 + titleSize + 6, width * 0.5, 'E N G I N E', 24, BLUE);
        label(width * 0.083, height * 0.61, width * 0.52, 'A new rhythm. Your own world.', 17, 0xFF819DB9);

        var size = Std.int(Math.min(height * 0.47, width * 0.30));
        centerX = width * 0.78;
        centerY = height * 0.46;
        radius = size * 0.44;
        var emblem = new FlxSprite(centerX - size / 2, centerY - size / 2).loadGraphic(makeEmblem(size));
        emblem.antialiasing = ClientPrefs.data.antialiasing;
        add(emblem);
        satellite = block(0, 0, 6, 6, BLUE);
        secondSatellite = block(0, 0, 4, 4, 0xFF477DF2);
        statusText = label(width * 0.08, height * 0.78 - 30, width * 0.40,
            progress ? 'LOADING RESOURCES' : 'SEREIN ENGINE', 15, 0xFF8FC8F0);
        progressText = label(width * 0.08 + width * 0.50 - 100, height * 0.78 - 30, 100, '', 15, BLUE);
        progressText.alignment = RIGHT;
        if (!progress) label(width * 0.08, height * 0.78, width * 0.50, 'Loading...', 16, 0xFF819DB9);
        block(width * 0.08, height * 0.89, Std.int(width * 0.84), 1, 0xFF17324B);
        label(width * 0.08, height * 0.91, width * 0.60, 'SEREIN ENGINE', 13, 0xFF6789AA);
        var version = label(width * 0.65, height * 0.91, width * 0.27, EngineInfo.DISPLAY_VERSION, 13, 0xFF6789AA);
        version.alignment = RIGHT;
        update(0);
    }

    function block(x:Float, y:Float, width:Int, height:Int, color:Int):FlxSprite
    {
        var sprite = new FlxSprite(x, y).makeGraphic(width, height, color);
        sprite.scrollFactor.set();
        add(sprite);
        return sprite;
    }
    function label(x:Float, y:Float, width:Float, text:String, size:Int, color:Int):FlxText
    {
        var value = new FlxText(x, y, width, text, size);
        value.setFormat(Paths.font(size >= 30 ? 'Inconsolata-Black.ttf' : 'Inconsolata-Bold.ttf'), size, color, LEFT);
        value.antialiasing = ClientPrefs.data.antialiasing;
        value.scrollFactor.set();
        add(value);
        return value;
    }
    static function makeEmblem(size:Int):BitmapData
    {
        var shape = new Shape();
        var graphics = shape.graphics;
        var center = size / 2.0;
        graphics.beginFill(0x123666, 0.38);
        graphics.drawCircle(center, center, size * 0.36);
        graphics.endFill();
        for (radius in [0.35, 0.44])
        {
            graphics.lineStyle(1.5, radius == 0.35 ? 0x246099 : 0x173D65, 0.85);
            graphics.drawCircle(center, center, size * radius);
        }
        // A continuous ribbon with its own silhouette, drawn at source size.
        for (stroke in [0, 1])
        {
            graphics.lineStyle(size * (stroke == 0 ? 0.060 : 0.027), stroke == 0 ? 0x2063C6 : 0x68D7FF,
                1, false, null, CapsStyle.ROUND, JointStyle.ROUND);
            graphics.moveTo(center + size * 0.18, center - size * 0.18);
            graphics.cubicCurveTo(center - size * 0.04, center - size * 0.34, center - size * 0.36,
                center - size * 0.09, center - size * 0.02, center);
            graphics.cubicCurveTo(center + size * 0.32, center + size * 0.09, center + size * 0.04,
                center + size * 0.34, center - size * 0.18, center + size * 0.18);
        }
        var bitmap = new BitmapData(size, size, true, 0);
        bitmap.draw(shape);
        return bitmap;
    }

    public function setProgress(loaded:Int, total:Int):Void
    {
        progressText.text = total > 0 ? Std.int(FlxMath.bound(loaded / total, 0, 1) * 100) + '%' : '';
    }
    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        elapsedTime += elapsed;
        var phase = ClientPrefs.data.flashing ? elapsedTime * 0.28 : 0.65;
        satellite.setPosition(centerX + Math.cos(phase) * radius - 3, centerY + Math.sin(phase) * radius - 3);
        secondSatellite.setPosition(centerX + Math.cos(phase + Math.PI) * radius - 2, centerY + Math.sin(phase + Math.PI) * radius - 2);
    }
}
