package backend.engine;

/** Standalone timing experiment. Drafts never mutate gameplay or player preferences. */
typedef TimingProfile = {
    var schema:Int;
    var name:String;
    var early:Array<Float>;
    var late:Array<Float>;
}

class TimingProfileLab
{
    public static final LABELS:Array<String> = ['Sick', 'Good', 'Bad', 'Shit', 'Miss'];

    public static function baseline():TimingProfile
        return {schema:1, name:'Reference 45/90/135/160', early:[45.,90.,135.,160.], late:[45.,90.,135.,160.]};

    public static function validate(profile:TimingProfile):Void
    {
        if(profile == null || profile.schema != 1) throw 'Unsupported timing draft schema.';
        if(profile.name == null || StringTools.trim(profile.name).length == 0 || profile.name.length > 64)
            throw 'Profile name must contain 1-64 characters.';
        for(windows in [profile.early, profile.late])
        {
            if(windows == null || windows.length != 4) throw 'Four timing windows are required per side.';
            var previous:Float = 0;
            for(window in windows)
            {
                if(!Math.isFinite(window) || window < 1 || window > 500 || window != Math.floor(window) || window <= previous)
                    throw 'Use whole-millisecond windows in strictly increasing order (1-500 ms).';
                previous = window;
            }
        }
    }

    /** Negative = early; positive = late. Return the first matching tier. */
    public static function judge(profile:TimingProfile, offset:Float):Int
    {
        if(!Math.isFinite(offset)) return 4;
        var windows = offset < 0 ? profile.early : profile.late;
        var distance = Math.abs(offset);
        for(i in 0...windows.length) if(distance <= windows[i]) return i;
        return 4;
    }

    /** Deterministic equal input for both profiles; not actual song performance. */
    public static function compare(profile:TimingProfile):Array<Array<Int>>
    {
        validate(profile);
        var reference = baseline();
        var result = [[0,0,0,0,0],[0,0,0,0,0]];
        for(offset in -200...201)
        {
            result[0][judge(reference,offset)]++;
            result[1][judge(profile,offset)]++;
        }
        return result;
    }

    static function windows(value:Dynamic):Array<Float>
    {
        if(!Std.isOfType(value,Array)) throw 'Timing windows must be an array.';
        var raw:Array<Dynamic> = cast value;
        return [for(item in raw) {
            if(!Std.isOfType(item,Int) && !Std.isOfType(item,Float)) throw 'Timing windows must be numbers.';
            var number:Float = item;
            number;
        }];
    }

    public static function read(text:String):TimingProfile
    {
        if(text == null || text.length > 16384) throw 'Invalid or oversized timing draft.';
        var raw:Dynamic = haxe.Json.parse(text);
        if(raw == null || Reflect.field(raw,'schema') != 1 || !Std.isOfType(Reflect.field(raw,'name'),String))
            throw 'Not a supported timing draft.';
        var profile:TimingProfile = {
            schema:1, name:Reflect.field(raw,'name'),
            early:windows(Reflect.field(raw,'early')), late:windows(Reflect.field(raw,'late'))
        };
        validate(profile);
        return profile;
    }

    public static function write(profile:TimingProfile):String
    {
        validate(profile);
        return haxe.Json.stringify(profile,'\t');
    }
}
