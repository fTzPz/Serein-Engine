package serein.scripting;

typedef ModFormatResult = {
    var format:String;
    var evidence:Array<String>;
    var candidates:Array<String>;
}

/** Pure classifier. Callers supply relative paths and an optional explicit profile.
 * Never selects an interpreter based on a mod's display name.
 */
class ModFormatDetector {
    public static function detect(paths:Array<String>, ?profile:String):ModFormatResult {
        var evidence:Array<String> = [];
        var candidates:Array<String> = [];
        if (profile != null) {
            var p = StringTools.trim(profile).toLowerCase();
            if (['psych','codename','vslice','serein'].contains(p))
                return {format:p,evidence:['explicit profile'],candidates:[p]};
        }
        if (paths == null) paths = [];
        var vslice = false, codename = false, psych = false;
        for (raw in paths) {
            if (raw == null) continue;
            var path = StringTools.replace(raw, '\\', '/').toLowerCase();
            if (StringTools.startsWith(path,'data/songs/') && path.indexOf('-metadata') >= 0 && StringTools.endsWith(path,'.json')) vslice = true;
            if (StringTools.startsWith(path,'data/levels/') && StringTools.endsWith(path,'.json')) vslice = true;
            if (StringTools.startsWith(path,'data/strumlines/') || StringTools.startsWith(path,'data/stages/') && StringTools.endsWith(path,'.xml')) codename = true;
            if (StringTools.startsWith(path,'custom_notetypes/') || StringTools.startsWith(path,'custom_events/')) psych = true;
        }
        if (vslice) {candidates.push('vslice'); evidence.push('V-Slice data layout');}
        if (codename) {candidates.push('codename'); evidence.push('Codename data layout');}
        if (psych) {candidates.push('psych'); evidence.push('Psych custom content layout');}
        return {format:candidates.length == 1 ? candidates[0] : candidates.length == 0 ? 'unknown' : 'ambiguous',evidence:evidence,candidates:candidates};
    }
}
