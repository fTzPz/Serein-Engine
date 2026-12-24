package serein.ui;

typedef TouchRect = {x:Float, y:Float, width:Float, height:Float};

/** Geometry shared by gameplay and menu input; all bounds use logical pixels. */
class MobileLayout
{
    public static function contains(r:TouchRect, x:Float, y:Float):Bool
        return x >= r.x && x < r.x + r.width && y >= r.y && y < r.y + r.height;

    public static function extraBand(height:Int):Int return Std.int(Math.max(0, height) * 0.22);

    public static function lanes(width:Int, height:Int, extras:Int, bottom:Bool):Array<TouchRect>
    {
        var band = extras > 0 ? extraBand(height) : 0;
        var top = extras > 0 && !bottom ? band : 0;
        return [for (i in 0...4) {
            x:Math.floor(i * width / 4), y:top * 1.0,
            width:Math.floor((i + 1) * width / 4) - Math.floor(i * width / 4),
            height:(height - band) * 1.0
        }];
    }

    public static function extra(width:Int, height:Int, extras:Int, index:Int, bottom:Bool):TouchRect
    {
        var band = extraBand(height);
        if (extras <= 0 || index < 0 || index >= extras) return {x:0,y:0,width:0,height:0};
        var left = Math.floor(index * width / extras);
        var right = Math.floor((index + 1) * width / extras);
        return {x:left, y:bottom ? height - band : 0, width:right - left, height:band};
    }

    public static function arrow(lane:TouchRect, screenHeight:Float):TouchRect
    {
        var size = Math.max(1,Math.min(lane.width-16,Math.min(screenHeight*0.23,lane.height-24)));
        return {x:lane.x+(lane.width-size)/2,y:lane.y+lane.height-size-12,width:size,height:size};
    }

    public static function freeplay(width:Float, height:Float):Array<Dynamic>
    {
        var margin = 12.0;
        var size = Math.min(88, Math.min(width / 10, height / 8));
        var buttonWidth = Math.min(320,(width - margin * 4) / 3);
        var buttonHeight = buttonWidth*92/320;
        var rowX = (width-buttonWidth*3-margin*2)/2;
        var rowY = height - 32 - buttonHeight;
        var buttons:Array<Dynamic> = [
            {field:'buttonLeft', x:margin, y:rowY-size-12, width:size, height:size},
            {field:'buttonRight', x:margin+size+12, y:rowY-size-12, width:size, height:size},
            {field:'buttonUp', x:margin, y:rowY-size*3-36, width:size, height:size},
            {field:'buttonDown', x:margin, y:rowY-size*2-24, width:size, height:size},
            {field:'buttonB', x:width-size*2-24, y:16.0, width:size, height:size},
            {field:'buttonA', x:width-size-12, y:16.0, width:size, height:size}
        ];
        for (index => action in ['buttonX','buttonC','buttonY'])
            buttons.push({field:action, x:rowX+index*(buttonWidth+margin), y:rowY,
                width:buttonWidth, height:buttonHeight});
        return buttons;
    }
}
