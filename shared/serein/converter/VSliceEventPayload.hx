package serein.converter;

typedef SpriteShaderCue = {
    var shader:String;
    var uniforms:Map<String, Float>;
}

/** Validated payloads shared by chart import, editor-authored events and gameplay. */
class VSliceEventPayload {
    static final focusDecimal = ~/^[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$/;

    public static function number(v:Dynamic, fallback:Float):Null<Float> {
        if(v==null)return fallback;
        if(!Std.isOfType(v,Int)&&!Std.isOfType(v,Float))return null;
        var n:Float=v;
        return Math.isFinite(n)?n:null;
    }
    public static function object(v:Dynamic):Bool
        return v!=null&&Reflect.isObject(v)&&!Std.isOfType(v,String)&&!Std.isOfType(v,Array);

    // Some camera editor exports write numeric fields as text.
    static function focusNumber(value:Dynamic, fallback:Float):Null<Float> {
        if (Std.isOfType(value, String)) {
            var text = StringTools.trim(cast value);
            if (!focusDecimal.match(text)) return null;
            value = Std.parseFloat(text);
        }
        return number(value, fallback);
    }

    public static function ease(v:Dynamic,fallback:String):Null<String> {
        var e:String=v.ease==null?fallback:Std.isOfType(v.ease,String)?v.ease:'';
        if(e=='CLASSIC'||e=='INSTANT'||e=='linear')return e;
        var dir:String=v.easeDir==null?'In':Std.isOfType(v.easeDir,String)?v.easeDir:'';
        for(base in ['sine','quad','cube','quart','quint','expo','smoothStep','smootherStep','elastic','back','bounce','circ'])
            for(d in ['In','Out','InOut'])if(e==base+d||(e==base&&dir==d))return base+d;
        return null;
    }
    public static function focus(v:Dynamic):Dynamic {
        if(v==null)v={};
        else if(!object(v))v={char:v};
        for(field in Reflect.fields(v))
            if(!['char','x','y','duration','ease','easeDir'].contains(field))return null;
        var target=focusNumber(v.char,0),x=focusNumber(v.x,0),y=focusNumber(v.y,0),duration=focusNumber(v.duration,4),e=ease(v,'CLASSIC');
        if(target==null||target!=Math.floor(target)||target < -1||target>2||x==null||y==null||duration==null||duration<0||e==null)return null;
        return {char:Std.int(target),x:x,y:y,duration:duration,ease:e};
    }
    public static function zoom(v:Dynamic):Dynamic {
        if(!object(v))return null;
        var z=number(v.zoom,1),d=number(v.duration,4),e=ease(v,'linear');
        var wx=number(v.widescreenScaleX,0),wy=number(v.widescreenScaleY,0);
        var mode=v.mode==null?'direct':v.mode;
        if(z==null||z<=0||d==null||d<0||e==null||e=='CLASSIC'||wx==null||wy==null||(mode!='direct'&&mode!='stage'))return null;
        return {zoom:z,duration:d,ease:e,mode:mode,widescreenScaleX:wx,widescreenScaleY:wy};
    }
    public static function scroll(v:Dynamic):Dynamic {
        if(!object(v))return null;
        var s=number(v.scroll,1),d=number(v.duration,4),e=ease(v,'linear');
        if(s==null||s<=0||d==null||d<0||e==null||e=='CLASSIC'||(v.strumline!=null&&!['both','player','opponent'].contains(v.strumline))||
           (v.useStart!=null&&!Std.isOfType(v.useStart,Bool))||
           (v.absolute!=null&&!Std.isOfType(v.absolute,Bool)))return null;
        var start = number(v.startScroll,1);
        if(v.useStart==true && (start==null || start<=0))return null;
        return {scroll:s,duration:d,ease:e,absolute:v.absolute==true,strumline:v.strumline==null?'both':v.strumline,
            useStart:v.useStart==true,startScroll:v.useStart==true?start:null};
    }
    public static function velocity(v:Dynamic):Dynamic {
        if (!object(v)) return null;
        for (field in Reflect.fields(v)) {
            if (!['velocity', 'duration', 'ease', 'easeDir', 'strumline', 'useStart', 'startVelocity'].contains(field)) return null;
        }
        var target = number(v.velocity, 1);
        var duration = number(v.duration, 4);
        var easing = ease(v, 'linear');
        var line = v.strumline == null ? 'both' : v.strumline;
        if (target == null || duration == null || duration < 0 || easing == null || easing == 'CLASSIC'
            || !['both', 'player', 'opponent'].contains(line) || (v.useStart != null && !Std.isOfType(v.useStart, Bool))) return null;
        if (v.useStart == true && v.startVelocity != null && number(v.startVelocity, 1) == null) return null;
        return {velocity: target, duration: duration, ease: easing, strumline: line,
            useStart: v.useStart == true, startVelocity: v.useStart == true ? v.startVelocity : null};
    }
    public static function once(v:Dynamic):Dynamic {
        var game:Null<Float>, hud:Null<Float>;
        if (object(v)) {
            for (key in Reflect.fields(v)) if (key!='camGame' && key!='camHUD') return null;
            game = focusNumber(v.camGame,0);
            hud = focusNumber(v.camHUD,0);
        } else {
            game = focusNumber(v,1);
            hud = game;
        }
        if (game==null || hud==null || game<0 || hud<0) return null;
        return {camGame:game,camHUD:hud};
    }

    public static function custom(value:Dynamic):Dynamic {
        if (customName(value)==null) return null;
        var offset = focusNumber(value.offset,0), duration = focusNumber(value.duration,0);
        if (offset==null || duration==null || duration<0) return null;
        var timing:Dynamic = {ease:value.ease,easeDir:value.easeDir == null ? 'InOut' : value.easeDir};
        var easing = ease(timing,'linear');
        if (easing==null || easing=='CLASSIC') return null;
        return {offset:offset,duration:duration,ease:easing};
    }

    public static function bop(v:Dynamic):Dynamic {
        if(v==null)v={};
        if(!object(v))return null;
        var rate=number(v.rate,4),intensity=number(v.intensity,1),offset=number(v.offset,0);
        if(rate==null||rate<0||intensity==null||intensity<0||offset==null)return null;
        return {rate:rate,intensity:intensity,offset:offset};
    }
    /** Original camera bopping is step-based, including fractional beat rates. */
    public static function bopDue(step:Int, rate:Float, offset:Float):Bool {
        if(step<0||!Math.isFinite(rate)||!Math.isFinite(offset)||rate<=0)return false;
        var phase=(step+offset*4)%(rate*4);
        return Math.abs(phase)<0.000001;
    }
    /** Keep icon transforms separate from the beat animation multiplier. */
    public static function healthIcon(v:Dynamic):Dynamic {
        if(v==null)v={};
        if(!object(v))return null;
        var char=number(v.char,0),scale=number(v.scale,1),x=number(v.offsetX,0),y=number(v.offsetY,0);
        var id=v.id==null?'face':v.id;
        if((char!=0&&char!=1)||!Std.isOfType(id,String)||id==''||scale==null||scale<=0||x==null||y==null||
            (v.shouldBop!=null&&!Std.isOfType(v.shouldBop,Bool))||
            (v.flipX!=null&&!Std.isOfType(v.flipX,Bool))||(v.isPixel!=null&&!Std.isOfType(v.isPixel,Bool)))return null;
        if(!~/^[a-zA-Z0-9_-]+$/.match(id))return null;
        return {char:Std.int(char),id:id,flipX:v.flipX==true,isPixel:v.isPixel==true,
            scale:scale,offsetX:x,offsetY:y,shouldBop:v.shouldBop!=false};
    }
    public static function target(v:Dynamic):Null<String> {
        if(v==null)v='boyfriend';
        if(!Std.isOfType(v,String))return null;
        return switch((cast v:String).toLowerCase()){case 'bf','boyfriend','player':'BF';case 'dad','opponent':'Dad';case 'gf','girlfriend':'GF';default:null;};
    }
    public static function dance(v:Dynamic):Dynamic {
        if(!object(v))return null;
        var who=target(v.target),rate=number(v.rate,1);
        if (who==null && Std.isOfType(v.target,String) && StringTools.trim(v.target)!='') who=v.target;
        if(who==null||rate==null||rate<1||rate!=Math.floor(rate)||rate>2147483647)return null;
        return {target:who,rate:Std.int(rate)};
    }

    public static function customName(value:Dynamic):Null<String> {
        if (!object(value) || !Std.isOfType(value.name, String) || StringTools.trim(value.name) == '') return null;
        return value.name;
    }

    public static function spriteShader(value:String):Null<SpriteShaderCue> {
        try {
            var cue:Dynamic = haxe.Json.parse(value);
            if (!object(cue) || !Std.isOfType(cue.shader, String)
                || !~/^[A-Za-z0-9_-]+(?:\/[A-Za-z0-9_-]+)*$/.match(cue.shader)) return null;
            var uniforms:Map<String, Float> = [];
            if (cue.uniforms != null) {
                if (!object(cue.uniforms)) return null;
                for (key in Reflect.fields(cue.uniforms)) {
                    var raw = Reflect.field(cue.uniforms, key);
                    var v = number(raw, 0);
                    if (raw == null || v == null || !~/^[A-Za-z_][A-Za-z0-9_]*$/.match(key)) return null;
                    uniforms.set(key, v);
                }
            }
            return {shader: cue.shader, uniforms: uniforms};
        } catch (_:Dynamic) return null;
    }
    public static function parse(s:String,kind:String):Dynamic {
        try {
            var v:Dynamic=haxe.Json.parse(s);
            return switch(kind){case 'focus':focus(v);case 'zoom':zoom(v);case 'scroll':scroll(v);case 'velocity':velocity(v);case 'once':once(v);case 'bop':bop(v);case 'dance':dance(v);case 'healthIcon':healthIcon(v);default:null;};
        } catch(e:Dynamic) return null;
    }
    public static function fraction(now:Float,start:Float,duration:Float):Float
        return duration<=0?1:Math.max(0,Math.min(1,(now-start)/duration));
}
