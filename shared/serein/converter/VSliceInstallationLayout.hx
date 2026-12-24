package serein.converter;

import haxe.io.Path;
using StringTools;

typedef VSliceInstallationFiles = {
    var root:String;
    var mobile:Bool;
    var paths:Map<String, String>;
}

/** Index local installation data in the same logical layout as a mod folder. */
class VSliceInstallationLayout {
    static final resourceFolders = ['images', 'sounds', 'music', 'fonts', 'videos', 'shaders', 'models3d', 'stages3d'];
    static final storyOrder = ['tutorial', 'week1', 'week2', 'week3', 'week4', 'week5', 'week6', 'week7', 'weekend1', 'sserafim'];

    public static function compareLevels(a:String, b:String):Int {
        var ai = storyOrder.indexOf(Path.withoutExtension(Path.withoutDirectory(a)));
        var bi = storyOrder.indexOf(Path.withoutExtension(Path.withoutDirectory(b)));
        if (ai == -1 && bi == -1) return Reflect.compare(a, b);
        return (ai == -1 ? storyOrder.length : ai) - (bi == -1 ? storyOrder.length : bi);
    }

    public static function index(files:Array<String>):Null<VSliceInstallationFiles> {
        var desktopLevels = ~/^((?:.*\/)?)ui\/story-mode\/levels\/[^\/]+\.json$/;
        var desktopChart = ~/^((?:.*\/)?)gameplay\/songs\/([^\/]+)\/([^\/]+)-chart(?:-[^\/]+)?\.json$/;
        var mobileLevels = ~/^((?:.*\/)?)data\/levels\/[^\/]+\.json$/;
        var mobileChart = ~/^((?:.*\/)?)data\/songs\/([^\/]+)\/([^\/]+)-chart(?:-[^\/]+)?\.json$/;
        var mobileLibrary = ~/^((?:.*\/)?)shared\/images\/.*$/;
        var mobileEvidence = new Map<String, Bool>();
        var desktopRoots = new Map<String, Bool>();
        var mobileRoots = new Map<String, Bool>();
        for (path in files) {
            if (desktopLevels.match(path)) desktopRoots.set(desktopLevels.matched(1), true);
            if (mobileLevels.match(path)) mobileRoots.set(mobileLevels.matched(1), true);
            if (mobileLibrary.match(path)) mobileEvidence.set(mobileLibrary.matched(1), true);
        }

        var layout = new Map<String, Bool>();
        for (path in files) {
            if (desktopChart.match(path) && desktopChart.matched(2) == desktopChart.matched(3) && desktopRoots.exists(desktopChart.matched(1)))
                layout.set(desktopChart.matched(1), false);
            if (mobileChart.match(path) && mobileChart.matched(2) == mobileChart.matched(3)) {
                var root = mobileChart.matched(1);
                if (mobileRoots.exists(root) && (root.endsWith('assets/assets/') || mobileEvidence.exists(root))) {
                    if (layout.exists(root) && layout.get(root) == false) throw 'Both installation layouts use the same root. Select one asset tree.';
                    layout.set(root, true);
                }
            }
        }
        var matches = [for (root in layout.keys()) root];
        if (matches.length == 0) return null;
        if (matches.length != 1) throw 'Several V-Slice installations found. Choose one asset tree.';
        var root = matches[0];
        var mobile = layout.get(root);
        var indexed = new Map<String, String>();
        var sourcePaths = [for (path in files) path => true];
        for (path in files) {
            if (!path.startsWith(root)) continue;
            var asset = path.substr(root.length);
            var name = mobile ? mobilePath(asset) : desktopPath(asset, sourcePaths.exists(root + Path.withoutExtension(asset) + '.png'));
            if (name == null) continue;
            if (indexed.exists(name)) throw 'Ambiguous installation asset: ' + name;
            indexed.set(name, path);
        }
        return {root: root, mobile: mobile, paths: indexed};
    }

    static function mobilePath(asset:String):Null<String> {
        var parts = asset.split('/');
        if (Path.extension(asset).toLowerCase() == 'astc') return 'compressed-textures/' + asset;
        if (asset.startsWith('videos/videos/')) return asset.substr(7);
        if (parts[0] == 'data' || parts[0] == 'songs' || parts[0] == 'scripts' || resourceFolders.contains(parts[0])) return asset;
        if (parts.length > 2 && resourceFolders.contains(parts[1])) return parts.slice(1).join('/');
        return null;
    }

    static function desktopPath(asset:String, hasBitmap:Bool):Null<String> {
        if (asset.startsWith('videos/') || asset.startsWith('stages3d/') || asset.startsWith('models3d/')) return asset;
        if (asset.startsWith('gameplay/shaders/')) return asset.substr('gameplay/'.length);
        if (asset.startsWith('ui/shaders/')) return 'shaders/ui/' + asset.substr('ui/shaders/'.length);
        if (asset == 'ui/story-mode/levelOrder.txt') return 'data/levelOrder.txt';
        // Preserve original HXC sources separately from executable Psych/Codename scripts.
        // Importing an installation must not implicitly execute unadapted V-Slice code.
        if (Path.extension(asset).toLowerCase() == 'hxc') return 'installation/vslice-scripts/' + asset;
        if (!asset.startsWith('gameplay/') && !asset.startsWith('ui/story-mode/')) return null;
        var parts = asset.split('/');
        var name = parts[parts.length - 1];
        var extension = Path.extension(name).toLowerCase();
        if (parts[0] == 'gameplay' && parts.length == 4) {
            var id = parts[2];
            switch (parts[1]) {
                case 'songs':
                    if (extension == 'json' && (name.startsWith(id + '-chart') || name.startsWith(id + '-metadata') || name.startsWith(id + '-intro') || name.startsWith(id + '-ending')))
                        return 'data/songs/' + id + '/' + name;
                    if (extension == 'ogg') return 'songs/' + id + '/' + name;
                case 'characters', 'stages':
                    if (name == id + '.json') return 'data/' + parts[1] + '/' + name;
            }
        }
        if (asset.startsWith('ui/story-mode/levels/') && parts.length == 4 && extension == 'json') return 'data/levels/' + name;
        var folder = switch (extension) {
            case 'png', 'xml', 'jpg', 'jpeg', 'webp': 'images';
            case 'txt' if (hasBitmap): 'images';
            case 'json' if (name == 'Animation.json' || name.startsWith('spritemap')): 'images';
            case 'ogg', 'wav': 'sounds';
            case 'mp4', 'webm', 'mkv': 'videos';
            default: 'installation';
        };
        return folder + '/' + asset;
    }
}
