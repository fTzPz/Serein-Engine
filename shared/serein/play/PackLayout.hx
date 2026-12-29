package serein.play;

import haxe.io.Path;
import sys.FileSystem;
using StringTools;

/** Resolve only local data and visual files in the chosen native pack. */
class PackLayout {
    static inline var PREFIX = 'serein-native/';
    static function valid(value:String):Bool {
        if (value == null || value.length == 0 || value.contains(':') || value.contains('\\')) return false;
        for (part in value.split('/'))
            if (part == '' || part == '.' || part == '..' || part.indexOf('\x00') >= 0) return false;
        return true;
    }

    static function file(path:String):Bool return FileSystem.exists(path) && !FileSystem.isDirectory(path);

    public static function definition(root:String, kind:String, id:String):String {
        if ((kind != 'stages' && kind != 'characters') || !valid(id) || id.contains('/')) return null;
        for (base in ['data','gameplay']) {
            var path = Path.join([root,base,kind,id]);
            for (fileName in [path+'.json',Path.join([path,id+'.json'])])
                if (file(fileName)) return fileName;
        }
        return null;
    }

    static function prefix(owner:String):String return PREFIX + haxe.crypto.Sha256.encode(owner) + '/';

    /** Return the original key when this is a flat Psych-style images folder. */
    public static function art(root:String,owner:String,kind:String,id:String,key:String):String {
        if (!valid(key) || !valid(id) || id.contains('/') || (kind != 'characters' && kind != 'stages')) return key;
        var local = key.startsWith('gameplay/') ? key.substr(9) : key;
        var base = kind+'/'+id+'/';
        var tail = local.startsWith(kind+'/') ? local.substr(kind.length+1) : local;
        for (candidate in [base+local, base+tail, local, kind+'/'+local]) {
            if (!(candidate.startsWith('characters/') || candidate.startsWith('stages/')) || !valid(candidate)) continue;
            var raw = Path.join([root,'gameplay',candidate]);
            if (file(raw+'.png') || file(raw+'/Animation.json')) return prefix(owner)+candidate;
        }
        return key;
    }

    /** Keep UI filenames within the pack, even if two mods use the same album ID. */
    public static function menuImage(owner:String,section:String,id:String):String {
        if (owner == null || owner == '' || !valid(id) || id.contains('/') || !~/^[a-zA-Z0-9_-]+$/.match(id)) return null;
        if (section != 'story-mode/levels' && section != 'freeplay/albums') return null;
        return prefix(owner)+'ui/'+section+'/'+id;
    }

    public static function scoped(path:String):Bool return path != null && path.startsWith('images/'+PREFIX);

    /** A key from an earlier mod cannot resolve against a different owner. */
    public static function resolve(root:String,owner:String,path:String):String {
        if (owner == null || owner == '' || !scoped(path)) return null;
        var start = 'images/'+prefix(owner);
        if (!path.startsWith(start)) return null;
        var key = path.substr(start.length);
        if (~/^ui\/(story-mode\/levels|freeplay\/albums)\/[a-zA-Z0-9_-]+\.png$/.match(key))
            return Path.join([root,key]);
        if (!valid(key) || (!key.startsWith('characters/') && !key.startsWith('stages/'))) return null;
        if (!['png','json','xml','txt'].contains(Path.extension(key).toLowerCase())) return null;
        return Path.join([root,'gameplay',key]);
    }
}
