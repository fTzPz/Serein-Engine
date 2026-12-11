package backend.serein3d;

import haxe.Json;

/** Versioned scene data. Validation runs before any GPU resources are allocated. */
class SceneDefinition
{
    public static final transformProperties:Array<String> = [
        'x', 'y', 'z', 'rotationX', 'rotationY', 'rotationZ', 'scaleX', 'scaleY', 'scaleZ'
    ];
    public static final easings:Array<String> = ['linear', 'step', 'quadInOut', 'cubeInOut', 'sineInOut'];

    public static function parse(text:String):Dynamic
    {
        if (text == null || StringTools.trim(text) == '') throw 'Empty 3D scene';
        var data:Dynamic = Json.parse(text);
        if (data == null || !Reflect.isObject(data) || Std.isOfType(data, Array)) throw '3D scene must be an object';
        if (data.version != 1) throw 'Unsupported 3D scene version (expected 1)';
        data.background = color(data.background, 0x101827);
        data.camera = camera(data.camera);
        data.materials = array(data.materials, 'materials');
        data.objects = array(data.objects, 'objects');
        data.lights = array(data.lights, 'lights');
        data.tracks = array(data.tracks, 'tracks');

        var materials:Map<String, Bool> = new Map();
        for (mat in cast(data.materials, Array<Dynamic>))
        {
            var id = identifier(mat.id);
            if (materials.exists(id)) throw 'Duplicate 3D material: ' + id;
            materials.set(id, true);
            mat.color = color(mat.color, 0xCCCCCC);
            mat.alpha = bounded(mat.alpha, 1, 0, 1, 'material alpha');
            mat.ambient = bounded(mat.ambient, 0.35, 0, 1, 'material ambient');
            mat.specular = bounded(mat.specular, 0.25, 0, 10, 'material specular');
            if (mat.texture != null) mat.texture = relativePath(mat.texture);
            if (mat.normalMap != null) mat.normalMap = relativePath(mat.normalMap);
            if (mat.specularMap != null) mat.specularMap = relativePath(mat.specularMap);
        }

        var nodes:Map<String, Dynamic> = new Map();
        for (node in cast(data.objects, Array<Dynamic>))
        {
            object(node);
            if (nodes.exists(node.id)) throw 'Duplicate 3D object: ' + node.id;
            if (node.material != null && !materials.exists(node.material)) throw 'Unknown 3D material: ' + node.material;
            nodes.set(node.id, node);
        }
        for (light in cast(data.lights, Array<Dynamic>))
        {
            light.id = identifier(light.id);
            if (nodes.exists(light.id)) throw 'Duplicate 3D light/object: ' + light.id;
            if (light.type != 'directional' && light.type != 'point') throw 'Unknown 3D light type: ' + light.type;
            light.color = color(light.color, 0xFFFFFF);
            light.ambient = bounded(light.ambient, 0.2, 0, 1, 'light ambient');
            light.diffuse = bounded(light.diffuse, 1, 0, 10, 'light diffuse');
            light.specular = bounded(light.specular, 0.5, 0, 10, 'light specular');
            light.position = vector(light.position, [0, 300, -200]);
            light.direction = vector(light.direction, [0, -1, 1]);
            if (light.type == 'directional' && lengthSquared(light.direction) < 1e-12) throw 'A directional light needs a nonzero direction';
            light.radius = bounded(light.radius, 500, 0, 1000000, 'light radius');
            light.fallOff = bounded(light.fallOff, 1000, light.radius + 0.01, 10000000, 'light fallOff');
            nodes.set(light.id, light);
        }
        // A parent must exist and the graph must remain a tree, independent of declaration order.
        for (node in cast(data.objects, Array<Dynamic>))
        {
            var seen:Map<String, Bool> = new Map();
            var cursor:Dynamic = node;
            while (cursor != null)
            {
                if (seen.exists(cursor.id)) throw '3D parent cycle at ' + cursor.id;
                seen.set(cursor.id, true);
                if (cursor.parent == null) break;
                if (!nodes.exists(cursor.parent)) throw 'Unknown 3D parent: ' + cursor.parent;
                cursor = nodes.get(cursor.parent);
            }
        }
        var trackKeys:Map<String, Bool> = new Map();
        for (track in cast(data.tracks, Array<Dynamic>))
        {
            if (track.target != 'camera' && !nodes.exists(track.target)) throw 'Unknown 3D track target: ' + track.target;
            if (transformProperties.indexOf(track.property) < 0 && !(track.target == 'camera' && track.property == 'fov'))
                throw 'Unsupported 3D track property: ' + track.property;
            var key = track.target + '.' + track.property;
            if (trackKeys.exists(key)) throw 'Duplicate 3D track: ' + key;
            trackKeys.set(key, true);
            track.keys = array(track.keys, 'track keys');
            if (track.keys.length == 0) throw '3D tracks need at least one key';
            var previous = Math.NEGATIVE_INFINITY;
            for (frame in cast(track.keys, Array<Dynamic>))
            {
                frame.beat = finite(frame.beat, null, 'key beat');
                frame.value = finite(frame.value, null, 'key value');
                if (frame.beat < previous) throw '3D keys must be in ascending beat order';
                if (track.property == 'fov' && (frame.value <= 1 || frame.value >= 179)) throw 'Camera FOV must be between 1 and 179 degrees';
                if (StringTools.startsWith(track.property, 'scale') && Math.abs(frame.value) < 1e-6) throw '3D scale must not be zero';
                previous = frame.beat;
                if (frame.ease == null) frame.ease = 'linear';
                if (easings.indexOf(frame.ease) < 0) throw 'Unknown 3D easing: ' + frame.ease;
            }
        }
        return data;
    }

    public static function object(node:Dynamic):Dynamic
    {
        if (node == null) throw 'Missing 3D object';
        node.id = identifier(node.id);
        if (['group', 'cube', 'sphere', 'plane', 'cylinder', 'model'].indexOf(node.type) < 0)
            throw 'Unknown 3D object type: ' + node.type;
        node.position = vector(node.position, [0, 0, 0]);
        node.rotation = vector(node.rotation, [0, 0, 0]);
        node.scale = vector(node.scale, [1, 1, 1]);
        node.size = vector(node.size, [100, 100, 100]);
        var scale:Array<Float> = cast node.scale;
        var size:Array<Float> = cast node.size;
        for (v in scale) if (Math.abs(v) < 1e-6) throw '3D scale must not be zero';
        for (v in size) if (v <= 0) throw '3D size must be positive';
        if (node.useSelectedModel == null) node.useSelectedModel = false;
        else if (!Std.isOfType(node.useSelectedModel, Bool)) throw 'useSelectedModel must be a boolean';
        if (node.useSelectedModel && node.type != 'model') throw 'Only model objects can use the selected 3D model';
        if (node.type == 'model') node.path = relativePath(node.path);
        node.animations = array(node.animations, 'model animations');
        if (node.animations.length > 0)
        {
            if (node.type != 'model' || haxe.io.Path.extension(node.path).toLowerCase() != 'md5mesh')
                throw 'External MD5 animation clips require an .md5mesh model';
            if (node.useSelectedModel) throw 'A model with external rig-specific clips cannot useSelectedModel';
            var names:Map<String, Bool> = new Map();
            for (clip in cast(node.animations, Array<Dynamic>))
            {
                if (clip == null) throw 'Missing 3D animation definition';
                clip.name = animationName(clip.name);
                if (names.exists(clip.name)) throw 'Duplicate 3D animation: ' + clip.name;
                names.set(clip.name, true);
                clip.path = relativePath(clip.path);
                if (haxe.io.Path.extension(clip.path).toLowerCase() != 'md5anim')
                    throw 'External 3D animation must be a local .md5anim file';
                if (clip.loop == null) clip.loop = true;
                else if (!Std.isOfType(clip.loop, Bool)) throw '3D animation loop must be a boolean';
                if (clip.stitchFinalFrame == null) clip.stitchFinalFrame = false;
                else if (!Std.isOfType(clip.stitchFinalFrame, Bool)) throw '3D animation stitchFinalFrame must be a boolean';
            }
        }
        if (node.animation != null) node.animation = animationName(node.animation);
        node.color = color(node.color, 0xCCCCCC);
        if (node.parent != null) node.parent = identifier(node.parent);
        if (node.visible == null) node.visible = true;
        else if (!Std.isOfType(node.visible, Bool)) throw '3D visibility must be a boolean';
        return node;
    }

    static function camera(value:Dynamic):Dynamic
    {
        if (value == null) value = {};
        value.position = vector(value.position, [0, 150, -1000]);
        value.target = vector(value.target, [0, 0, 0]);
        var distance:Float = 0;
        for (i in 0...3) distance += Math.pow(value.position[i] - value.target[i], 2);
        if (distance < 1e-12) throw 'Camera position and target must differ';
        value.fov = bounded(value.fov, 60, 1.01, 178.99, 'camera fov');
        value.near = bounded(value.near, 1, 0.001, 1000000, 'camera near');
        value.far = bounded(value.far, 10000, value.near + 0.001, 10000000, 'camera far');
        return value;
    }

    public static function identifier(value:Dynamic):String
    {
        if (!Std.isOfType(value, String) || !~/^[A-Za-z0-9_\-]+$/.match(value) || value == 'camera')
            throw 'Invalid or reserved 3D object id: ' + Std.string(value);
        return value;
    }

    public static function animationName(value:Dynamic):String
    {
        if (!Std.isOfType(value, String) || value.length == 0 || value.length > 128
            || value != StringTools.trim(value) || ~/[\x00-\x1f\x7f]/.match(value))
            throw 'Invalid 3D animation name';
        return value;
    }

    public static function relativePath(value:Dynamic):String
    {
        if (!Std.isOfType(value, String) || value.length == 0) throw 'Missing 3D asset path';
        var path = StringTools.replace(cast value, '\\', '/');
        if (StringTools.startsWith(path, '/') || path.indexOf(':') >= 0 || path.indexOf('\x00') >= 0)
            throw '3D assets must use relative mod/asset paths';
        for (part in path.split('/')) if (part == '..' || part == '.' || part == '') throw 'Invalid 3D asset path: ' + path;
        return path;
    }

    public static function sceneAsset(name:String):String
    {
        var path = relativePath(name == null ? null : StringTools.trim(name));
        return 'stages3d/' + path + (StringTools.endsWith(path, '.json') ? '' : '.json');
    }

    public static function color(value:Dynamic, fallback:Int):Int
    {
        if (value == null) return fallback;
        if (Std.isOfType(value, Int)) return cast(value, Int) & 0xFFFFFF;
        if (Std.isOfType(value, String))
        {
            var text:String = value;
            if (StringTools.startsWith(text, '#')) text = text.substr(1);
            if (StringTools.startsWith(text, '0x')) text = text.substr(2);
            if (~/^[0-9a-fA-F]{6}$/.match(text)) return Std.parseInt('0x' + text);
        }
        throw 'Expected an RGB integer or #RRGGBB color';
    }

    public static function finite(value:Dynamic, fallback:Null<Float>, label:String):Float
    {
        if (value == null && fallback != null) return fallback;
        if ((!Std.isOfType(value, Float) && !Std.isOfType(value, Int)) || !Math.isFinite(value))
            throw 'Expected a finite number for ' + label;
        return value;
    }

    static function bounded(value:Dynamic, fallback:Float, min:Float, max:Float, label:String):Float
    {
        var result = finite(value, fallback, label);
        if (result < min || result > max) throw label + ' is outside its supported range';
        return result;
    }

    static function array(value:Dynamic, label:String):Array<Dynamic>
    {
        if (value == null) return [];
        if (!Std.isOfType(value, Array)) throw label + ' must be an array';
        return value;
    }

    public static function vector(value:Dynamic, fallback:Array<Float>):Array<Float>
    {
        if (value == null) return fallback.copy();
        if (!Std.isOfType(value, Array) || value.length != 3) throw 'Expected a three-component 3D vector';
        return [finite(value[0], null, 'vector x'), finite(value[1], null, 'vector y'), finite(value[2], null, 'vector z')];
    }

    static function lengthSquared(v:Array<Float>):Float return v[0] * v[0] + v[1] * v[1] + v[2] * v[2];
}
