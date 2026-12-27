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
        var bytes = png.bytes;
        if (bytes == null || bytes.length < 33 || bytes.sub(0,8).toHex() != '89504e470d0a1a0a'
            || bytes.getString(12,4) != 'IHDR') throw 'Select a PNG image first.';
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

    public static function copy(png:EditorPickedFile, atlas:EditorPickedFile, apply:String->Void):Void {
        #if MODS_ALLOWED
        checkImage(png);
        var ext = '';
        if (atlas != null) {
            ext = Path.extension(atlas.name).toLowerCase();
            if (!['xml','json','txt'].contains(ext) || atlas.bytes == null || atlas.bytes.length == 0)
                throw 'Select a matching XML, JSON or TXT atlas.';
            var text = Paths.stripBOM(atlas.bytes.toString()).trim();
            if (ext == 'xml' && Xml.parse(text).firstElement().nodeName != 'TextureAtlas') throw 'Expected a Sparrow TextureAtlas.';
            if (ext == 'json' && Reflect.field(haxe.Json.parse(text),'frames') == null) throw 'Missing atlas frames.';
            if (ext == 'txt' && !text.contains('=')) throw 'Expected SpriteSheet Packer data.';
        }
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
