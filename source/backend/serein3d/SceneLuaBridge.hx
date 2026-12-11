package backend.serein3d;

#if (SEREIN_3D && LUA_ALLOWED)
import psychlua.FunkinLua;
import states.PlayState;

class SceneLuaBridge
{
    public static function install(script:FunkinLua, game:PlayState):Void
    {
        script.set('supports3D', true);
        script.addLocalCallback('is3DEnabled', function():Bool return ClientPrefs.data.scene3dEnabled);
        script.addLocalCallback('getSelected3DModel', function():String return SceneModelCatalog.normalizeSelection(ClientPrefs.data.scene3dModel));
        function scene(action:Scene3DRuntime->Bool):Bool
        {
            if (game == null || game.scene3D == null) return false;
            try { return action(game.scene3D); }
            catch (error:Dynamic) { FunkinLua.luaTrace('3D: ' + Std.string(error), true, false, FlxColor.RED); return false; }
        }
        script.addLocalCallback('load3DScene', function(name:String):Bool return game != null && game.load3DScene(name));
        script.addLocalCallback('create3DScene', function(background:Int = 0x101827):Bool {
            return game != null && game.create3DSceneFromJSON(haxe.Json.stringify({version:1, background:background}));
        });
        script.addLocalCallback('load3DSceneJSON', function(json:String):Bool return game != null && game.create3DSceneFromJSON(json));
        script.addLocalCallback('unload3DScene', function():Bool {
            if (game == null) return false;
            game.unload3DScene(); return true;
        });
        script.addLocalCallback('is3DReady', function():Bool return game != null && game.scene3D != null && game.scene3D.ready);
        script.addLocalCallback('get3DModelState', function(id:String):String
            return game == null || game.scene3D == null ? 'missing' : game.scene3D.modelState(id));
        script.addLocalCallback('get3DAnimations', function(id:String):Array<String>
            return game == null || game.scene3D == null ? [] : game.scene3D.animationNames(id));
        script.addLocalCallback('get3DError', function():String return game == null ? 'No active song' : game.last3DError);
        script.addLocalCallback('make3DObject', function(id:String, kind:String = 'cube', width:Float = 100,
            height:Float = 100, depth:Float = 100, color:Int = 0xCCCCCC):Bool {
            return scene(function(runtime) {
                runtime.addObject({id:id, type:kind, size:[width, height, depth], color:color}); return true;
            });
        });
        script.addLocalCallback('load3DModel', function(id:String, path:String, ?material:String, useSelectedModel:Bool = false,
            animationsJSON:String = '', ?animation:String):Bool {
            return scene(function(runtime) {
                var clips:Dynamic = animationsJSON == null || StringTools.trim(animationsJSON) == '' ? [] : haxe.Json.parse(animationsJSON);
                var definition = {objects:[{id:id, type:'model', path:path, material:material, useSelectedModel:useSelectedModel,
                    animations:clips, animation:animation}]};
                // Validate the rig/selection relationship before applying the
                // user's optional geometry replacement.
                SceneDefinition.object(definition.objects[0]);
                SceneModelCatalog.applySelection(definition, ClientPrefs.data.scene3dModel);
                runtime.addObject(definition.objects[0]);
                return true;
            });
        });
        script.addLocalCallback('set3DProperty', function(id:String, property:String, value:Float):Bool
            return scene(function(runtime) return runtime.setProperty(id, property, value)));
        script.addLocalCallback('get3DProperty', function(id:String, property:String):Dynamic
            return game == null || game.scene3D == null ? null : game.scene3D.getProperty(id, property));
        script.addLocalCallback('set3DPosition', function(id:String, x:Float, y:Float, z:Float):Bool {
            if (!Math.isFinite(x) || !Math.isFinite(y) || !Math.isFinite(z)) return false;
            return scene(function(runtime) return runtime.setProperty(id, 'x', x) && runtime.setProperty(id, 'y', y) && runtime.setProperty(id, 'z', z));
        });
        script.addLocalCallback('set3DRotation', function(id:String, x:Float, y:Float, z:Float):Bool {
            if (!Math.isFinite(x) || !Math.isFinite(y) || !Math.isFinite(z)) return false;
            return scene(function(runtime) return runtime.setProperty(id, 'rotationX', x) && runtime.setProperty(id, 'rotationY', y) && runtime.setProperty(id, 'rotationZ', z));
        });
        script.addLocalCallback('set3DScale', function(id:String, x:Float, y:Float, z:Float):Bool {
            if (!Math.isFinite(x) || !Math.isFinite(y) || !Math.isFinite(z) || Math.abs(x) < 1e-6 || Math.abs(y) < 1e-6 || Math.abs(z) < 1e-6) return false;
            return scene(function(runtime) return runtime.setProperty(id, 'scaleX', x) && runtime.setProperty(id, 'scaleY', y) && runtime.setProperty(id, 'scaleZ', z));
        });
        script.addLocalCallback('set3DCamera', function(x:Float, y:Float, z:Float, targetX:Float = 0, targetY:Float = 0,
            targetZ:Float = 0, fov:Float = 60):Bool {
            if (!Math.isFinite(fov) || fov <= 1 || fov >= 179) return false;
            return scene(function(runtime) { runtime.setCamera([x, y, z], [targetX, targetY, targetZ]); return runtime.setProperty('camera', 'fov', fov); });
        });
        script.addLocalCallback('set3DParent', function(id:String, parent:String = ''):Bool
            return scene(function(runtime) { runtime.setParent(id, parent); return true; }));
        script.addLocalCallback('set3DVisible', function(id:String, visible:Bool):Bool
            return scene(function(runtime) return runtime.setVisible(id, visible)));
        script.addLocalCallback('play3DAnimation', function(id:String, animation:String):Bool
            return scene(function(runtime) return runtime.playAnimation(id, animation)));
    }
}
#end
