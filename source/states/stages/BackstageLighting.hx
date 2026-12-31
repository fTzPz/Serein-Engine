package states.stages;

import objects.Character;
import shaders.ErrorHandledShader;

/** Backstage illumination; only touches the stage's own props and unshaded actors. */
class BackstageLighting extends BaseStage
{
    var effects:Array<BackstageActorShader> = [];
    var owners:Array<Character> = [null, null, null];
    var current:Array<Float> = [0.42, 0.72, 0.47];
    var target:Array<Float> = [0.42, 0.72, 0.47];
    var transition:Float = 0.24;
    var ready:Bool = false;
    var pulse:Float = 0;
    var spotlight:Bool = false;
    var reduced:Bool = false;
    final palettes:Array<Array<Float>> = [[0.83, 0.78, 1.06], [1.12, 0.99, 0.86], [1.07, 0.83, 0.93]];

    override function createPost():Void
    {
        if (!ready)
        {
            reduced = ClientPrefs.data.lowQuality;
            if (ClientPrefs.data.shaders)
                for (i in 0...3) effects.push(new BackstageActorShader());
            ready = true;
        }
        applyLights();
    }

    override function eventCalled(eventName:String, value1:String, value2:String, numeric1:Null<Float>, numeric2:Null<Float>, time:Float):Void
    {
        switch (eventName)
        {
            case 'Serein Backstage Light':
                var duration = Std.parseFloat(value2);
                transition = Math.isFinite(duration) ? Math.max(0.06, Math.min(3, duration)) : 0.24;
                select(value1 == null ? 'ambient' : value1.trim().toLowerCase());
            case 'Dadbattle Spotlight':
                var mode = numeric1 == null ? 0 : Math.round(numeric1);
                spotlight = mode >= 1 && mode <= 3;
                transition = 0.20;
                switch (mode)
                {
                    case 1, 2: select('dad');
                    case 3: select('bf');
                    default: select('ambient');
                }
            case 'Change Character':
                if (ready) applyLights();
        }
    }

    function select(mode:String):Void
    {
        target = switch (mode)
        {
            case 'dad': [0.97, 0.56, 0.46];
            case 'bf': [0.47, 0.99, 0.51];
            case 'gf': [0.50, 0.59, 0.91];
            case 'all': [0.90, 0.96, 0.85];
            case 'dim': [0.36, 0.44, 0.39];
            default: [0.42, 0.72, 0.47];
        };
    }

    override public function update(elapsed:Float):Void
    {
        super.update(elapsed);
        if (!ready || paused || !Math.isFinite(elapsed) || elapsed <= 0) return;
        var blend = 1 - Math.exp(-elapsed * 3 / transition);
        for (i in 0...3) current[i] += (target[i] - current[i]) * blend;
        pulse *= Math.exp(-elapsed * 10);
        applyLights();
    }

    override function beatHit():Void
    {
        if (!reduced && ClientPrefs.data.flashing) pulse = spotlight ? 0.08 : 0.035;
    }

    function detach(index:Int):Void
    {
        var actor = owners[index];
        var effect = effects[index];
        if (actor != null && actor.shader == effect) actor.shader = null;
        owners[index] = null;
    }

    function applyLights():Void
    {
        var actors:Array<Character> = [dad, boyfriend, gf];
        for (i in 0...actors.length)
        {
            var actor = actors[i];
            if (i >= effects.length) continue;
            var effect = effects[i];
            if (owners[i] != actor || effect.failed || !ClientPrefs.data.shaders) detach(i);
            if (actor == null || effect.failed || !ClientPrefs.data.shaders) continue;
            if (actor.shader != null && actor.shader != effect) continue;
            var strength = Math.min(1, current[i] + pulse);
            var ambient = 0.57 + strength * 0.43;
            var p = palettes[i];
            var rgb = effect.lampColor.value;
            var red = ambient * p[0];
            var green = ambient * p[1];
            var blue = ambient * p[2];
            if (Math.abs(rgb[0] - red) > 0.001 || Math.abs(rgb[1] - green) > 0.001 || Math.abs(rgb[2] - blue) > 0.001)
                effect.lampColor.value = [red, green, blue];
            if (actor.shader == null)
            {
                owners[i] = actor;
                effect.onError = function(_) detach(i);
                actor.shader = effect;
            }
        }
        setAlpha('orangeLight', 0.32 + current[1] * 0.38 + pulse);
        setAlpha('lightAbove', 0.36 + current[1] * 0.54 + pulse);
        setAlpha('brightLightSmall', 0.35 + current[1] * 0.45);
        setAlpha('lightgreen', 0.42 + current[0] * 0.35);
        setAlpha('lightred', 0.42 + current[0] * 0.35);
    }

    function setAlpha(name:String, value:Float):Void
    {
        var sprite:FlxSprite = cast getStageObject(name);
        if (sprite != null) sprite.alpha = Math.max(0, Math.min(1, value));
    }

    override public function destroy():Void
    {
        ready = false;
        for (i in 0...effects.length) detach(i);
        effects = [];
        super.destroy();
    }
}

private class BackstageActorShader extends ErrorHandledShader
{
    @:glFragmentSource('
        #pragma header
        uniform vec3 lampColor;
        void main() {
            vec4 source = flixel_texture2D(bitmap, openfl_TextureCoordv);
            // Preserve premultiplied alpha and the original black ink.
            vec3 rgb = clamp(source.rgb * lampColor, vec3(0.0), vec3(source.a));
            gl_FragColor = vec4(rgb, source.a);
        }
    ')
    public function new()
    {
        super('Serein Backstage Actor Light');
        lampColor.value = [1.0, 1.0, 1.0];
    }
}
