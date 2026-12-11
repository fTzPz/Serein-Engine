package serein.converter;

using StringTools;

/** Compatibility for older two-field charts using the current timing code. */
class LegacyChartEvent {
    public static function focus(actor:String, positions:String):Dynamic {
        var fields = split(positions, 4);
        if (fields == null) return null;
        var role = switch (actor == null ? '' : actor.trim().toLowerCase()) {
            case '0', 'bf', 'boyfriend': 0;
            case '1', 'dad', 'opponent': 1;
            case '2', 'gf', 'girlfriend': 2;
            default: -1;
        };
        return VSliceEventPayload.focus({char: role, x: fields[0], y: fields[1], duration: fields[2], ease: easing(fields[3])});
    }

    public static function zoom(values:String, ease:String):Dynamic {
        var fields = split(values, 2);
        if (fields == null) return null;
        return VSliceEventPayload.zoom({duration: Std.parseFloat(fields[0]), zoom: Std.parseFloat(fields[1]), mode: 'stage', ease: easing(ease)});
    }

    public static function scroll(speed:Null<Float>, seconds:Null<Float>):Dynamic {
        return VSliceEventPayload.scroll({scroll: speed ?? 1, duration: Math.max(0, seconds ?? 0), ease: 'quadInOut', absolute: true});
    }

    public static function healthIcon(actor:String, iconId:String):Dynamic {
        if (actor == null || iconId == null) return null;
        var role = actor.trim();
        if (role != '0' && role != '1') return null;
        return VSliceEventPayload.healthIcon({char: Std.parseInt(role), id: iconId.trim()});
    }

    static function split(value:String, count:Int):Null<Array<String>> {
        if (value == null) return null;
        var fields = value.split(',');
        return fields.length == count ? fields : null;
    }

    static function easing(value:String):String {
        var text = value == null ? '' : value.trim();
        return switch (text.toLowerCase()) {
            case 'classic': 'CLASSIC';
            case 'instant': 'INSTANT';
            case '': 'linear';
            default: text;
        };
    }
}
