package serein.converter;

import haxe.Json;
using StringTools;

/** V-Slice -> Serein data mapping. Sparrow placement formulas adapted from
 * BrenninhoTools/V-Converter v0.0.2 (MIT); see licenses/V-Converter-MIT.txt.
 * Executable HScript is reported for a manual port.
 */
class ModContent {
    public static function list(v:Dynamic):Array<Dynamic> return Std.isOfType(v,Array)?cast v:[];
    public static function text(v:Dynamic,fallback:String=''):String return Std.isOfType(v,String)?v:fallback;
    public static function number(v:Dynamic,fallback:Float=0):Float {
        if(v==null)return fallback;
        if(!Std.isOfType(v,Int)&&!Std.isOfType(v,Float))throw 'Expected numeric value.';
        var n:Float=v;if(!Math.isFinite(n))throw 'Non-finite numeric value.';return n;
    }
    public static function pair(v:Dynamic,x:Float=0,y:Float=0):Array<Float> {
        if(v==null)return [x,y];
        if(Std.isOfType(v,Array)){var a=list(v);return [number(a[0],x),number(a[1],number(a[0],y))];}
        var n=number(v);return [n,n];
    }
    public static function image(v:Dynamic):String {
        var s=text(v).replace('\\','/');
        if(s.indexOf(':')>=0)s=s.substr(s.indexOf(':')+1);
        if(s.startsWith('images/'))s=s.substr(7);
        if(s.endsWith('.png'))s=s.substr(0,s.length-4);
        return ModArchive.safe(s);
    }
    static function animName(v:Dynamic):String {var n=text(v);return n.endsWith('-hold')?n.substr(0,n.length-5)+'-loop':n;}
    public static function usesAnimate(raw:Dynamic):Bool {
        return ['animateatlas','multianimateatlas'].contains(text(raw.renderType).toLowerCase());
    }
    public static function character(raw:Dynamic,role:String,atlas:String,warnings:Array<String>):Dynamic {
        var animate=usesAnimate(raw);
        if(!animate && !['sparrow','multisparrow','packer'].contains(text(raw.renderType,'sparrow')))
            throw 'Unsupported character atlas renderer.';
        var path=image(raw.assetPath),anims=list(raw.animations);
        if(anims.length==0)throw 'Character has no animations.';
        for(a in anims) {
            if(a.flipX==true || a.flipY==true)warnings.push('Per-animation flipping needs a manual check.');
        }
        var idle:Dynamic=null;
        for(name in ['danceLeft',text(raw.startingAnimation),'idle']){for(a in anims)if(a.name==name){idle=a;break;}if(idle!=null)break;}
        if(idle==null)idle=anims[0];
        var first:Xml=null,idleFrame:Xml=null;
        if(atlas!=null) {
            var doc:Xml;
            if(raw.renderType=='packer') {
                doc=Xml.createElement('TextureAtlas');
                var linePattern=~/^\s*(.+?)\s*=\s*\d+\s+\d+\s+(\d+)\s+(\d+)\s*$/;
                for(line in atlas.split('\n')) if(linePattern.match(line)) {
                    var frame=Xml.createElement('SubTexture');
                    frame.set('name',linePattern.matched(1));
                    frame.set('width',linePattern.matched(2));
                    frame.set('height',linePattern.matched(3));
                    doc.addChild(frame);
                }
            } else {
                doc=Xml.parse(atlas).firstElement();
                if(doc==null || doc.nodeName!='TextureAtlas')throw 'Invalid Sparrow atlas.';
            }
            var matches:Array<Xml>=[];
            for(frame in doc.elementsNamed('SubTexture')){if(first==null)first=frame;if(frame.get('name')!=null && frame.get('name').startsWith(text(idle.prefix)))matches.push(frame);}
            matches.sort((a,b)->Reflect.compare(a.get('name'),b.get('name')));
            var indices=list(idle.frameIndices),index=indices.length==0?0:Std.int(number(indices[0]));
            if(index>=0&&index<matches.length)idleFrame=matches[index];
        }
        var s=number(raw.scale,1);if(s<=0)throw 'Character scale must be positive.';
        var ax=role=='player'?219.5:role=='gf'?351.5:235.0,ay=role=='gf'?657.0:785.0;
        function dimension(frame:Xml,key:String):Float {
            if(frame==null)return key=='width'?ax*2:ay*2/(1+s);
            var v=frame.get(key=='width'?'frameWidth':'frameHeight');if(v==null)v=frame.get(key);
            var n=Std.parseFloat(v);if(!Math.isFinite(n)||n<=0)throw 'Invalid Sparrow dimensions.';return n;
        }
        if(first==null||idleFrame==null)warnings.push('Frame bounds unavailable; character placement needs a visual check.');
        var w0=dimension(first,'width'),h0=dimension(first,'height'),wi=dimension(idleFrame,'width'),hi=dimension(idleFrame,'height');
        var io=pair(idle.offsets),offset=pair(raw.offsets),camera=pair(raw.cameraOffsets);
        var px=ax-s*wi/2-(1-s)*w0/2-s*(io[0]-offset[0]);
        var py=ay-s*hi-(1-s)*h0/2-s*(io[1]-offset[1]);
        var out:Array<Dynamic>=[];
        for(a in anims) {
            var off=pair(a.offsets);
            var animation:Dynamic={anim:animName(a.name),name:text(a.prefix),fps:number(a.frameRate,24),loop:a.looped==true,
                indices:list(a.frameIndices),offsets:[(off[0]-io[0])*s,(off[1]-io[1])*s]};
            if(animate) {
                var mode=text(a.animType,'framelabel').toLowerCase();
                if(mode!='framelabel' && mode!='symbol')throw 'Unsupported Animate animation type: '+mode;
                animation.atlasAnimType=mode;
            }
            if(text(a.assetPath)!='')animation.atlasPath=image(a.assetPath);
            out.push(animation);
        }
        var interval = serein.timing.DanceBeat.interval(raw.danceEvery);
        if (raw.danceEvery != null && interval == 0) warnings.push('Character danceEvery requires a positive whole beat interval.');
        var icon=Std.isOfType(raw.healthIcon,String)?text(raw.healthIcon):raw.healthIcon==null?'':text(raw.healthIcon.id);
        return {image:path,animations:out,sereinDanceEvery:interval,position:[px,py],camera_position:[(role=='player'?-1:1)*(camera[0]-px+ax-s*w0/2),camera[1]-py+ay-s*h0/2-s*hi/2],
            healthicon:icon,healthbar_colors:role=='player'?[49,176,209]:role=='gf'?[165,0,77]:[175,102,206],
            scale:s,sing_duration:number(raw.singTime,8)/1.1,flip_x:raw.flipX==true,no_antialiasing:raw.isPixel==true,vocals_file:'',_editor_isPlayer:role=='player'};
    }
    public static function stage(raw:Dynamic,warnings:Array<String>):Dynamic {
        if(raw.characters==null)throw 'V-Slice stage needs characters.';
        var objects:Array<Dynamic>=[],index=0,pixel=false;
        var reserved=['gf','gfGroup','dad','dadGroup','boyfriend','boyfriendGroup'];
        var props=list(raw.props);
        var authoredNames=[for(p in props) text(p.name)];
        var assignedNames=new Map<String,Bool>();
        for(p in props) {
            var name=text(p.name),asset=text(p.assetPath),solid=asset.startsWith('#'),animations=list(p.animations);
            if(name=='' || reserved.contains(name) || assignedNames.exists(name)) {
                if(name!='') warnings.push('Stage prop name '+name+' needs a unique tag.');
                do { name='sereinProp'+index++; } while(authoredNames.contains(name)||assignedNames.exists(name));
            }
            assignedNames.set(name,true);
            var renderer=text(p.animType,'sparrow').toLowerCase();
            if(animations.length>0 && !['sparrow','animateatlas','packer'].contains(renderer))throw 'Stage prop needs an unsupported atlas renderer.';
            var pos=pair(p.position),scale=pair(p.scale,1,1),scroll=pair(p.scroll,1,1),out:Dynamic={
                type:solid?'square':animations.length>0?'animatedSprite':'sprite',name:name,x:pos[0],y:pos[1],
                scale:scale,scroll:scroll,alpha:number(p.alpha,1),angle:number(p.angle),color:solid?asset:text(p.color,'FFFFFF'),
                antialiasing:p.isPixel!=true,flipX:p.flipX==true,flipY:p.flipY==true,filters:3};
            if(!solid)out.image=image(asset);
            if(p.hideWith3D==true)out.hideWith3D=true;
            pixel=pixel||p.isPixel==true;
            if(animations.length>0) {
                if(renderer=='animateatlas')out.atlasType='animate';
                out.animations=[for(a in animations){anim:animName(a.name),name:text(a.prefix),fps:number(a.frameRate,24),loop:a.looped==true,indices:list(a.frameIndices),offsets:pair(a.offsets)}];
                out.firstAnimation=animName(p.startingAnimation==null?animations[0].name:p.startingAnimation);
                if(scale[0]!=1||scale[1]!=1)warnings.push('Scaled animated prop '+text(p.name,name)+' needs an offset check.');
            }
            if (number(p.danceEvery)!=0) {
                var interval = serein.timing.DanceBeat.interval(p.danceEvery);
                if (!solid && animations.length > 0 && interval > 0) {
                    out.sereinDanceEvery = interval;
                    var names = [for (a in animations) animName(a.name)];
                    out.sereinAlternate = names.contains('danceLeft') && names.contains('danceRight');
                } else warnings.push('Prop '+name+' needs animations and a positive whole beat interval.');
            }
            if(text(p.blend,'normal')!='normal')warnings.push('Prop '+text(p.name,name)+' blend mode requires manual setup.');
            objects.push({z:number(p.zIndex)*10,order:objects.length,value:out});
        }
        var result:Dynamic={directory:'',defaultZoom:number(raw.cameraZoom,1),isPixelStage:pixel,stageUI:pixel?'pixel':'normal',camera_speed:1};
        if (raw.sereinStageCues != null) {
            new StageCueBindings(raw.sereinStageCues);
            result.stageCues = raw.sereinStageCues;
        }
        if (Std.isOfType(raw.sereinScene3D, String) && StringTools.trim(raw.sereinScene3D) != '')
            result.scene3D = ModArchive.safe(StringTools.trim(raw.sereinScene3D));
        var defs:Array<Dynamic>=[{key:'bf',pos:'boyfriend',cam:'camera_boyfriend',group:'boyfriendGroup',ax:219.5,ay:785.,x:989.5,y:885.,z:300,cx:-100.,cy:-100.},
            {key:'dad',pos:'opponent',cam:'camera_opponent',group:'dadGroup',ax:235.,ay:785.,x:335.,y:885.,z:200,cx:150.,cy:-100.},
            {key:'gf',pos:'girlfriend',cam:'camera_girlfriend',group:'gfGroup',ax:351.5,ay:657.,x:751.5,y:787.,z:100,cx:0.,cy:0.}];
        for(d in defs) {
            var c:Dynamic=Reflect.field(raw.characters,d.key);if(c==null)c={};
            var pos=pair(c.position,d.x,d.y),cam=pair(c.cameraOffsets,d.cx,d.cy);
            Reflect.setField(result,d.pos,[pos[0]-d.ax,pos[1]-d.ay]);Reflect.setField(result,d.cam,[cam[0]-d.cx,cam[1]-d.cy]);
            var hidden=d.key=='gf'&&number(c.alpha,1)<=0;if(d.key=='gf')result.hide_girlfriend=hidden;
            if(!hidden)objects.push({z:number(c.zIndex,d.z)*10+5,order:objects.length,value:{type:d.group}});
            if(number(c.scale,1)!=1 || number(c.alpha,1)!=1&&!hidden || number(c.angle)!=0 || c.scroll!=null)
                warnings.push('Stage character '+d.key+' has transforms requiring manual setup.');
        }
        objects.sort((a,b)->a.z==b.z?Reflect.compare(a.order,b.order):Reflect.compare(a.z,b.z));
        result.objects=[for(o in objects)o.value];return result;
    }
    public static function week(name:String,songs:Array<Dynamic>,difficulties:Array<String>,visible:Bool=true):Dynamic
        return {songs:songs,weekCharacters:['dad','bf','gf'],weekBackground:'stage',weekBefore:'',storyName:name,weekName:name,
            startUnlocked:true,hiddenUntilUnlocked:false,hideStoryMode:!visible,hideFreeplay:false,difficulties:difficulties.join(',')};
    public static function audit(source:String):Array<Dynamic> {
        var issues:Array<Dynamic>=[];var lines=source.replace('\r\n','\n').split('\n');
        for(i in 0...lines.length) {
            var code=lines[i].trim();if(code==''||code.startsWith('//'))continue;
            var reason=code.indexOf('NativeAPI')>=0?'NativeAPI requires an explicit platform adapter.':
                code.indexOf('VideoCutscene.play')>=0?'VideoCutscene.play requires a checked startVideo/cutscene port.':
                code.indexOf('sys.')>=0||code.indexOf('cpp.')>=0?'Native/system API needs a separate PC and Android implementation.':
                'V-Slice HScript API requires a manual port; original line preserved.';
            issues.push({line:i+1,code:lines[i],reason:reason,pc:'manual',android:'manual'});
        }
        return issues;
    }
}
