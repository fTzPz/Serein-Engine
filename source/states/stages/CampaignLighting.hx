package states.stages;

import objects.Character;
import shaders.ErrorHandledShader;

/** Character illumination presets for Serein's built-in stage variants. */
class CampaignLighting extends BaseStage {
    final lamp:Array<Float>;
    final effect:CampaignLightShader;

    public function new(stageId:String) {
        lamp = switch (stageId) {
            case 'mainStageErect', 'mallXmasErect': [1.06, 0.94, 1.09];
            case 'tankmanBattlefieldErect', 'limoRideErect': [1.13, 1.00, 0.84];
            case 'phillyStreetsErect', 'phillyTrainErect': [0.94, 1.07, 1.14];
            default: [0.93, 0.94, 1.13];
        };
        effect = new CampaignLightShader(lamp);
        super();
    }

    override function createPost():Void {
        apply(boyfriend);
        apply(dad);
        apply(gf);
    }

    override function eventCalled(eventName:String, value1:String, value2:String, numeric1:Null<Float>, numeric2:Null<Float>, time:Float):Void {
        if (eventName == 'Change Character') createPost();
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
            vec3 color = source.rgb * lampColor + source.a * vec3(0.018, 0.016, 0.024);
            gl_FragColor = vec4(min(vec3(source.a), color), source.a);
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
