package backend.codename;
using StringTools;

/** Version and literal uniform defaults shared by Codename and Psych shaders. */
class CodenameShaderSource {
 static function uniforms():EReg return ~/\b(uniform\s+(?:(?:lowp|mediump|highp)\s+)?([A-Za-z0-9_]+)\s+([A-Za-z0-9_]+))\s*=\s*([^;]+);/g;
 static function masked(source:String):String
  return ~/\/\*[\s\S]*?\*\/|\/\/[^\n]*/g.map(source,r->~/[^\n]/g.replace(r.matched(0),' '));
 /** This pinned OpenFL discovers parameters using a single-space regexp.
  * Normalize only its reflection input, keeping GPU precision declarations
  * and the authored shader source intact. */
 public static function reflectionSource(source:String):String {
  if(source==null)return null;
  var lines=masked(source).split('\n');
  var continuation=false;
  for(i in 0...lines.length) {
   var line=lines[i];
   if(continuation || ~/^[ \t]*#/.match(line)) {
    continuation=line.rtrim().endsWith('\\');
    lines[i]=~/[^\r]/g.replace(line,' ');
   }
  }
  // A macro such as '#define UNIFORM uniform' must not be joined to
  // the next declaration and reflected as a field named 'float'.
  return ~/\b(uniform|attribute)\s+(?:(?:lowp|mediump|highp)\s+)?(\w+)\s+(\w+)/g.map(lines.join('\n'),
   r->r.matched(1)+' '+r.matched(2)+' '+r.matched(3));
 }
 /** Codename fragment helpers missing from the stock Flixel header. Camera
  * bounds are pixel rectangles, normalized by the real OpenFL texture size.
  * Inject only requested, undefined functions; keep authored overloads intact. */
 public static function fragmentHelpers(source:String):String {
  if(source==null)return null;
  var clean=masked(source);
  function declared(name:String):Bool
   return new EReg('\\b(?:void|float|int|bool|[bi]?vec[234]|mat[234])\\s+'+name+'\\s*\\(','').match(clean);
  function needed(name:String):Bool
   return new EReg('\\b'+name+'\\s*\\(','').match(clean) && !declared(name);
  var mapNeeded=needed('map'),getNeeded=needed('getCamPos'),textureNeeded=needed('textureCam');
  var inverseNeeded=needed('camToOg') || (textureNeeded && !declared('camToOg'));
  var helper='';
  if(mapNeeded)helper+='float map(float value,float min1,float max1,float min2,float max2) { return min2+(value-min1)*(max2-min2)/(max1-min1); }\n';
  if(getNeeded || inverseNeeded) {
   if(!~/\buniform\s+(?:(?:lowp|mediump|highp)\s+)?vec4\s+_camSize\b/.match(clean))helper+='uniform vec4 _camSize;\n';
   if(!declared('serein_CameraRect'))helper+='vec4 serein_CameraRect() {\n'
    +' vec2 textureSize=max(openfl_TextureSize,vec2(1.0));\n'
    +' vec4 bounds=_camSize;\n'
    +' if(bounds.z<=0.0 || bounds.w<=0.0)bounds=vec4(0.0,0.0,textureSize);\n'
    +' return bounds/vec4(textureSize,textureSize);\n}\n';
   if(getNeeded)helper+='vec2 getCamPos(vec2 pos) { vec4 size=serein_CameraRect();return (pos-size.xy)/size.zw; }\n';
   if(inverseNeeded)helper+='vec2 camToOg(vec2 pos) { vec4 size=serein_CameraRect();return size.xy+pos*size.zw; }\n';
  }
  if(textureNeeded)helper+='vec4 flixel_texture2D(sampler2D bitmap,vec2 coord);\nvec4 textureCam(sampler2D bitmap,vec2 pos) { return flixel_texture2D(bitmap,camToOg(pos)); }\n';
  if(helper=='')return source;
  // Place helpers after the shader's header and global uniforms, before the
  // first authored function can call them. This also works on expanded headers.
  var firstFunction=~/\b(?:void|float|int|bool|[bi]?vec[234]|mat[234])\s+\w+\s*\([^;{}]*\)\s*\{/;
  var offset=firstFunction.match(clean) ? firstFunction.matchedPos().pos : source.length;
  return source.substr(0,offset)+helper+'\n'+source.substr(offset);
 }
 public static function prepare(source:String,?version:String,gles:Bool=false):String {
  if(source==null) return null;
  if(source.startsWith('\uFEFF')) source=source.substr(1);
  if(gles) {
   var clean=masked(source);
   var replacements:Array<{start:Int,end:Int,text:String}>=[];
   ~/^[ \t]*#version[ \t]+(?:110|120|130)\b[^\n]*(?:\n|$)/gm.map(clean,r->{
    var p=r.matchedPos();replacements.push({start:p.pos,end:p.pos+p.len,text:''});return r.matched(0);
   });
   uniforms().map(clean,r->{
    var p=r.matchedPos();
    replacements.push({start:p.pos,end:p.pos+p.len,text:source.substr(p.pos,r.matched(1).length)+';'});
    return r.matched(0);
   });
   replacements.sort((a,b)->b.start-a.start);
   for(r in replacements)source=source.substr(0,r.start)+r.text+source.substr(r.end);
   return source;
  }
  if(!~/^[ \t]*#version\b/m.match(masked(source))) source='#version '+(version==null ? '120' : version)+'\n'+source;
  return source;
 }
 public static function defaults(source:String):Map<String,Array<Dynamic>> {
  var out:Map<String,Array<Dynamic>>=[];
  if(source==null) return out;
  uniforms().map(masked(source),function(r) {
   var type=r.matched(2),name=r.matched(3),value=r.matched(4).trim();
   if(!~/^(?:float|int|bool|[bi]?vec[234]|mat[234])$/.match(type))return r.matched(0);
   var constructor=~/^(?:float|int|bool|[bi]?vec[234]|mat[234])\s*\(([^()]*)\)$/;
   if(constructor.match(value)) value=constructor.matched(1);
   var values:Array<Dynamic>=[],valid=true;
   for(part in value.split(',')) {
    part=part.trim();
    var number:Float;
    if(part=='true' || part=='false') number=part=='true'?1:0;
    else if(~/^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?[fF]?$/.match(part)) number=Std.parseFloat(part);
    else {valid=false;break;}
    if(!Math.isFinite(number)){valid=false;break;}
    values.push(type=='bool'||type.startsWith('bvec') ? cast(number!=0)
     : type=='int'||type.startsWith('ivec') ? cast Std.int(number) : cast number);
   }
   if(valid && values.length>0) {
    var vector=~/^[bi]?vec([234])$/,matrix=~/^mat([234])$/;
    var length=1;
    if(vector.match(type)) {
     length=Std.parseInt(vector.matched(1));
     if(values.length==1)values=[for(i in 0...length)values[0]];
    } else if(matrix.match(type)) {
     var size=Std.parseInt(matrix.matched(1));length=size*size;
     if(values.length==1){var diagonal=values[0];values=[for(i in 0...length)i%(size+1)==0?diagonal:0.0];}
    }
    if(values.length==length)out.set(name,values);
   }
   return r.matched(0);
  });
  return out;
 }
 /** OpenFL adds its precision header before source assembly; GLSL requires the
  * version directive to precede that header in the final compiler input. */
 public static function program(source:String):String {
  if(source==null) return null;
  var directive=~/^[ \t]*#version[^\r\n]*(?:\r?\n|$)/m;
  if(!directive.match(masked(source))) return source;
  var p=directive.matchedPos();
  var version=source.substr(p.pos,p.len).trim();
  return version+'\n'+source.substr(0,p.pos)+source.substr(p.pos+p.len);
 }
}
