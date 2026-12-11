package backend.serein3d;

#if SEREIN_3D
import away3d.animators.SkeletonAnimationSet;
import away3d.animators.SkeletonAnimator;
import away3d.animators.VertexAnimationSet;
import away3d.animators.VertexAnimator;
import away3d.animators.data.Skeleton;
import away3d.animators.nodes.SkeletonClipNode;
import away3d.containers.ObjectContainer3D;
import away3d.materials.utils.DefaultMaterialManager;
import away3d.entities.Mesh;
import away3d.events.Asset3DEvent;
import away3d.events.LoaderEvent;
import away3d.events.ParserEvent;
import away3d.library.assets.IAsset;
import away3d.loaders.Loader3D;
import away3d.loaders.misc.AssetLoaderContext;
import away3d.loaders.misc.AssetLoaderToken;
import away3d.loaders.parsers.ParserBase;
import away3d.materials.SinglePassMaterialBase;
import away3d.materials.MaterialBase;
import away3d.materials.ColorMaterial;
import away3d.materials.TextureMaterial;
import haxe.ds.ObjectMap;
import openfl.utils.ByteArray;

/** One model and its declared local animation clips. The scene owns all
 * emitted GPU resources; this object owns asynchronous loading/listeners. */
class SceneModelLoader
{
    public var container(default, null):Loader3D;
    public var state(default, null):String = 'loading';
    public var onAsset:IAsset->Void;
    public var onMesh:Mesh->Void;
    public var onLoaded:Void->Void;
    public var onError:String->Void;

    var definition:Dynamic;
    var material:SinglePassMaterialBase;
    var parser:ParserBase;
    var skeleton:Skeleton;
    var animationSet:SkeletonAnimationSet;
    var vertexAnimationSet:VertexAnimationSet;
    var meshes:Array<Mesh> = [];
    var sessions:Array<Loader3D> = [];
    var tokens:Array<{token:AssetLoaderToken, listener:ParserEvent->Void}> = [];
    var modelMaterials:ObjectMap<MaterialBase, MaterialBase> = new ObjectMap();
    var disposed:Bool = false;

    public function new(definition:Dynamic, material:SinglePassMaterialBase)
    {
        this.definition = definition;
        this.material = material;
        parser = SceneModelParser.model(definition.path);
        container = new Loader3D(false);
    }

    public function start(bytes:ByteArray):Void
    {
        sessions.push(container);
        container.addEventListener(Asset3DEvent.ASSET_COMPLETE, function(event:Asset3DEvent) {
            if (disposed) return;
            own(event.asset);
            if (Std.isOfType(event.asset, Skeleton)) skeleton = cast event.asset;
            else if (Std.isOfType(event.asset, SkeletonAnimationSet)) animationSet = cast event.asset;
            else if (Std.isOfType(event.asset, VertexAnimationSet)) vertexAnimationSet = cast event.asset;
        });
        container.addEventListener(LoaderEvent.LOAD_ERROR, function(event:LoaderEvent) fail(event.message));
        container.addEventListener(LoaderEvent.RESOURCE_COMPLETE, function(_:LoaderEvent) {
            if (disposed || state == 'error') return;
            try
            {
                visit(container, function(mesh) {
                    meshes.push(mesh);
                    own(mesh); own(mesh.geometry);
                    // A material's GPU program is tied to an animation set.
                    // Scene materials and Away3D's global default must not be
                    // shared between independent animated model instances.
                    if (material != null) mesh.material = isolatedMaterial(material);
                    else if (mesh.material == DefaultMaterialManager.getDefaultMaterial())
                        mesh.material = isolatedMaterial(mesh.material);
                    own(mesh.material);
                });
                if (meshes.length == 0) throw 'Model contains no renderable meshes';
                loadClip(0);
            }
            catch (error:Dynamic) fail(Std.string(error));
        });
        listen(container.loadData(bytes, new AssetLoaderContext(false), null, parser));
    }

    function own(asset:IAsset):Void
    {
        if (asset != null && onAsset != null) onAsset(asset);
    }

    function isolatedMaterial(source:MaterialBase):MaterialBase
    {
        if (modelMaterials.exists(source)) return modelMaterials.get(source);
        var result:SinglePassMaterialBase;
        if (Std.isOfType(source, ColorMaterial))
        {
            var color:ColorMaterial = cast source;
            result = new ColorMaterial(color.color, color.alpha);
        }
        else if (Std.isOfType(source, TextureMaterial))
        {
            var texture:TextureMaterial = cast source;
            var copy = new TextureMaterial(texture.texture, texture.smooth, texture.repeat, texture.mipmap, texture.anisotropy);
            copy.animateUVs = texture.animateUVs;
            copy.animateUVs2 = texture.animateUVs2;
            copy.ambientTexture = texture.ambientTexture;
            copy.alpha = texture.alpha;
            result = copy;
        }
        else throw 'Unsupported shared scene material for an animated model';
        var original:SinglePassMaterialBase = cast source;
        result.name = original.name;
        result.ambientMethod.copyFrom(original.ambientMethod);
        result.diffuseMethod.copyFrom(original.diffuseMethod);
        result.normalMethod.copyFrom(original.normalMethod);
        result.specularMethod.copyFrom(original.specularMethod);
        result.lightPicker = original.lightPicker;
        result.smooth = original.smooth;
        result.repeat = original.repeat;
        result.mipmap = original.mipmap;
        result.anisotropy = original.anisotropy;
        result.bothSides = original.bothSides;
        result.blendMode = original.blendMode;
        result.alphaBlending = original.alphaBlending;
        result.alphaPremultiplied = original.alphaPremultiplied;
        result.alphaThreshold = original.alphaThreshold;
        result.depthCompareMode = original.depthCompareMode;
        result.enableLightFallOff = original.enableLightFallOff;
        result.diffuseLightSources = original.diffuseLightSources;
        result.specularLightSources = original.specularLightSources;
        modelMaterials.set(source, result);
        return result;
    }

    function listen(token:AssetLoaderToken):Void
    {
        if (token == null) return;
        var listener = function(event:ParserEvent) fail(event.message);
        token.addEventListener(ParserEvent.PARSE_ERROR, listener);
        tokens.push({token:token, listener:listener});
    }

    function loadClip(index:Int):Void
    {
        if (disposed || state == 'error') return;
        var clips:Array<Dynamic> = definition.animations;
        if (index >= clips.length)
        {
            finish();
            return;
        }
        var definition:Dynamic = clips[index];
        if (skeleton == null || animationSet == null) throw 'Model has no MD5 skeleton/animation set';
        if (animationSet.hasAnimation(definition.name)) throw 'Duplicate 3D animation: ' + definition.name;
        var bytes = SceneAssets.bytes(definition.path);
        SceneModelAnimation.validateHierarchy(bytes.toString(), skeleton);
        var loader = new Loader3D(false);
        sessions.push(loader);
        var clip:SkeletonClipNode = null;
        loader.addEventListener(Asset3DEvent.ASSET_COMPLETE, function(event:Asset3DEvent) {
            if (disposed) return;
            own(event.asset);
            if (Std.isOfType(event.asset, SkeletonClipNode)) clip = cast event.asset;
        });
        loader.addEventListener(LoaderEvent.LOAD_ERROR, function(event:LoaderEvent) fail(event.message));
        loader.addEventListener(LoaderEvent.RESOURCE_COMPLETE, function(_:LoaderEvent) {
            if (disposed || state == 'error') return;
            try
            {
                SceneModelAnimation.configure(clip, definition, skeleton);
                animationSet.addAnimation(clip);
                loadClip(index + 1);
            }
            catch (error:Dynamic) fail('Animation ' + definition.name + ': ' + Std.string(error));
        });
        listen(loader.loadData(bytes, new AssetLoaderContext(false), null, SceneModelParser.animation(definition.path)));
    }

    function finish():Void
    {
        if (definition.animations.length > 0)
        {
            // MD5MeshParser emits a skeleton and set but leaves mesh.animator
            // unset. A separate animator per loaded model keeps its playhead
            // independent from other instances of the same source file.
            var animator = new SkeletonAnimator(animationSet, skeleton);
            animator.autoUpdate = false;
            animator.updatePosition = false;
            own(animator);
            for (mesh in meshes) mesh.animator = animator;
        }
        else if (vertexAnimationSet != null && vertexAnimationSet.animationNames.length > 0)
        {
            // The pinned MD2 parser emits vertex clips but does not attach the
            // animator. Keep one independent clock per model instance.
            var animator = new VertexAnimator(vertexAnimationSet);
            animator.autoUpdate = false;
            animator.updatePosition = false;
            own(animator);
            for (mesh in meshes) if (mesh.animator == null) mesh.animator = animator;
        }
        for (mesh in meshes) if (onMesh != null) onMesh(mesh);
        state = 'ready';
        if (onLoaded != null) onLoaded();
    }

    function fail(message:String):Void
    {
        if (disposed || state == 'error') return;
        state = 'error';
        if (onError != null) onError('Model ' + definition.id + ': ' + message);
    }

    static function visit(node:ObjectContainer3D, action:Mesh->Void):Void
    {
        if (Std.isOfType(node, Mesh)) action(cast node);
        for (index in 0...node.numChildren) visit(node.getChildAt(index), action);
    }

    public function dispose():Void
    {
        if (disposed) return;
        disposed = true;
        state = 'disposed';
        onAsset = null; onMesh = null; onLoaded = null; onError = null;
        for (entry in tokens) entry.token.removeEventListener(ParserEvent.PARSE_ERROR, entry.listener);
        tokens = [];
        for (loader in sessions) loader.stopLoad();
        sessions = [];
        meshes = [];
        modelMaterials = new ObjectMap();
    }
}
#end
