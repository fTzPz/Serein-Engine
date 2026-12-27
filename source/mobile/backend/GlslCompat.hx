package mobile.backend;

using StringTools;

typedef GlslToken = {var value:String;var start:Int;var end:Int;}

/** Small, conservative repairs for desktop shader syntax rejected by GLES 2. */
class GlslCompat
{
 static function masked(source:String):String {
  return ~/\/\*[\s\S]*?\*\/|\/\/[^\n]*/g.map(source,r->~/[^\n]/g.replace(r.matched(0),' '));
 }
 public static function globals(source:String):String {
  var clean=masked(source), assignments:Array<String>=[], replacements:Array<{start:Int,end:Int,text:String}>=[];
  var runtime:Map<String,Bool>=[];
  var uniforms=~/\b(?:uniform|varying|in)\s+(?:(?:lowp|mediump|highp)\s+)?\w+\s+(\w+)/g;
  uniforms.map(clean,r->{runtime.set(r.matched(1),true);return r.matched(0);});
  var declaration=~/\b(float|int|bool|[bi]?vec[234]|mat[234])\s+(\w+)\s*=\s*([^;{}]+);/g;
  var depth=0,last=0;
  declaration.map(clean,function(r) {
   var pos=r.matchedPos();
   for(i in last...pos.pos) {if(clean.charAt(i)=='{')depth++;else if(clean.charAt(i)=='}')depth--;}
   last=pos.pos;
   var before=clean.substr(0,pos.pos),qualifier=~/\b(?:const|uniform)\s+(?:(?:lowp|mediump|highp)\s+)?$/;
   if(depth!=0 || qualifier.match(before)) return r.matched(0);
   var expression=r.matched(3),dynamicValue=false;
   ~/\b[A-Za-z_]\w*\b/g.map(expression,function(token) {if(runtime.exists(token.matched(0)))dynamicValue=true;return token.matched(0);});
   if(dynamicValue) {
    var name=r.matched(2);runtime.set(name,true);
    assignments.push(name+' = '+expression+';');
    replacements.push({start:pos.pos,end:pos.pos+pos.len,text:r.matched(1)+' '+name+';'});
   }
   return r.matched(0);
  });
  if(assignments.length==0) return source;
  // Some Shadertoy ports name main via a preprocessor alias.
  var names=['main'];~/^[ \t]*#define\s+(\w+)\s+main\s*$/gm.map(clean,r->{names.push(r.matched(1));return r.matched(0);});
  var entry=new EReg('\\bvoid\\s+(?:'+names.join('|')+')\\s*\\(\\s*(?:void)?\\s*\\)\\s*\\{','');
  if(!entry.match(clean)) return source;
  var p=entry.matchedPos();replacements.push({start:p.pos+p.len,end:p.pos+p.len,text:'\n'+assignments.join('\n')+'\n'});
  replacements.sort((a,b)->b.start-a.start);
  for(r in replacements)source=source.substr(0,r.start)+r.text+source.substr(r.end);
  return source;
 }

 public static function scalars(source:String):String {
  var clean=masked(source),tokens:Array<GlslToken>=[];
  var lexer=~/[A-Za-z_]\w*|(?:\d*\.\d+|\d+\.\d*|\d+)(?:[eE][+-]?\d+)?[fFuU]?|==|!=|<=|>=|&&|\|\||\+\+|--|[+*\/-]=|[^\s]/g;
  lexer.map(clean,r->{var p=r.matchedPos();tokens.push({value:r.matched(0),start:p.pos,end:p.pos+p.len});return r.matched(0);});
  var types:Map<String,String>=[],integerCasts:Map<String,String>=[],pairs:Map<Int,Int>=[],stack:Array<Int>=[];
  var floatType=~/^(?:float|vec[234]|mat[234])$/,intType=~/^(?:int|ivec[234])$/;
  function declare(name:String,type:String,?integerCast:String):Void {
   if(!types.exists(name)) {
    types.set(name,type);if(integerCast!=null)integerCasts.set(name,integerCast);
   } else if(types.get(name)!=type || (type=='i' && integerCasts.get(name)!=integerCast)) {
    // Ambiguous/shadowed declarations must not receive a guessed scalar/vector cast.
    types.set(name,'?');integerCasts.remove(name);
   }
  }
  for(i in 0...tokens.length) {
   var value=tokens[i].value;
   if((floatType.match(value)||intType.match(value)) && i+1<tokens.length) {
    var integer=intType.match(value);
    declare(tokens[i+1].value,integer?'i':'f',integer?(value=='int'?'float':'vec'+value.substr(4)):null);
   }
   if(value=='(' || value=='[')stack.push(i);
   else if((value==')'||value==']')&&stack.length>0){var a=stack.pop();pairs.set(a,i);pairs.set(i,a);}
  }
  // Numeric macros are included without changing their integer uses elsewhere.
  var macroTypes=~/^[ \t]*#define\s+(\w+)\s+([0-9]+\.[0-9]*(?:[eE][+-]?\d+)?)\s*$/gm;
  macroTypes.map(clean,r->{declare(r.matched(1),'f');return r.matched(0);});
  function infer(a:Int,b:Int):String {
   if(a<0||b>=tokens.length||a>b)return '?';
   if(tokens[a].value=='('&&pairs.get(a)==b)return infer(a+1,b-1);
   if(a==b){var v=tokens[a].value;if(~/^[0-9.]/.match(v))return v.indexOf('.')>=0||~/[eEfF]/.match(v)?'f':'i';return types.exists(v)?types.get(v):'?';}
   if(a+2==b&&tokens[a+1].value=='.')return infer(a,a);
   if(a+1<=b&&tokens[a+1].value=='('&&pairs.get(a+1)==b){var name=tokens[a].value;if(floatType.match(name))return 'f';if(intType.match(name))return 'i';return types.exists(name)?types.get(name):'?';}
   var result='?';
   for(i in a...b+1){var v=tokens[i].value;if(['==','!=','<','>','<=','>=','&&','||'].contains(v))return 'b';var t=infer(i,i);if(t=='f')result='f';else if(t=='i'&&result=='?')result='i';}
   return result;
  }
  function left(i:Int):Int {
   if(i<0)return i;
   if(tokens[i].value==')'||tokens[i].value==']'){
    var p=pairs.get(i);if(p!=null){i=p;if(i>0&&~/^[A-Za-z_]\w*$/.match(tokens[i-1].value))i--;}
   }else if(i>1&&tokens[i-1].value=='.')i-=2;
   return i;
  }
  function right(i:Int):Int {
   if(i>=tokens.length)return i;
   if(tokens[i].value=='('){var p=pairs.get(i);if(p!=null)return p;}
   if(i+1<tokens.length&&tokens[i+1].value=='('){var p=pairs.get(i+1);if(p!=null)return p;}
   if(i+2<tokens.length&&tokens[i+1].value=='.')return i+2;
   return i;
  }
  var replacements:Map<Int,{end:Int,text:String}>=[];
  for(token in tokens)if(~/^(?:[0-9]*\.[0-9]+|[0-9]+\.[0-9]*|[0-9]+(?:[eE][+-]?[0-9]+))[fF]$/.match(token.value))
   replacements.set(token.start,{end:token.end,text:token.value.substr(0,token.value.length-1)});
  function promote(a:Int,b:Int):Void {
   if(a+2==b && tokens[a+1].value=='.' && integerCasts.exists(tokens[a].value)
    && ~/^[xyzwrgbastpq]{1,4}$/.match(tokens[b].value)) {
    var width=tokens[b].value.length,castType=width==1?'float':'vec'+width;
    replacements.set(tokens[a].start,{end:tokens[b].end,
     text:castType+'('+source.substring(tokens[a].start,tokens[b].end)+')'});
    return;
   }
   if(a!=b)return;var token=tokens[a];
   if(~/^\d+$/.match(token.value))replacements.set(token.start,{end:token.end,text:token.value+'.0'});
   else if(~/^[A-Za-z_]\w*$/.match(token.value))
    replacements.set(token.start,{end:token.end,text:(integerCasts.exists(token.value)?integerCasts.get(token.value):'float')+'('+token.value+')'});
  }
  var assignments=['=','+=','-=','*=','/='];
  for(i in 1...tokens.length-1)if(['+','-','*','/','<','>','<=','>=','==','!='].contains(tokens[i].value) || assignments.contains(tokens[i].value)){
   var a=left(i-1),b=right(i+1),lt=infer(a,i-1),rt=infer(i+1,b);
   if(lt=='f'&&rt=='i')promote(i+1,b);
   else if(!assignments.contains(tokens[i].value)&&lt=='i'&&rt=='f')promote(a,i-1);
  }
  // Desktop GLSL accepts mod(float, int/ivec component) through implicit
  // conversion; GLES 2 requires the matching floating-point overload. Leave
  // authored mod overloads and all-integer expressions/indexes unchanged.
  if(!types.exists('mod')) for(i in 0...tokens.length-2) {
   if(tokens[i].value!='mod' || tokens[i+1].value!='(' || !pairs.exists(i+1))continue;
   var end=pairs.get(i+1),comma=-1,j=i+2;
   while(j<end) {
    if((tokens[j].value=='('||tokens[j].value=='[')&&pairs.exists(j)){j=pairs.get(j)+1;continue;}
    if(tokens[j].value==','){comma=j;break;}j++;
   }
   if(comma<0)continue;
   var lt=infer(i+2,comma-1),rt=infer(comma+1,end-1);
   if(lt=='f'&&rt=='i')promote(comma+1,end-1);
   else if(lt=='i'&&rt=='f')promote(i+2,comma-1);
  }
  var starts=[for(p in replacements.keys())p];starts.sort((a,b)->b-a);
  for(p in starts){var r=replacements.get(p);source=source.substr(0,p)+r.text+source.substr(r.end);}
  return source;
 }
 /** Translate only unambiguous calls on known, non-array uniform samplers.
  * Leave modern GLSL, user overloads, macros and unknown types untouched. */
 public static function legacyTextureCalls(source:String):String {
  if(source==null) return null;
  var clean=masked(source);
  var version=~/^[ \t]*#version[ \t]+(\d+)/m;
  if(version.match(clean) && Std.parseInt(version.matched(1))>=140) return source;
  if(~/^[ \t]*#define[ \t]+texture\b/m.match(clean)
    || ~/\b(?:void|float|int|bool|[biu]?vec[234]|mat[234])\s+texture\s*\(/.match(clean)) return source;
  var samplerTypes:Map<String,String>=[];
  ~/\buniform\s+(?:(?:lowp|mediump|highp)\s+)?(sampler2D|samplerCube)\s+(\w+)\s*;/g.map(clean,r->{
   samplerTypes.set(r.matched(2),r.matched(1)=='sampler2D'?'texture2D':'textureCube');
   return r.matched(0);
  });
  var replacements:Array<{start:Int,text:String}>=[];
  ~/\btexture\s*\(\s*(\w+)\s*,/g.map(clean,r->{
   var pos=r.matchedPos().pos,name=r.matched(1);
   // Never rewrite preprocessor lines; leave locally shadowed samplers to GLSL.
   var lineStart=clean.lastIndexOf('\n',pos)+1;
   var local=new EReg('\\b(?:sampler\\w+|float|int|bool|[biu]?vec[234]|mat[234])\\s+'+name+'\\s*(?:[,)=;\\[])','g');
   var declarations=0;
   local.map(clean,m->{declarations++;return m.matched(0);});
   if(samplerTypes.exists(name) && declarations==1 && !clean.substr(lineStart,pos-lineStart).trim().startsWith('#'))
    replacements.push({start:pos,text:samplerTypes.get(name)});
   return r.matched(0);
  });
  replacements.sort((a,b)->b.start-a.start);
  for(r in replacements) source=source.substr(0,r.start)+r.text+source.substr(r.start+7);
  return source;
 }
 /** GLES 2 accepts attribute/varying and gl_FragColor. Only translate
  * simple global stage interfaces, never function parameters or interface blocks. */
 public static function stageInterface(source:String,fragment:Bool):String {
  if(source==null) return null;
  var clean=masked(source);
  var version=~/^[ \t]*#version[ \t]+(\d+)/m;
  if(version.match(clean) && Std.parseInt(version.matched(1))>=140) return source;
  if(~/^[ \t]*#define[ \t]+(?:in|out|varying|attribute)\b/m.match(clean)) return source;
  var edits:Array<{pos:Int,len:Int,text:String}>=[];
  var output:String=null;
  var outputs=0;
  var outputStart=-1;
  var depth=0,parens=0,last=0;
  var decl=~/\b(in|out)[ \t]+(?:(?:lowp|mediump|highp)[ \t]+)?(float|vec[234]|mat[234])[ \t]+([a-zA-Z_]\w*)[ \t]*;/g;
  decl.map(clean,r->{
   var p=r.matchedPos();
   for(i in last...p.pos) switch(clean.charAt(i)) {
    case '{': depth++;
    case '}': depth--;
    case '(': parens++;
    case ')': parens--;
    default:
   }
   last=p.pos;
   var before=clean.substring(clean.lastIndexOf('\n',p.pos)+1,p.pos).trim();
   if(depth!=0 || parens!=0 || (before!='' && !before.endsWith(';') && !before.endsWith('}'))) return r.matched(0);
   var mode=r.matched(1);
   if(fragment && mode=='out') {
    outputs++;
    if(r.matched(2)=='vec4') {
     output=r.matched(3);
     outputStart=p.pos;
     edits.push({pos:p.pos,len:p.len,text:''});
    }
   } else edits.push({pos:p.pos,len:mode.length,text:fragment || mode=='out' ? 'varying' : 'attribute'});
   return r.matched(0);
  });
  if(outputs>0) {
   if(outputs!=1 || output==null || output.startsWith('gl_') || ~/\b(?:gl_FragColor|gl_FragData)\b/.match(clean)) return source;
   var word=new EReg('\\b'+output+'\\b','g');
   var ambiguous=false;
   word.map(clean,r->{
    var p=r.matchedPos();
    if(p.pos>=outputStart && p.pos<clean.indexOf(';',outputStart)) return r.matched(0);
    var prefix=clean.substring(clean.lastIndexOf('\n',p.pos)+1,p.pos);
    if(prefix.trim().startsWith('#') || ~/(?:\.|\b(?:float|int|bool|[biu]?vec[234]|mat[234]))\s*$/.match(prefix)) ambiguous=true;
    edits.push({pos:p.pos,len:p.len,text:'gl_FragColor'});
    return r.matched(0);
   });
   if(ambiguous) return source;
  }
  edits.sort((a,b)->b.pos-a.pos);
  for(e in edits) source=source.substr(0,e.pos)+e.text+source.substr(e.pos+e.len);
  return source;
 }

 /** Accept basic desktop core shaders with explicit stage inputs/outputs.
  * Keep ES 3, multiple outputs, uniform blocks and unsupported features intact. */
 static function basicCore(source:String,fragment:Bool):String {
  var clean=masked(source);
  var version=~/^[ \t]*#version[ \t]+(?:150|330)[ \t]+core[ \t]*\r?$/m;
  if(!version.match(clean)) return source;
  var pos=version.matchedPos();
  if(~/\b(?:flat|noperspective|centroid|sample|uint|uvec[234]|dvec[234]|double|sampler3D|[iu]sampler\w+|sampler\w+(?:Array|Shadow|MS)|texelFetch\w*|texture(?:Size|Lod|Grad|Offset|Proj)\w*|gl_VertexID|gl_InstanceID|gl_FragData|image\w*Store|buffer|atomic\w+)\b/.match(clean)) return source;
  if(~/\b(?:in|out|uniform)\s+\w+\s*\{/.match(clean) || ~/#\s*(?:extension|define\s+(?:in|out|texture))\b/.match(clean)) return source;
  var candidate=source.substr(0,pos.pos)+source.substr(pos.pos+pos.len);
  clean=masked(candidate);
  if(fragment) {
   var location=~/\blayout\s*\(\s*location\s*=\s*0\s*\)\s*(?=out\s+(?:(?:lowp|mediump|highp)\s+)?vec4\b)/;
   if(location.match(clean)) {
    var p=location.matchedPos();
    candidate=candidate.substr(0,p.pos)+candidate.substr(p.pos+p.len);
   }
  }
  if(~/\blayout\s*\(/.match(masked(candidate))) return source;
  var lowered=legacyTextureCalls(stageInterface(candidate,fragment));
  var result=masked(lowered);
  if(~/\btexture\s*\(/.match(result) || ~/\b(?:in|out)\s+\w+\s+\w+\s*(?:;|\[|,)/.match(result)) return source;
  if(fragment && !~/\bgl_FragColor\b/.match(result)) return source;
  if(!fragment && !~/\bgl_Position\b/.match(result)) return source;
  return lowered;
 }

 public static function hasPrecision(source:String):Bool
  return ~/\bprecision\s+(?:lowp|mediump|highp)\s+float\s*;/.match(masked(source));

 /** Directives must precede OpenFL's injected precision declarations. */
 public static function extensions(source:String,fragment:Bool):String {
  if(source==null || !fragment) return source;
  var clean=masked(source);
  var version=~/^[ \t]*#version[ \t]+(\d+)/m;
  if(version.match(clean) && Std.parseInt(version.matched(1))>=140) return source;
  if(!~/\b(?:dFdx|dFdy|fwidth)\s*\(/.match(clean)) return source;
  var existing=~/^[ \t]*#\s*extension\s+GL_OES_standard_derivatives\s*:\s*(?:enable|require|warn|disable)[ \t]*\r?$/m;
  if(existing.match(clean)) {
   var pos=existing.matchedPos();
   var prefix=clean.substr(0,pos.pos);
   // A conditional directive belongs to its original #if block.
   var depth=0;
   ~/^[ \t]*#\s*(if|ifdef|ifndef|endif)\b/gm.map(prefix,r->{
    depth+=r.matched(1)=='endif'?-1:1;
    return r.matched(0);
   });
   if(depth==0 && ~/\bprecision\b/.match(prefix))
    return source.substr(pos.pos,pos.len)+'\n'+source.substr(0,pos.pos)+source.substr(pos.pos+pos.len);
   return source;
  }
  if(~/^[ \t]*#\s*extension\s+(?:GL_OES_standard_derivatives|all)\s*:/m.match(clean)) return source;
  return '#ifdef GL_OES_standard_derivatives\n#extension GL_OES_standard_derivatives : enable\n#endif\n'+source;
 }

 public static function prepare(source:String,fragment:Bool=true):String {
  if(source==null) return null;
  source=basicCore(source,fragment);
  var version=~/^[ \t]*#version[ \t]+(\d+)/m;
  if(version.match(masked(source)) && Std.parseInt(version.matched(1))>=140) return source;
  return scalars(globals(legacyTextureCalls(stageInterface(source,fragment))));
 }
}
