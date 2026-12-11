package mobile;

import serein.ui.MobileControlsMenu as Menu;
import serein.ui.MobileLayout as Layout;

class TouchLabGeometryTest
{
    static function check(condition:Bool, message:String):Void
    {
        if (!condition) throw message;
    }

    static function main():Void
    {
        for (size in [{w: 960, h: 540}, {w: 1280, h: 720}, {w: 1321, h: 741}, {w: 1600, h: 720}])
        {
            var entrance = Menu.testButton(size.w, size.h);
            check(Menu.ownsPoint(size.w, size.h, entrance.x + entrance.width / 2, entrance.y + entrance.height / 2),
                'test launcher belongs to settings');
            var exit = Menu.testExit(size.w, size.h);
            check(!Menu.canTestAt(size.w, size.h, exit.x + exit.width / 2, exit.y + exit.height / 2),
                'back button must not play a lane');
            check(Menu.canTestAt(size.w, size.h, exit.x + exit.width, exit.y + exit.height / 2),
                'the lane resumes at the edge of the back button');

            for (extras in 0...3) for (bottom in [true, false])
            {
                var lanes = Layout.lanes(size.w, size.h, extras, bottom);
                var right:Float = 0;
                for (lane in lanes)
                {
                    check(lane.x == right, 'four-lane touch zones have no gaps');
                    right += lane.width;
                    var y = lane.y + lane.height / 2;
                    check(Menu.canTestAt(size.w, size.h, lane.x + lane.width / 2, y),
                        'all lane centers accept input at gameplay scale');
                    var arrow = Layout.arrow(lane, size.h);
                    check(Layout.contains(lane, arrow.x, arrow.y)
                        && arrow.x + arrow.width <= lane.x + lane.width,
                        'separate arrows fit inside their lanes');
                }
                check(right == size.w, 'lanes fill the width including odd viewports');
                if (extras == 0)
                    check(lanes[0].y == 0 && lanes[0].height == size.h, 'none leaves the full height active');
                else
                {
                    for (index in 0...extras)
                    {
                        var zone = Layout.extra(size.w, size.h, extras, index, bottom);
                        check(bottom ? lanes[0].height == zone.y : zone.y + zone.height == lanes[0].y,
                            'extra action band meets the lanes without overlap');
                        check(Menu.canTestAt(size.w, size.h, zone.x + zone.width / 2, zone.y + zone.height / 2),
                            'extra actions remain testable');
                    }
                }
            }
        }
        Sys.println('Touch Lab full-screen geometry and test controls passed.');
    }
}
