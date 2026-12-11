package serein.converter;

typedef StageCueAction = {var event:String; var target:String; var value:String;}

/** Data-only bindings for chart CustomEvent payloads. Stage authors select the actions. */
class StageCueBindings {
    final bindings:Map<String, Array<Dynamic>> = [];

    public function new(raw:Dynamic) {
        if (!VSliceEventPayload.object(raw)) throw 'Stage cues must be an object.';
        for (name in Reflect.fields(raw)) {
            var cues:Dynamic = Reflect.field(raw, name);
            if (!Std.isOfType(cues, Array)) throw 'Expected an array of stage actions for ' + name;
            for (cue in (cast cues:Array<Dynamic>)) {
                if (!VSliceEventPayload.object(cue) || !Std.isOfType(cue.target, String) || cue.target == ''
                    || !['opacity', 'animation', 'characterAnimation', 'shader', 'color', 'flash', 'sound'].contains(cue.type))
                    throw 'Invalid stage action for ' + name;
                if (cue.when != null && (!VSliceEventPayload.object(cue.when) || !Std.isOfType(cue.when.param, String)
                    || !Reflect.hasField(cue.when, 'equals'))) throw 'Invalid stage action condition for ' + name;
            }
            bindings.set(name, cues);
        }
    }

    public function resolve(name:String, payload:Dynamic):Array<StageCueAction> {
        var binding = bindings.get(name);
        if (binding == null) return [];
        var params:Map<String, Dynamic> = [];
        for (param in ModContent.list(payload.params))
            if (VSliceEventPayload.object(param) && Std.isOfType(param.name, String)) params.set(param.name, param.value);

        function value(expression:Dynamic):Dynamic {
            if (!VSliceEventPayload.object(expression) || !Std.isOfType(expression.param, String)) return expression;
            var current = params.get(expression.param);
            if (Std.isOfType(current, String) && Std.isOfType(expression.index, Int)) {
                var parts = (cast current:String).split(',');
                var index:Int = expression.index;
                return index >= 0 && index < parts.length ? StringTools.trim(parts[index]) : null;
            }
            return current;
        }
        var actions:Array<StageCueAction> = [];
        for (cue in binding) {
            if (cue.when != null) {
                var actual = value(cue.when);
                if (actual == null || Std.string(actual) != Std.string(cue.when.equals)) continue;
            }
            switch (cue.type) {
                case 'opacity':
                    var alpha = numeric(value(cue.value));
                    if (alpha == null || alpha < 0 || alpha > 1) continue;
                    var seconds = numeric(payload.duration) ?? 0;
                    var ease = VSliceEventPayload.ease(payload, 'linear') ?? 'linear';
                    actions.push({event:'Set Stage Opacity', target:cue.target, value:haxe.Json.stringify({alpha:alpha, seconds:Math.max(0, Math.min(60, seconds)), ease:ease})});
                case 'animation':
                    var animation = value(cue.value);
                    if (Std.isOfType(animation, String) && animation != '')
                        actions.push({event:'Play Stage Animation', target:cue.target, value:animation});
                case 'characterAnimation':
                    var actor = VSliceEventPayload.target(cue.target), animation = value(cue.value);
                    if (actor != null && Std.isOfType(animation, String) && animation != '')
                        actions.push({event:'V-Slice Play Animation', target:animation, value:actor + ',' + (cue.force == true ? 'true' : 'false')});
                case 'color':
                    var tint = color(value(cue.value));
                    if (tint != null) actions.push({event:'Set Stage Color', target:cue.target, value:tint});
                case 'flash':
                    var tint = color(value(cue.value));
                    var duration = numeric(value(cue.duration)) ?? numeric(payload.duration) ?? 0.25;
                    if (cue.target == 'game' && tint != null && duration > 0 && duration <= 5)
                        actions.push({event:'Flash Stage Camera', target:tint, value:Std.string(duration)});
                case 'sound':
                    var volume = numeric(value(cue.value)) ?? 1;
                    if (volume >= 0 && volume <= 1 && ~/^[A-Za-z0-9_-]+(?:\/[A-Za-z0-9_-]+)*$/.match(cue.target))
                        actions.push({event:'Play Sound', target:cue.target, value:Std.string(volume)});
                case 'shader':
                    var uniforms:Dynamic = {};
                    if (cue.uniforms != null && !VSliceEventPayload.object(cue.uniforms)) continue;
                    for (key in (cue.uniforms == null ? [] : Reflect.fields(cue.uniforms))) {
                        var amount = numeric(value(Reflect.field(cue.uniforms, key)));
                        if (amount != null) Reflect.setField(uniforms, key, amount);
                    }
                    var text = haxe.Json.stringify({shader:cue.shader, uniforms:uniforms});
                    if (VSliceEventPayload.spriteShader(text) != null)
                        actions.push({event:'Set Sprite Shader', target:cue.target, value:text});
            }
        }
        return actions;
    }

    public static function color(value:Dynamic):Null<String> {
        if (!Std.isOfType(value, String)) return null;
        var text = StringTools.trim(cast value);
        if (!~/^(?:#[0-9a-f]{6}|0x(?:[0-9a-f]{6}|[0-9a-f]{8}))$/i.match(text)) return null;
        return '#' + text.substr(text.length - 6);
    }

    static function numeric(value:Dynamic):Null<Float> {
        if (value == true || value == 'true') return 1;
        if (value == false || value == 'false') return 0;
        if (Std.isOfType(value, String)) {
            var text = StringTools.trim(cast value);
            if (!~/^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?$/.match(text)) return null;
            value = Std.parseFloat(text);
        }
        return value == null ? null : VSliceEventPayload.number(value, 0);
    }
}
