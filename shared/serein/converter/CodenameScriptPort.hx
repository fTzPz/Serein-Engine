package serein.converter;
using StringTools;

typedef ScriptPortResult = {var safe:Bool; var lua:String; var reason:String; var notes:Array<String>;}

/**
 * Strict, auditable allow-list. Arbitrary Codename HScript is never executed.
 * Only simple callbacks containing literal trace("message") are translated.
 */
class CodenameScriptPort
{
    public static function convert(source:String):ScriptPortResult
    {
        if (source == null || source.length > 1024*1024)
            return {safe:false,lua:'',reason:'Script empty or exceeds 1 MiB.',notes:[]};
        var callbacks = ['create'=>'onCreate', 'postCreate'=>'onCreatePost',
            'update'=>'onUpdate', 'postUpdate'=>'onUpdatePost',
            'beatHit'=>'onBeatHit', 'stepHit'=>'onStepHit'];
        var opening = ~/^\s*function\s+([A-Za-z][A-Za-z0-9_]*)\s*\(([^)]*)\)\s*\{\s*$/;
        var traceLine = ~/^\s*trace\((["'])(.*?)\1\)\s*;\s*$/;
        var lines = source.replace('\r\n','\n').split('\n');
        var out = ['-- Converted by Serein from a verified-safe HScript subset.'];
        var inside = false, functions = 0, messages = 0, reason = '';
        for (i in 0...lines.length)
        {
            var line = lines[i].trim();
            if (line == '' || line.startsWith('//')) continue;
            if (!inside && opening.match(line))
            {
                var name = opening.matched(1), args = opening.matched(2).trim();
                if (!callbacks.exists(name) || (args != '' && args != 'elapsed') ||
                    ((name == 'update' || name == 'postUpdate') != (args == 'elapsed'))) {
                    reason='Unsupported callback signature at line '+(i+1);break;
                }
                out.push('function '+callbacks.get(name)+'('+args+')');
                inside=true;functions++;continue;
            }
            if (inside && line == '}') {out.push('end');inside=false;continue;}
            if (inside && traceLine.match(line)) {
                var quote=traceLine.matched(1), body=traceLine.matched(2);
                if (body.indexOf('\\\\')>=0 || body.indexOf(quote)>=0 || body.indexOf(String.fromCharCode(36)+'{')>=0) {
                    reason='Escaping/interpolation needs manual work on line '+(i+1);break;
                }
                out.push('    debugPrint('+quote+body+quote+')');messages++;continue;
            }
            reason='HScript operation not on the safe allow-list at line '+(i+1);
            break;
        }
        if (inside && reason=='') reason='Unclosed function.';
        if (functions==0 && reason=='') reason='No supported callbacks found.';
        if (reason!='') return {safe:false,lua:'',reason:reason,notes:['Original preserved for manual port.']};
        return {safe:true,lua:out.join('\n')+'\n',reason:'',
            notes:['Converted '+functions+' callback(s), '+messages+' literal message(s).']};
    }
}
