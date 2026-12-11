package serein.ui;

import serein.ui.MobileLayout.TouchRect;

/** Logical-pixel layout shared by the native settings screen and its input. */
class MobileControlsMenu
{
    public static inline var VISIBLE_ROWS:Int = 7;

    public static function rows(customColors:Bool, image:Bool):Array<String>
    {
        var result = ['mode', 'style', 'opacity', 'invisible', 'extras', 'extraPosition', 'colors'];
        if (customColors) for (key in ['rgbLane', 'red', 'green', 'blue']) result.push(key);
        result.push('import');
        if (image) for (key in ['imageFit', 'imageTint']) result.push(key);
        return result;
    }

    public static function rect(width:Float, height:Float, x:Float, y:Float, w:Float, h:Float):TouchRect
        return {x:x * width / 1280, y:y * height / 720,
            width:w * width / 1280, height:h * height / 720};

    public static function settings(width:Float, height:Float):TouchRect
        return rect(width, height, 32, 118, 656, 414);

    public static function details(width:Float, height:Float):TouchRect
        return rect(width, height, 712, 118, 536, 414);

    public static function row(width:Float, height:Float, index:Int):TouchRect
        return rect(width, height, 48, 170 + index * 48, 624, 44);

    public static function testButton(width:Float, height:Float):TouchRect
        return rect(width, height, 284, 576, 712, 84);

    public static function testExit(width:Float, height:Float):TouchRect
        return rect(width, height, 502, 16, 276, 64);

    public static function canTestAt(width:Float, height:Float, x:Float, y:Float):Bool
        return !MobileLayout.contains(testExit(width, height), x, y);

    public static function commands(width:Float, height:Float):Array<TouchRect>
        return [for (r in [[116, 550, 68, 64], [40, 620, 68, 64],
            [116, 620, 68, 64], [192, 620, 68, 64],
            [1032, 610, 96, 74], [1144, 610, 104, 74]])
            rect(width, height, r[0], r[1], r[2], r[3])];

    public static function ownsPoint(width:Float, height:Float, x:Float, y:Float):Bool
    {
        if (MobileLayout.contains(settings(width, height), x, y)
            || MobileLayout.contains(details(width, height), x, y)
            || MobileLayout.contains(rect(width, height, 0, 0, 1280, 108), x, y)
            || MobileLayout.contains(testButton(width, height), x, y)) return true;
        for (button in commands(width, height))
            if (MobileLayout.contains(button, x, y)) return true;
        return false;
    }

    public static function rowAt(width:Float, height:Float, x:Float, y:Float):Int
    {
        for (i in 0...VISIBLE_ROWS)
            if (MobileLayout.contains(row(width, height, i), x, y)) return i;
        return -1;
    }

    public static function opacity(value:Float, direction:Int):Float
        return Math.max(0, Math.min(1, Math.round((value + direction * 0.05) * 100) / 100));

    public static function setChannel(color:Int, channel:Int, direction:Int):Int
    {
        var shift = (2 - channel) * 8;
        var value = Math.round(Math.max(0, Math.min(255, ((color >> shift) & 255) + direction)));
        return (color & ~(255 << shift)) | (value << shift) | 0xFF000000;
    }
}
