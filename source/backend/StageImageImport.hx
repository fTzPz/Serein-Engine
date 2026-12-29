package backend;

import backend.EditorFilePicker.EditorPickedFile;
import haxe.io.Path;
import openfl.utils.AssetType;
import sys.FileSystem;
import sys.io.File;
using StringTools;

/** Import a pair under a fresh key. Neither an existing texture nor its atlas is overwritten. */
class StageImageImport {
    public static function checkImage(png:EditorPickedFile):Void {
        var bytes = png == null ? null : png.bytes;
        if (bytes == null || bytes.length < 33 || bytes.sub(0,8).toHex() != '89504e470d0a1a0a'
            || bytes.sub(8,4).toHex() != '0000000d' || bytes.getString(12,4) != 'IHDR') throw 'Select a PNG image first.';
        var width = 0, height = 0;
        for (i in 0...4) {
            width = (width << 8) | bytes.get(16+i);
            height = (height << 8) | bytes.get(20+i);
        }
        if (width <= 0 || height <= 0 || width > 8192 || height > 8192 || width*height > 16777216)
            throw 'Invalid or oversized texture. Split large atlases into smaller sheets.';
    }

    /** Reuse a project PNG only if it resolves to exactly the selected local file. */
    public static function installed(png:EditorPickedFile):String {
        var path = FileSystem.fullPath(png.path).replace('\\','/');
        var i = path.lastIndexOf('/images/');
        if (i < 0 || !path.toLowerCase().endsWith('.png')) return null;
        var key = Path.withoutExtension(path.substr(i+8));
        var actual = Paths.getPath('images/'+key+'.png',IMAGE);
        if (!FileSystem.exists(actual)) return null;
        return FileSystem.fullPath(actual).replace('\\','/') == path ? key : null;
    }

    /** Validate the exact sidecar selected by Paths.getAtlas, including installed overrides. */
    public static function installedAtlas(png:EditorPickedFile, key:String):Bool {
        for (ext in ['xml','json','txt']) {
            var file = Paths.getPath('images/'+key+'.'+ext,TEXT);
            if (!AssetLoader.exists(file,TEXT)) continue;
            if (FileSystem.exists(file) && FileSystem.stat(file).size > 16*1024*1024)
                throw 'Atlas exceeds 16 MiB.';
            var text = AssetLoader.loadText(file);
            if (text == null || text.length > 16*1024*1024) throw 'Unreadable or oversized atlas.';
            checkAtlas(png, ext, Paths.stripBOM(text).trim());
            return true;
        }
        return false;
    }

    public static function sibling(png:EditorPickedFile):EditorPickedFile {
        #if desktop
        for (ext in ['xml','json','txt']) {
            var path = Path.withoutExtension(png.path)+'.'+ext;
            if (!FileSystem.exists(path) || FileSystem.isDirectory(path)) continue;
            if (FileSystem.stat(path).size > 16*1024*1024) throw 'Atlas exceeds 16 MiB.';
            return {name:Path.withoutDirectory(path),path:path,bytes:File.getBytes(path)};
        }
        #end
        return null;
    }

    /** Validate the physical crop. Trimmed logical frame sizes may exceed the PNG. */
    static function checkAtlas(png:EditorPickedFile, ext:String, text:String):Void {
        var width = (png.bytes.get(18) << 8) | png.bytes.get(19);
        var height = (png.bytes.get(22) << 8) | png.bytes.get(23);
        var names = new Map<String,Bool>();
        var count = 0;
        function integer(value:Dynamic):Int {
            var raw = Std.string(value).trim();
            if (!~/^[0-9]{1,8}$/.match(raw)) throw 'Expected a non-negative integer frame coordinate.';
            return Std.parseInt(raw);
        }
        function frame(name:String, x:Dynamic, y:Dynamic, w:Dynamic, h:Dynamic):Void {
            if (name == null || name.trim() == '' || names.exists(name)) throw 'Empty or duplicate atlas frame: ' + name;
            if (++count > 100000) throw 'Too many atlas frames.';
            names.set(name,true);
            var left = integer(x), top = integer(y), sw = integer(w), sh = integer(h);
            if (sw < 1 || sh < 1 || left + sw > width || top + sh > height)
                throw 'Frame ' + name + ' lies outside the selected PNG.';
        }
        switch (ext) {
            case 'xml':
                var root = Xml.parse(text).firstElement();
                if (root == null || root.nodeName != 'TextureAtlas') throw 'Expected a Sparrow TextureAtlas.';
                for (node in root.elementsNamed('SubTexture'))
                    frame(node.get('name'),node.get('x'),node.get('y'),node.get('width'),node.get('height'));
            case 'json':
                var data:Dynamic = haxe.Json.parse(text);
                var frames:Dynamic = data == null ? null : data.frames;
                if (frames == null) throw 'Missing atlas frames.';
                function entry(name:String, item:Dynamic):Void {
                    var rect:Dynamic = item == null ? null : item.frame;
                    if (rect == null) throw 'Missing frame rectangle for ' + name;
                    frame(name,rect.x,rect.y,rect.w,rect.h);
                }
                if (Std.isOfType(frames,Array)) {
                    for (item in (cast frames:Array<Dynamic>)) entry(item == null ? null : item.filename,item);
                } else {
                    for (name in Reflect.fields(frames)) entry(name,Reflect.field(frames,name));
                }
            case 'txt':
                for (line in text.split('\n')) {
                    if (line.trim() == '' || line.trim().startsWith('#')) continue;
                    var split = line.lastIndexOf('=');
                    var parts = ~/\s+/g.split(line.substr(split+1).trim());
                    if (split <= 0 || parts.length != 4) throw 'Expected SpriteSheet Packer data.';
                    frame(line.substr(0,split).trim(),parts[0],parts[1],parts[2],parts[3]);
                }
            default: throw 'Unsupported atlas.';
        }
        if (count == 0) throw 'The atlas contains no frames.';
    }

    public static function copy(png:EditorPickedFile, atlas:EditorPickedFile, apply:String->Void):Void {
        #if MODS_ALLOWED
        checkImage(png);
        var ext = '';
        if (atlas != null) {
            ext = Path.extension(atlas.name).toLowerCase();
            if (!['xml','json','txt'].contains(ext) || atlas.bytes == null || atlas.bytes.length == 0)
                throw 'Select a matching XML, JSON or TXT atlas.';
            if (atlas.bytes.length > 16*1024*1024) throw 'Atlas exceeds 16 MiB.';
            checkAtlas(png, ext, Paths.stripBOM(atlas.bytes.toString()).trim());
        }
        // A valid IHDR alone does not guarantee a decodable image. Reject before creating files.
        var decoded = openfl.display.BitmapData.fromBytes(openfl.utils.ByteArray.fromBytes(png.bytes));
        if (decoded == null) throw 'Cannot decode PNG.';
        var matches = decoded.width == ((png.bytes.get(18) << 8) | png.bytes.get(19))
            && decoded.height == ((png.bytes.get(22) << 8) | png.bytes.get(23));
        decoded.dispose();
        if (!matches) throw 'Decoded image dimensions differ from the PNG header.';
        var base = ~/[^a-zA-Z0-9_-]+/g.replace(Path.withoutExtension(Path.withoutDirectory(png.name)), '_').substr(0,80);
        if (base == '') base = 'layer';
        var mod = Mods.currentModDirectory;
        if (mod != null && (mod == '.' || mod == '..' || mod.contains('/') || mod.contains('\\') || mod.contains(':')))
            throw 'Invalid mod folder.';
        var root = Path.join([Paths.getModDirectory(mod),'images']);
        var key = '', prefix = '';
        for (i in 0...10000) {
            key = 'serein-imports/' + base + (i == 0 ? '' : '-' + i);
            prefix = Path.join([root,key]);
            var busy = false;
            for (ending in ['png','xml','json','txt']) {
                var file = 'images/'+key+'.'+ending;
                if (FileSystem.exists(prefix+'.'+ending) || Paths.fileExists(file, ending=='png' ? IMAGE : TEXT)) {
                    busy = true;
                    break;
                }
            }
            if (!busy) break;
            prefix = '';
        }
        if (prefix == '') throw 'No free texture name.';
        FileSystem.createDirectory(Path.directory(prefix));
        var added:Array<String> = [];
        function write(path:String, item:EditorPickedFile):Void {
            if (FileSystem.exists(path)) throw 'The target now exists. Try again.';
            added.push(path);
            File.saveBytes(path,item.bytes);
        }
        try {
            write(prefix+'.png',png);
            if (atlas != null) write(prefix+'.'+ext,atlas);
            Paths.retryImage(key);
            apply(key);
        } catch (error:Dynamic) {
            for (file in added) try FileSystem.deleteFile(file) catch (_:Dynamic) {}
            throw error;
        }
        #else
        throw 'Import requires mod support.';
        #end
    }
}
