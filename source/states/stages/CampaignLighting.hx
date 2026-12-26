package states.stages;

import objects.Character;
import shaders.ErrorHandledShader;

/** Character illumination presets for Serein's built-in stage variants. */
class CampaignLighting extends BaseStage {
    final lamp:Array<Float>;
    var effect:CampaignLightShader;

    public function new(stageId:String) {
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
        if (eventName == 'Change Character') createPost();
    }

    override public function destroy():Void {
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
