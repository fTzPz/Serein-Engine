package backend.serein3d;

import backend.Paths;
import openfl.utils.Assets;
import openfl.utils.AssetType;
#if sys
import sys.FileSystem;
#if MODS_ALLOWED
import backend.AssetFile;
import backend.Mods;
#end
#end

/** Stable model choices. Saved paths always use the normal mod/asset resolver. */
class SceneModelCatalog
{
    static final modelPrefix:String = 'models3d/';
    static final extensions:Array<String> = ['obj', 'awd', 'dae', 'md2', 'md5mesh', '3ds', 'ac', 'dxf'];
    static final bundledModels:Array<String> = [
        'models3d/serein-pyramid.obj', 'models3d/serein-cube.obj', 'models3d/serein-crystal.obj',
        'models3d/serein-bloom.md5mesh'
    ];
    static inline var maxScanDepth:Int = 12;
    static inline var maxScanEntries:Int = 8192;
    static inline var maxScanDirectories:Int = 512;

    /** The empty ID means "Scene default"; labels are never saved as paths. */
    public static function choices():Array<String>
    {
        var candidates:Map<String, Bool> = new Map();
        function add(value:String):Void
        {
            var path = modelPath(value);
            if (path != '') candidates.set(path, true);
        }
        // Keep shipped models discoverable even if a large mod exhausts the scan budget.
        for (path in bundledModels) add(path);

        var prefixes = assetPrefixes();
        try
        {
            // Packaged Android assets need not exist in the native filesystem.
            for (asset in Assets.list())
            {
                var path = StringTools.replace(asset, '\\', '/');
                var library = path.indexOf(':');
                if (library >= 0) path = path.substr(library + 1);
                for (prefix in prefixes)
                    if (StringTools.startsWith(path, prefix)) add(modelPrefix + path.substr(prefix.length));
            }
        }
        catch (_:Dynamic) {}

        #if sys
        var roots:Array<String> = [];
        try roots.push(Paths.getPath('models3d', BINARY)) catch (_:Dynamic) {}
        #if MODS_ALLOWED
        function addModRoot(root:String):Void
        {
            try
            {
                var directory = AssetFile.find(root, 'models3d');
                if (directory != null) roots.push(directory);
            }
            catch (_:Dynamic) {}
        }
        if (Mods.currentModDirectory != null && Mods.currentModDirectory != '')
            addModRoot(Paths.mods(Mods.currentModDirectory));
        for (mod in Mods.getGlobalMods()) addModRoot(Paths.mods(mod));
        addModRoot(Paths.mods());
        #end
        for (prefix in prefixes) roots.push(prefix.substr(0, prefix.length - 1));
        var visited:Map<String, Bool> = new Map();
        var budget = {entries:maxScanEntries, directories:maxScanDirectories};
        for (root in roots) scanDirectory(root, add, visited, budget);
        #end

        var result:Array<String> = [];
        for (candidate in candidates.keys())
            if (normalizeSelection(candidate) != '') result.push(candidate);
        result.sort(comparePaths);
        result.unshift('');
        return result;
    }

    public static function label(path:String):String
    {
        return switch (path)
        {
            case null, '': 'Scene default';
            case 'models3d/serein-pyramid.obj': 'Serein Pyramid';
            case 'models3d/serein-cube.obj': 'Serein Cube';
            case 'models3d/serein-crystal.obj': 'Serein Crystal';
            case 'models3d/serein-bloom.md5mesh': 'Serein Bloom';
            default: StringTools.startsWith(path, modelPrefix) ? path.substr(modelPrefix.length) : path;
        };
    }

    /** A removed file, unsupported format or invalid saved value safely restores the scene default. */
    public static function normalizeSelection(value:Dynamic):String
    {
        var relative = modelPath(value);
        if (relative == '') return '';
        try
        {
            var path = Paths.getPath(relative, BINARY);
            #if sys
            try
            {
                if (FileSystem.exists(path) && !FileSystem.isDirectory(path)) return relative;
            }
            catch (_:Dynamic) {}
            #end
            if (Assets.exists(path, BINARY)) return relative;
        }
        catch (_:Dynamic) {}
        return '';
    }

    public static function selectedPath(value:Dynamic):Null<String>
    {
        var path = normalizeSelection(value);
        return path == '' ? null : path;
    }

    /** Apply to freshly parsed scene data; opt-out objects and authored fallbacks stay intact. */
    public static function applySelection(definition:Dynamic, selected:Dynamic):Dynamic
    {
        var path = selectedPath(selected);
        if (path == null || definition == null || !Std.isOfType(definition.objects, Array)) return definition;
        var metadata = modelMetadata(path);
        for (node in cast(definition.objects, Array<Dynamic>))
            if (node != null && node.type == 'model' && node.useSelectedModel == true)
            {
                node.path = path;
                if (metadata != null)
                {
                    node.animations = haxe.Json.parse(haxe.Json.stringify(metadata.animations));
                    node.animation = metadata.animation;
                    // The selected rig and its own clips are now resolved as a
                    // pair. Further replacement must not retain these clips.
                    if (node.animations.length > 0) node.useSelectedModel = false;
                }
            }
        return definition;
    }

    /** Optional <model-path>.json carries only animations/initial animation.
     * Resolve it like the model, then validate before allocating GPU resources. */
    public static function modelMetadata(path:String):Dynamic
    {
        path = modelPath(path);
        if (path == '') throw 'Invalid 3D model metadata path';
        var resolved = Paths.getPath(path + '.json', TEXT);
        var text:String = null;
        #if sys
        if (FileSystem.exists(resolved) && !FileSystem.isDirectory(resolved))
        {
            if (FileSystem.stat(resolved).size > 1048576) throw '3D model metadata is too large';
            text = sys.io.File.getContent(resolved);
        }
        #end
        if (text == null && Assets.exists(resolved, TEXT)) text = Assets.getText(resolved);
        if (text == null) return null;
        if (text.length > 1048576) throw '3D model metadata is too large';
        var value:Dynamic = haxe.Json.parse(text);
        if (value == null || !Reflect.isObject(value) || Std.isOfType(value, Array))
            throw '3D model metadata must be an object';
        var result = SceneDefinition.object({id:'selectedModel', type:'model', path:path,
            animations:value.animations, animation:value.animation});
        if (result.animation != null && result.animations.length > 0)
        {
            var found = false;
            for (clip in cast(result.animations, Array<Dynamic>)) if (clip.name == result.animation) found = true;
            if (!found) throw '3D model metadata selects an unknown animation: ' + result.animation;
        }
        return {animations:result.animations, animation:result.animation};
    }

    static function modelPath(value:Dynamic):String
    {
        if (!Std.isOfType(value, String) || value == '') return '';
        try
        {
            var path = SceneDefinition.relativePath(value);
            if (!StringTools.startsWith(path, modelPrefix)) return '';
            // Control characters can otherwise break a menu label despite being legal in a filename.
            if (~/[\x00-\x1f\x7f]/.match(path)) return '';
            var dot = path.lastIndexOf('.');
            if (dot < modelPrefix.length || extensions.indexOf(path.substr(dot + 1).toLowerCase()) < 0) return '';
            return path;
        }
        catch (_:Dynamic) return '';
    }

    static function assetPrefixes():Array<String>
    {
        var prefixes = [Paths.getSharedPath(modelPrefix)];
        if (Paths.currentLevel != null && Paths.currentLevel != '' && Paths.currentLevel != 'shared')
            prefixes.unshift(Paths.getFolderPath(modelPrefix, Paths.currentLevel));
        return prefixes;
    }

    static function comparePaths(a:String, b:String):Int
    {
        var comparison = Reflect.compare(a.toLowerCase(), b.toLowerCase());
        return comparison == 0 ? Reflect.compare(a, b) : comparison;
    }

    #if sys
    static function canonical(path:String):String
    {
        var result = StringTools.replace(FileSystem.fullPath(path), '\\', '/');
        #if windows
        result = result.toLowerCase();
        #end
        while (result.length > 1 && StringTools.endsWith(result, '/')) result = result.substr(0, result.length - 1);
        return result;
    }

    static function scanDirectory(root:String, add:String->Void, visited:Map<String, Bool>,
        budget:{entries:Int, directories:Int}):Void
    {
        if (root == null || budget.entries <= 0 || budget.directories <= 0) return;
        var rootPath:String;
        try
        {
            if (!FileSystem.exists(root) || !FileSystem.isDirectory(root)) return;
            rootPath = canonical(root);
        }
        catch (_:Dynamic) return;
        var rootPrefix = StringTools.endsWith(rootPath, '/') ? rootPath : rootPath + '/';
        var pending = [{path:root, relative:modelPrefix, depth:0}];
        var cursor = 0;
        while (cursor < pending.length && budget.entries > 0 && budget.directories > 0)
        {
            var directory = pending[cursor++];
            try
            {
                var resolved = canonical(directory.path);
                // Do not follow directory links out of this model root or revisit a symlink loop.
                if ((resolved != rootPath && !StringTools.startsWith(resolved, rootPrefix)) || visited.exists(resolved)) continue;
                visited.set(resolved, true);
                budget.directories--;
                var names = FileSystem.readDirectory(directory.path);
                names.sort(comparePaths);
                for (name in names)
                {
                    if (budget.entries-- <= 0) return;
                    if (name == '' || name == '.' || name == '..' || name.indexOf('/') >= 0 || name.indexOf('\\') >= 0) continue;
                    var path = directory.path + '/' + name;
                    try
                    {
                        if (FileSystem.isDirectory(path))
                        {
                            if (directory.depth < maxScanDepth)
                                pending.push({path:path, relative:directory.relative + name + '/', depth:directory.depth + 1});
                        }
                        else add(directory.relative + name);
                    }
                    catch (_:Dynamic) {}
                }
            }
            catch (_:Dynamic) {}
        }
    }
    #end
}
