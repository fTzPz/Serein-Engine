package backend;

import flixel.FlxSprite;
import openfl.display.BitmapData;
import openfl.display.Shape;

/**
 * Optional 2.5D stage floor. Drawn once on the CPU; no GLSL, mesh renderer or
 * extra native dependency is needed on either Android or Windows.
 *
 * A perspective floor is not a full 3D renderer. The normal stage and its
 * original characters keep their existing camera and animation behavior.
 */
class SereinPerspective3D
{
    // Never decorate an ordinary stage just because a global preference is set.
    public static function shouldCreate(enabled:Bool, authored:Dynamic):Bool
        return enabled && Std.isOfType(authored, Bool) && authored == true;

    public static function createFloor(width:Int, height:Int):FlxSprite
    {
        if (width <= 0 || height <= 0 || width > 8192 || height > 8192)
            throw 'Unsupported perspective floor dimensions.';

        var w:Float = width;
        var h:Float = height;
        var horizon:Float = h * 0.48;
        var originX:Float = w * 0.52;
        var shape = new Shape();
        var graphics = shape.graphics;

        // A dark ground plane with a trapezoidal, receding upper edge.
        graphics.beginFill(0x160E48, 0.84);
        graphics.moveTo(originX - w * 0.18, horizon);
        graphics.lineTo(originX + w * 0.18, horizon);
        graphics.lineTo(w, h);
        graphics.lineTo(0, h);
        graphics.lineTo(originX - w * 0.18, horizon);
        graphics.endFill();

        // Depth rows are quadratic rather than equally spaced.
        graphics.lineStyle(2, 0x5147DE, 0.83);
        for (row in 1...13)
        {
            var t:Float = row / 13.0;
            var depth:Float = t * t;
            var y:Float = horizon + (h - horizon) * depth;
            var span:Float = w * (0.18 + 0.72 * depth);
            graphics.moveTo(originX - span, y);
            graphics.lineTo(originX + span, y);
        }

        // Every longitudinal line converges on the same vanishing area.
        graphics.lineStyle(2, 0x5654EF, 0.88);
        for (column in 0...25)
        {
            var offset:Float = (column - 12) / 12.0;
            graphics.moveTo(originX + offset * w * 0.18, horizon);
            graphics.lineTo(originX + offset * w * 0.90, h);
        }

        // Pixel-art projects generally want sharp, unfiltered edges.
        var pixels = new BitmapData(width, height, true, 0x00000000);
        pixels.draw(shape);
        var floor = new FlxSprite(0, 0);
        floor.loadGraphic(pixels);
        floor.antialiasing = false;
        floor.scrollFactor.set(0, 0);
        floor.active = false;
        return floor;
    }
}
