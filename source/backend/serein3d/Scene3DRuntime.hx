package backend.serein3d;

#if SEREIN_3D
import away3d.animators.AnimatorBase;
import away3d.animators.AnimationSetBase;
import away3d.animators.SkeletonAnimator;
import away3d.animators.VertexAnimator;
import away3d.cameras.lenses.PerspectiveLens;
import away3d.containers.ObjectContainer3D;
import away3d.containers.View3D;
import away3d.core.base.Geometry;
import away3d.entities.Mesh;
import away3d.library.assets.IAsset;
import away3d.lights.LightBase;
import away3d.lights.DirectionalLight;
import away3d.lights.PointLight;
import away3d.materials.ColorMaterial;
import away3d.materials.SinglePassMaterialBase;
import away3d.materials.TextureMaterial;
import away3d.materials.lightpickers.StaticLightPicker;
import away3d.primitives.CubeGeometry;
import away3d.primitives.CylinderGeometry;
import away3d.primitives.PlaneGeometry;
import away3d.primitives.SphereGeometry;
import away3d.textures.BitmapTexture;
import flixel.FlxCamera;
import flixel.FlxG;
import haxe.ds.ObjectMap;
import openfl.display.BitmapData;
import openfl.geom.Vector3D;

/** Real mesh scene with depth testing, lighting, local model loading and beat animation. */
@:keep
class Scene3DRuntime
{
    public var view(default, null):View3D;
    public var ready(default, null):Bool = false;
    public var lastError(default, null):String = '';
    public var onError:String->Void;
    public var onModelLoaded:String->Void;

    var nodes:Map<String, ObjectContainer3D> = new Map();
    var materials:Map<String, SinglePassMaterialBase> = new Map();
    var assets:Array<IAsset> = [];
    var assetSet:ObjectMap<IAsset, Bool> = new ObjectMap();
    var bitmaps:Array<BitmapData> = [];
    var models:Map<String, SceneModelLoader> = new Map();
    var animators:Array<AnimatorBase> = [];
    var pendingAnimations:Map<String, String> = new Map();
    var tracks:Array<Dynamic> = [];
    var trackInitial:Array<Float> = [];
    var gameCamera:FlxCamera;
    var fallbackBackground:Int;
    var backgroundCleared:Bool = false;
    var lightPicker:StaticLightPicker;
    var destroyed:Bool = false;
    var renderFailed:Bool = false;
    var songTime:Float = 0;

    public function new(definition:Dynamic, gameCamera:FlxCamera)
    {
        this.gameCamera = gameCamera;
        fallbackBackground = gameCamera.bgColor;
        try
        {
            view = new View3D(null, null, null, false, 'baseline');
            view.mouseEnabled = false;
            view.mouseChildren = false;
            view.backgroundColor = definition.background;
            view.backgroundAlpha = 1;
            view.antiAlias = ClientPrefs.data.antialiasing && !ClientPrefs.data.lowQuality ? 2 : 0;
            var lens = new PerspectiveLens(definition.camera.fov);
            lens.near = definition.camera.near;
            lens.far = definition.camera.far;
            view.camera.lens = lens;
            setCamera(definition.camera.position, definition.camera.target);

            var lights:Array<LightBase> = [];
            for (data in cast(definition.lights, Array<Dynamic>))
            {
                var light:LightBase;
                if (data.type == 'point')
                {
                    var point = new PointLight();
                    point.radius = data.radius;
                    point.fallOff = data.fallOff;
                    light = point;
                }
                else light = new DirectionalLight(data.direction[0], data.direction[1], data.direction[2]);
                light.name = data.id;
                light.color = data.color;
                light.ambient = data.ambient;
                light.diffuse = data.diffuse;
                light.specular = data.specular;
                light.position = vector(data.position);
                nodes.set(data.id, light);
                lights.push(light);
                own(light);
                view.scene.addChild(light);
            }
            lightPicker = new StaticLightPicker(lights);
            own(lightPicker);
            for (data in cast(definition.materials, Array<Dynamic>))
            {
                var material:SinglePassMaterialBase;
                if (data.texture != null)
                {
                    var textureMaterial = new TextureMaterial(texture(data.texture), true, data.repeat == true, true);
                    textureMaterial.alpha = data.alpha;
                    material = textureMaterial;
                }
                else material = new ColorMaterial(data.color, data.alpha);
                material.name = data.id;
                material.ambient = data.ambient;
                material.specular = data.specular;
                material.bothSides = data.doubleSided == true;
                if (lights.length > 0) material.lightPicker = lightPicker;
                if (data.normalMap != null) material.normalMap = texture(data.normalMap);
                if (data.specularMap != null) material.specularMap = texture(data.specularMap);
                materials.set(data.id, material);
                own(material);
            }
            for (data in cast(definition.objects, Array<Dynamic>)) addObject(data, true);
            for (data in cast(definition.objects, Array<Dynamic>))
                if (data.parent != null) setParent(data.id, data.parent);
            tracks = definition.tracks;
            for (track in tracks) trackInitial.push(getProperty(track.target, track.property));

            if (FlxG.game.parent == null) throw 'The game display is not attached';
            // Stage3D is below the OpenFL display list. Keep the HUD and touch controls in 2D.
            FlxG.game.parent.addChildAt(view, FlxG.game.parent.getChildIndex(FlxG.game));
            resize();
        }
        catch (error:Dynamic)
        {
            dispose();
            throw error;
        }
    }

    function own(asset:IAsset):Void
    {
        if (asset == null || assetSet.exists(asset)) return;
        assetSet.set(asset, true);
        assets.push(asset);
    }

    function texture(path:String):BitmapTexture
    {
        var bitmap = SceneAssets.bitmap(path);
        bitmaps.push(bitmap);
        var result = new BitmapTexture(bitmap, true);
        own(result);
        return result;
    }

    static function vector(values:Array<Float>):Vector3D return new Vector3D(values[0], values[1], values[2]);

    public function setCamera(position:Array<Float>, target:Array<Float>):Void
    {
        var eye = vector(SceneDefinition.vector(position, [0, 150, -1000]));
        var center = vector(SceneDefinition.vector(target, [0, 0, 0]));
        if (eye.subtract(center).lengthSquared < 1e-12) throw 'Camera position and target must differ';
        view.camera.position = eye;
        var direction = center.subtract(eye);
        view.camera.lookAt(center, Math.abs(direction.x) + Math.abs(direction.z) < 1e-6 ? Vector3D.Z_AXIS : Vector3D.Y_AXIS);
    }

    public function addObject(raw:Dynamic, deferParent:Bool = false):Void
    {
        var data = SceneDefinition.object(raw);
        if (nodes.exists(data.id)) throw 'Duplicate 3D object: ' + data.id;
        if (!deferParent && data.parent != null && !nodes.exists(data.parent)) throw 'Unknown 3D parent: ' + data.parent;
        // Resolve a missing model before adding a half-created node to the scene.
        var modelBytes = data.type == 'model' ? SceneAssets.bytes(data.path) : null;
        var material:SinglePassMaterialBase = data.material == null ? null : materials.get(data.material);
        if (data.material != null && material == null) throw 'Unknown 3D material: ' + data.material;
        if (material == null && data.type != 'group' && data.type != 'model')
        {
            material = new ColorMaterial(data.color);
            material.lightPicker = lightPicker;
            own(material);
        }
        var node:ObjectContainer3D;
        var geometry:Geometry = null;
        switch (data.type)
        {
            case 'cube': geometry = new CubeGeometry(data.size[0], data.size[1], data.size[2]);
            case 'sphere': geometry = new SphereGeometry(data.size[0] / 2, ClientPrefs.data.lowQuality ? 12 : 24, ClientPrefs.data.lowQuality ? 8 : 16);
            case 'plane': geometry = new PlaneGeometry(data.size[0], data.size[2], 1, 1, true, true);
            case 'cylinder': geometry = new CylinderGeometry(data.size[0] / 2, data.size[2] / 2, data.size[1], ClientPrefs.data.lowQuality ? 12 : 24);
        }
        if (geometry != null)
        {
            own(geometry);
            node = new Mesh(geometry, material);
        }
        else if (data.type == 'model')
        {
            var model = new SceneModelLoader(data, material);
            models.set(data.id, model);
            node = model.container;
        }
        else node = new ObjectContainer3D();
        node.name = data.id;
        node.position = vector(data.position);
        node.rotationX = data.rotation[0]; node.rotationY = data.rotation[1]; node.rotationZ = data.rotation[2];
        node.scaleX = data.scale[0]; node.scaleY = data.scale[1]; node.scaleZ = data.scale[2];
        node.visible = data.visible;
        nodes.set(data.id, node);
        own(node);
        view.scene.addChild(node);
        if (!deferParent && data.parent != null) setParent(data.id, data.parent);
        if (data.type == 'model')
        {
            var model = models.get(data.id);
            model.onAsset = function(asset) { if (!destroyed) own(asset); };
            model.onMesh = function(mesh) { if (!destroyed) registerAnimator(mesh); };
            model.onError = function(message) { if (!destroyed) fail(message); };
            model.onLoaded = function() {
                if (destroyed) return;
                var animation:String = pendingAnimations.exists(data.id) ? pendingAnimations.get(data.id) : data.animation;
                if (animation == null && data.animations.length > 0) animation = data.animations[0].name;
                if (animation != null && !playAnimation(data.id, animation))
                    fail('Model ' + data.id + ': animation not found: ' + animation);
                if (onModelLoaded != null) onModelLoaded(data.id);
            };
            model.start(modelBytes);
        }
    }

    function registerAnimator(mesh:Mesh):Void
    {
        if (mesh.animator == null || !Std.isOfType(mesh.animator, AnimatorBase)) return;
        var animator:AnimatorBase = cast mesh.animator;
        if (animators.indexOf(animator) >= 0) return;
        animator.autoUpdate = false;
        // Scene transforms/tracks own placement. Root-motion accumulation
        // otherwise shifts models after seeking or restarting an animation.
        animator.updatePosition = false;
        own(animator);
        if (animator.activeAnimationName != null) alignAnimationClock(animator, animator.activeAnimationName);
        animators.push(animator);
    }

    function alignAnimationClock(animator:AnimatorBase, animation:String):Void
    {
        // AnimatorBase.update adds this scaled delta to absoluteTime, while
        // reset stores absoluteTime + offset as the clip's start. Set that
        // future start first: an update-before-reset can finish a non-looping
        // clip (and emit PLAYBACK_COMPLETE) before it is actually played.
        var clock = Std.int(Math.max(0, songTime));
        var delta = Std.int((clock - animator.time) * animator.playbackSpeed);
        animator.reset(animation, delta);
        animator.update(clock);
    }

    public function playAnimation(id:String, animation:String):Bool
    {
        var node = nodes.get(id);
        if (node == null) return false;
        try animation = SceneDefinition.animationName(animation) catch (_:Dynamic) return false;
        pendingAnimations.set(id, animation);
        var found = false;
        visitMeshes(node, function(mesh:Mesh) {
            if (mesh.animator == null || !mesh.animator.animationSet.hasAnimation(animation)) return;
            registerAnimator(mesh);
            if (Std.isOfType(mesh.animator, SkeletonAnimator))
                cast(mesh.animator, SkeletonAnimator).play(animation, null, 0);
            else if (Std.isOfType(mesh.animator, VertexAnimator))
                cast(mesh.animator, VertexAnimator).play(animation, null, 0);
            else return;
            alignAnimationClock(cast mesh.animator, animation);
            found = true;
        });
        return found;
    }

    public function modelState(id:String):String
    {
        var model = models.get(id);
        return model == null ? (nodes.exists(id) ? 'not-model' : 'missing') : model.state;
    }

    public function animationNames(id:String):Array<String>
    {
        var node = nodes.get(id), result:Array<String> = [];
        if (node == null) return result;
        visitMeshes(node, function(mesh) {
            if (mesh.animator != null && Std.isOfType(mesh.animator.animationSet, AnimationSetBase))
                for (name in cast(mesh.animator.animationSet, AnimationSetBase).animationNames)
                    if (result.indexOf(name) < 0) result.push(name);
        });
        result.sort(Reflect.compare);
        return result;
    }

    function visitMeshes(node:ObjectContainer3D, callback:Mesh->Void):Void
    {
        if (Std.isOfType(node, Mesh)) callback(cast node);
        for (i in 0...node.numChildren) visitMeshes(node.getChildAt(i), callback);
    }

    public function setParent(id:String, parentId:String):Void
    {
        var node = nodes.get(id);
        var parent = parentId == null || parentId == '' ? null : nodes.get(parentId);
        if (node == null || (parentId != null && parentId != '' && parent == null)) throw 'Unknown 3D parent/object';
        var cursor = parent;
        while (cursor != null) { if (cursor == node) throw '3D parent cycle'; cursor = cursor.parent; }
        if (parent == null) view.scene.addChild(node); else parent.addChild(node);
    }

    public function setVisible(id:String, value:Bool):Bool
    {
        var node = nodes.get(id);
        if (node == null) return false;
        node.visible = value;
        return true;
    }

    public function setProperty(id:String, property:String, value:Float):Bool
    {
        if (!Math.isFinite(value)) return false;
        if (id == 'camera' && property == 'fov')
        {
            if (value <= 1 || value >= 179) return false;
            cast(view.camera.lens, PerspectiveLens).fieldOfView = value;
            return true;
        }
        var node:ObjectContainer3D = id == 'camera' ? view.camera : nodes.get(id);
        if (node == null || SceneDefinition.transformProperties.indexOf(property) < 0) return false;
        if (StringTools.startsWith(property, 'scale') && Math.abs(value) < 1e-6) return false;
        // Use real Haxe setters; reflection on cpp cannot bypass transform invalidation.
        switch (property)
        {
            case 'x': node.x = value; case 'y': node.y = value; case 'z': node.z = value;
            case 'rotationX': node.rotationX = value; case 'rotationY': node.rotationY = value; case 'rotationZ': node.rotationZ = value;
            case 'scaleX': node.scaleX = value; case 'scaleY': node.scaleY = value; case 'scaleZ': node.scaleZ = value;
        }
        return true;
    }

    public function getProperty(id:String, property:String):Null<Float>
    {
        if (id == 'camera' && property == 'fov') return cast(view.camera.lens, PerspectiveLens).fieldOfView;
        var node:ObjectContainer3D = id == 'camera' ? view.camera : nodes.get(id);
        if (node == null) return null;
        return switch (property)
        {
            case 'x': node.x; case 'y': node.y; case 'z': node.z;
            case 'rotationX': node.rotationX; case 'rotationY': node.rotationY; case 'rotationZ': node.rotationZ;
            case 'scaleX': node.scaleX; case 'scaleY': node.scaleY; case 'scaleZ': node.scaleZ;
            default: null;
        };
    }

    public function update(beat:Float, milliseconds:Float):Void
    {
        if (destroyed || !Math.isFinite(beat) || !Math.isFinite(milliseconds)) return;
        songTime = milliseconds;
        for (i in 0...tracks.length)
        {
            var track:Dynamic = tracks[i];
            setProperty(track.target, track.property, SceneTimeline.sample(track.keys, beat, trackInitial[i]));
        }
        for (animator in animators)
            if (animator.activeAnimationName != null) animator.time = Std.int(Math.max(0, milliseconds));
    }

    function resize():Void
    {
        var mode = FlxG.scaleMode;
        view.x = FlxG.game.x;
        view.y = FlxG.game.y;
        var width = Math.max(1, mode.gameSize.x);
        var height = Math.max(1, mode.gameSize.y);
        if (view.width != width) view.width = width;
        if (view.height != height) view.height = height;
    }

    public function render():Void
    {
        if (destroyed || renderFailed || view == null) return;
        try
        {
            resize();
            if (view.stage3DProxy != null) view.render();
            ready = view.stage3DProxy != null && view.stage3DProxy.context3D != null;
            for (model in models) if (model.state != 'ready') ready = false;
            if (ready && !backgroundCleared) {
                gameCamera.bgColor = 0x00000000;
                backgroundCleared = true;
            } else if (!ready) restoreBackground();
        }
        catch (error:Dynamic)
        {
            renderFailed = true;
            ready = false;
            restoreBackground();
            fail('3D render failed: ' + Std.string(error));
        }
    }

    function restoreBackground():Void
    {
        if (!backgroundCleared) return;
        gameCamera.bgColor = fallbackBackground;
        backgroundCleared = false;
    }

    function fail(message:String):Void
    {
        lastError = message;
        if (onError != null) onError(message); else trace(message);
    }

    public function dispose():Void
    {
        if (destroyed) return;
        destroyed = true;
        ready = false;
        onError = null; onModelLoaded = null;
        for (model in models) model.dispose();
        models.clear();
        // Animators are also emitted IAssets. The deduplicated owner list
        // releases them once, after mesh owners detach.
        animators = [];
        // Detach mesh owners before releasing shared geometry/material resources, each exactly once.
        for (asset in assets) if (Std.isOfType(asset, ObjectContainer3D)) asset.dispose();
        for (asset in assets) if (!Std.isOfType(asset, ObjectContainer3D)) asset.dispose();
        assets = [];
        assetSet = new ObjectMap();
        for (bitmap in bitmaps) bitmap.dispose();
        bitmaps = [];
        if (view != null)
        {
            if (view.stage3DProxy != null) view.dispose();
            if (view.parent != null) view.parent.removeChild(view);
            view = null;
        }
        restoreBackground();
        nodes.clear(); materials.clear(); pendingAnimations.clear();
    }
}
#end
