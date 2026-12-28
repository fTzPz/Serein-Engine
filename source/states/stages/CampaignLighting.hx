package states.stages;

import objects.Character;
import shaders.ErrorHandledShader;

/** Character illumination presets for Serein's built-in stage variants. */
class CampaignLighting extends BaseStage {
    final lamp:Array<Float>;
    var effect:CampaignLightShader;
    var masked:TankMaskLight;
    var maskedActor:Character;
    var tankStage:Bool;

    public function new(stageId:String) {
        tankStage = stageId == 'tankmanBattlefieldErect';
        lamp = switch (stageId) {
            case 'mainStageErect', 'mallXmasErect': [1.06, 0.94, 1.09];
            case 'tankmanBattlefieldErect', 'limoRideErect': [1.13, 1.00, 0.84];
            case 'phillyStreetsErect', 'phillyTrainErect': [0.94, 1.07, 1.14];
            default: [0.93, 0.94, 1.13];
        };
        super();
    }

    override function createPost():Void {
        if (!ClientPrefs.data.shaders) return;
        if (effect == null) effect = new CampaignLightShader(lamp);
        apply(boyfriend);
        apply(dad);
        apply(gf);
    }

    override function eventCalled(eventName:String, value1:String, value2:String, numeric1:Null<Float>, numeric2:Null<Float>, time:Float):Void {
        if (eventName == 'Change Character') {
            if (maskedActor != dad) releaseMask();
            createPost();
        }
        if (eventName != 'EnableMask' || !tankStage || !ClientPrefs.data.shaders || dad == null
            || dad.curCharacter != 'tankman-bloody' || masked != null || (dad.shader != effect && dad.shader != null)) return;
        var path = backend.NativeSong.packImage('stages','tankmanBattlefieldErect','masks/mask-tankman-bloody');
        var graphic = path != null ? Paths.image(path,null,false) :
            (Paths.fileExists('images/erect/masks/tankmanCaptainBloody_mask.png',IMAGE,false,'week7')
                ? Paths.image('erect/masks/tankmanCaptainBloody_mask','week7',false) : null);
        if (graphic == null || graphic.bitmap == null) return;
        var shader = new TankMaskLight(graphic.bitmap,lamp);
        if (shader.failed) return;
        maskedActor = dad;
        masked = shader;
        shader.onError = _ -> releaseMask();
        dad.shader = shader;
    }

    function releaseMask():Void {
        if (maskedActor != null && maskedActor.shader == masked)
            maskedActor.shader = effect != null && !effect.failed ? effect : null;
        maskedActor = null;
        masked = null;
    }

    override public function destroy():Void {
        releaseMask();
        if (effect != null) {
            for (actor in [boyfriend, dad, gf])
                if (actor != null && actor.shader == effect) actor.shader = null;
        }
        super.destroy();
    }

    function apply(actor:Character):Void {
        if (actor != null && actor.shader == null && !effect.failed) actor.shader = effect;
    }
}

private class CampaignLightShader extends ErrorHandledShader {
    @:glFragmentSource('
        #pragma header
        uniform vec3 lampColor;
        void main() {
            vec4 source = flixel_texture2D(bitmap, openfl_TextureCoordv);
            // Work in straight RGB, then restore premultiplied alpha.
            vec3 base = clamp(source.rgb / max(source.a, 0.0001), 0.0, 1.0);
            // Preserve ink and soften highlight gain to avoid clipping bright artwork.
            vec3 gain = lampColor - vec3(1.0);
            vec3 color = base + base * gain * (vec3(1.0) - base * 0.65);
            gl_FragColor = vec4(clamp(color, 0.0, 1.0) * source.a, source.a);
        }
    ')
    public function new(lamp:Array<Float>) {
        super('Serein Campaign Light');
        lampColor.value = lamp;
        onError = function(_) {
            var play = states.PlayState.instance;
            if (play == null) return;
            for (actor in [play.boyfriend, play.dad, play.gf]) {
                if (actor != null && actor.shader == this) actor.shader = null;
            }
        };
    }
}

/** One opponent owns this pass. Shared lighting on the other actors stays unchanged. */
private class TankMaskLight extends ErrorHandledShader {
    @:glFragmentSource('
        #pragma header
        uniform sampler2D altMask;
        uniform vec3 lampTint;
        void main() {
            vec2 uv = openfl_TextureCoordv;
            vec4 source = flixel_texture2D(bitmap, uv);
            vec3 ink = clamp(source.rgb / max(source.a,0.0001),0.0,1.0);
            float rim = texture2D(altMask, uv).a;
            vec3 lit = ink + ink * (lampTint - vec3(1.0)) * (1.0 - ink * 0.65);
            gl_FragColor = vec4(clamp(mix(lit,vec3(0.875,0.937,0.235),rim*0.42),0.0,1.0)*source.a,source.a);
        }
    ')
    public function new(mask:openfl.display.BitmapData, lamp:Array<Float>) {
        super('Serein Tank Mask');
        altMask.input = mask;
        lampTint.value = lamp;
    }
}
