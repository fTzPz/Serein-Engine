package serein.converter;

using StringTools;

typedef CodenameStagePort = {
    var data:Dynamic;
    var script:String;
    var warnings:Array<String>;
}
typedef CodenameCharacterPort = {
    var data:Dynamic;
    var warnings:Array<String>;
}

/** Codename XML -> Psych data and a conservative Lua stage renderer. 
    Never evaluates XML scripts, expressions or property setters.
    Complex stage objects are flagged for manual review. */
class CodenameXmlPort
{
    static function root(source:String, expected:String):Xml
    {
        if(source==null || source.length>1024*1024)throw 'XML is missing or exceeds 1 MiB.';
        if(source.indexOf('<!ENTITY')>=0 || source.indexOf('SYSTEM "')>=0 ||
            source.indexOf('PUBLIC "')>=0)
            throw 'External XML entities and DTD declarations are not supported.';
        // Codename XML commonly starts with a plain <!DOCTYPE codename-engine-character>.
        // Allow only a simple identifier declaration, never external subsets/entities.
        var cleaned=source.trim();
        if(cleaned.startsWith('<!DOCTYPE ')) {
            var close=cleaned.indexOf('>');
            if(close<11 || close>128)throw 'Unsupported Codename XML DOCTYPE.';
            var identifier=cleaned.substr(10,close-10).trim();
            if(!~/^[A-Za-z0-9_-]+$/.match(identifier))
                throw 'Unsafe or unsupported XML DOCTYPE identifier.';
            source=cleaned.substr(close+1);
        }
        if(source.indexOf('<!DOCTYPE')>=0)throw 'Nested or external XML DOCTYPE is not supported.';
        var doc=Xml.parse(source).firstElement();
        if(doc==null||doc.nodeName!=expected)throw 'Expected <'+expected+'> XML root.';
        return doc;
    }
    static function str(node:Xml,key:String,fallback:String=''):String
    {
        var value=node.get(key);return value==null?fallback:value;
    }
    static function numeric(node:Xml,key:String,fallback:Float=0):Float
    {
        var text=node.get(key);if(text==null||text=='')return fallback;
        var value=Std.parseFloat(text);
        if(!Math.isFinite(value))throw 'Invalid '+key+' value: '+text;
        return value;
    }
    static function boolean(node:Xml,key:String,fallback:Bool=false):Bool
    {
        var text=node.get(key);if(text==null)return fallback;
        if(text!='true'&&text!='false')throw 'Invalid boolean '+key;
        return text=='true';
    }
    static function lua(text:String):String
    {
        if(text.indexOf('\n')>=0 || text.indexOf('\r')>=0)throw 'Lua string contains newline.';
        return "'" + text.replace('\\','\\\\').replace("'","\\'") + "'";
    }
    static function col(text:String):Array<Int>
    {
        var clean=text.replace('#','');
        if(!~/^[0-9a-fA-F]{6}$/.match(clean))return [255,255,255];
        var n=Std.parseInt('0x'+clean);
        return [(n>>16)&255,(n>>8)&255,n&255];
    }
    static function indices(text:String):Array<Int>
    {
        var result:Array<Int>=[];
        if(text==null||text.trim()=='')return result;
        for(token in text.split(',')) {
            var part=token.trim(),range=part.split('..');
            if(range.length==2) {
                var a=Std.parseInt(range[0]),b=Std.parseInt(range[1]);
                if(a==null||b==null||a<0||b<0||Math.abs(b-a)>300)
                    throw 'Invalid animation frame range: '+part;
                var n=a,step=a<=b?1:-1;
                while(true) {result.push(n);if(n==b)break;n+=step;}
            } else {
                var n=Std.parseInt(part);
                if(n==null||n<0)throw 'Invalid frame index: '+part;
                result.push(n);
            }
        }
        return result;
    }

    public static function character(xml:String,id:String):CodenameCharacterPort
    {
        var element=root(xml,'character'),warnings:Array<String>=[];
        var image=str(element,'sprite',id);
        image=ModArchive.safe(image.replace('\\','/'));
        if(image.startsWith('images/')) image=image.substr(7);
        if(!image.startsWith('characters/'))image='characters/'+image;
        var anims:Array<Dynamic>=[];
        for(node in element.elements())
        {
            if(node.nodeName!='anim') {warnings.push('Unmapped character XML node <'+node.nodeName+'>.');continue;}
            var animName=str(node,'name'),prefix=str(node,'anim');
            if(animName==''||prefix=='')throw 'Character animation is missing name or anim prefix.';
            var frames=indices(str(node,'indices'));
            anims.push({anim:animName,name:prefix,fps:numeric(node,'fps',24),
                loop:boolean(node,'loop'),indices:frames,
                offsets:[numeric(node,'x'),numeric(node,'y')]});
            if(node.get('forced')!=null || node.get('type')!=null)
                warnings.push('Animation '+animName+': forced/type flags need gameplay validation.');
        }
        if(anims.length==0)throw 'Character XML has no animation entries.';
        var result:Dynamic={image:image,animations:anims,
            position:[numeric(element,'x'),numeric(element,'y')],
            camera_position:[numeric(element,'camx'),numeric(element,'camy')],
            scale:numeric(element,'scale',1),sing_duration:numeric(element,'holdTime',4),
            flip_x:boolean(element,'flipX'),no_antialiasing:!boolean(element,'antialiasing',true),
            healthicon:str(element,'icon',id),healthbar_colors:col(str(element,'color','#FFFFFF')),
            vocals_file:''};
        if(element.get('gameOverChar')!=null)
            warnings.push('gameOverChar needs an explicit target-version script/setting.');
        warnings.push('Character placement and singing offsets need visual gameplay review.');
        return {data:result,warnings:warnings};
    }

    public static function stage(xml:String,id:String):CodenameStagePort
    {
        var element=root(xml,'stage'),warnings:Array<String>=[];
        var folder=str(element,'folder','').replace('\\','/');
        while(folder.endsWith('/'))folder=folder.substr(0,folder.length-1);
        if(folder!='')folder=ModArchive.safe(folder);
        var zoom=numeric(element,'zoom',1);
        var data:Dynamic={
            directory:'',defaultZoom:zoom,isPixelStage:false,stageUI:'normal',
            boyfriend:[0,0],girlfriend:[0,0],opponent:[0,0],
            camera_boyfriend:[0,0],camera_girlfriend:[0,0],camera_opponent:[0,0]
        };
        var code:Array<String>=['-- Serein / Codename stage '+id,
            '-- Static rendering only. Review stage script, ratings, camera and custom character poses.',
            'function onCreate()'];
        var count=0;
        for(node in element.elements())
        {
            var tag=node.nodeName;
            if(['boyfriend','bf','player','girlfriend','gf','dad','opponent'].contains(tag))
            {
                var key=switch(tag) {
                    case 'bf' | 'boyfriend' | 'player':'boyfriend';
                    case 'girlfriend' | 'gf':'girlfriend';
                    default:'opponent';
                };
                Reflect.setField(data,key,[numeric(node,'x'),numeric(node,'y')]);
                Reflect.setField(data,'camera_'+key,[numeric(node,'camxoffset'),numeric(node,'camyoffset')]);
                continue;
            }
            if(tag=='ratings'||tag=='combo') {
                warnings.push('Ratings/combo screen offset requires a Psych HUD script.');
                continue;
            }
            if(tag=='character'||tag=='char') {
                warnings.push('Custom pose '+str(node,'name')+' needs character setup and stage HScript adaptation.');
                continue;
            }
            if(tag!='sprite'&&tag!='spr'&&tag!='sparrow') {
                warnings.push('Unmapped stage node <'+tag+'>.');continue;
            }
            var path=str(node,'sprite'),name=str(node,'name');
            if(path==''||name=='') {
                warnings.push('Sprite without name/path skipped.');continue;
            }
            path=path.replace('\\','/');
            if(path.startsWith('images/'))path=path.substr(7);
            if(folder!='' && !path.startsWith(folder+'/'))path=folder+'/'+path;
            path=ModArchive.safe(path);
            // Generate collision-safe Lua object tags, not raw user-controlled Lua code.
            var tagName='sereinStage'+Std.string(count++);
            var anims:Array<Xml>=[];
            for(child in node.elements()) {
                if(child.nodeName=='anim')anims.push(child);
                else warnings.push('Child node <'+child.nodeName+'> of '+name+' needs manual setup.');
            }
            var x=numeric(node,'x'),y=numeric(node,'y');
            if(anims.length>0)
                code.push('    makeAnimatedLuaSprite('+lua(tagName)+','+lua(path)+','+x+','+y+')');
            else
                code.push('    makeLuaSprite('+lua(tagName)+','+lua(path)+','+x+','+y+')');
            var scale=numeric(node,'scale',1),scaleX=numeric(node,'scalex',scale),scaleY=numeric(node,'scaley',scale);
            if(scaleX!=1 || scaleY!=1)
                code.push('    scaleObject('+lua(tagName)+','+scaleX+','+scaleY+')');
            var scroll=numeric(node,'scroll',1),sx=numeric(node,'scrollx',scroll),sy=numeric(node,'scrolly',scroll);
            code.push('    setScrollFactor('+lua(tagName)+','+sx+','+sy+')');
            var alpha=numeric(node,'alpha',1);
            if(alpha!=1)code.push('    setProperty('+lua(tagName+'.alpha')+','+alpha+')');
            if(node.get('flipx')!=null)
                code.push('    setProperty('+lua(tagName+'.flipX')+','+(boolean(node,'flipx')?'true':'false')+')');
            if(node.get('angle')!=null)
                code.push('    setProperty('+lua(tagName+'.angle')+','+numeric(node,'angle')+')');
            if(anims.length>0)
            {
                for(anim in anims) {
                    var aName=str(anim,'name'),prefix=str(anim,'anim');
                    if(aName==''||prefix=='')throw 'Stage sprite animation missing name or prefix.';
                    if(anim.get('indices')!=null)
                        warnings.push(name+': frame indices require a specialized animation adapter.');
                    code.push('    addAnimationByPrefix('+lua(tagName)+','+lua(aName)+','+
                        lua(prefix)+','+numeric(anim,'fps',24)+','+(boolean(anim,'loop')?'true':'false')+')');
                }
                code.push('    objectPlayAnimation('+lua(tagName)+','+lua(str(anims[0],'name'))+',true)');
            }
            code.push('    addLuaSprite('+lua(tagName)+',false)');
            if(node.get('zoomfactor')!=null || node.get('skewx')!=null || node.get('skewy')!=null ||
               node.get('type')!=null || node.get('beatInterval')!=null)
                warnings.push(name+': advanced zoom/skew/beat/type properties are not automatically reproduced.');
        }
        code.push('end');
        warnings.push('Original XML is preserved; custom script and camera effects require runtime review.');
        return {data:data,script:code.join('\n')+'\n',warnings:warnings};
    }
}
