package backend.codename;

#if HSCRIPT_ALLOWED
import hscript.IHScriptCustomBehaviour;
import openfl.display.BitmapData;
import openfl.display.ShaderParameter;
import openfl.display.ShaderInput;
import openfl.display.ShaderParameterType;
using StringTools;

/** Codename's scalar uniform syntax on the existing OpenFL runtime shader. */
@:access(openfl.display.Shader)
class CodenameShader extends shaders.ErrorHandledShader.ErrorHandledRuntimeShader implements IHScriptCustomBehaviour
{
 public var fileName:String='CodenameShader';
 var originalFrag:String;
 var originalVert:String;
 public function new(?fragmentSource:String,?vertexSource:String,?version:String)
 {
  super(fileName,prepareSource(fragmentSource,version),prepareSource(vertexSource,version));
  if(fragmentSource!=null || vertexSource!=null) {
   glVertexSource=prepareSource(glVertexSource,version);
   __data=null;__glSourceDirty=true;refreshFailureState();__init();
  }
  originalFrag=glFragmentSource;
  originalVert=glVertexSource;
  applyDefaults(fragmentSource);applyDefaults(vertexSource);
 }
 static function prepareSource(source:String,version:String):String
  return mobile.backend.MobileShader.source(CodenameShaderSource.prepare(source,version,#if (android || lime_bgfx) true #else false #end));
 #if !lime_bgfx
 override function __createGLProgram(vertexSource:String,fragmentSource:String):lime.graphics.opengl.GLProgram
  return super.__createGLProgram(CodenameShaderSource.program(vertexSource),CodenameShaderSource.program(fragmentSource));
 #end
 function applyDefaults(source:String):Void {
  if(!ClientPrefs.data.shaders) return;
  for(name=>value in CodenameShaderSource.defaults(source)) {
   var field:Dynamic=Reflect.field(data,name);
   if(field!=null) field.value=value;
  }
 }
 public static function fromFile(fragmentPath:String,?vertexPath:String,?version:String):CodenameShader
  return new CodenameShader().loadShaderFile(fragmentPath,vertexPath,version);
 public function loadShaderFile(fragmentPath:String,?vertexPath:String,?version:String):CodenameShader
 {
  if(!ClientPrefs.data.shaders) return this;
  if(fragmentPath==null || fragmentPath.trim()=='') throw 'Missing shader name';
  var fragment=shaderKey(fragmentPath,'frag');
  var vertex=vertexPath==null ? fragment : shaderKey(vertexPath,'vert');
  var fragSource:String=null, vertSource:String=null;
  for(root in CodenameModAssets.roots) {
   fragSource=readStage(root,fragment,'frag');
   vertSource=readStage(root,vertex,'vert');
   // A selected overlay owns the pair. Do not mix in unrelated lower layers.
   if(fragSource!=null || vertSource!=null) break;
  }
  if(fragSource==null && vertSource==null) {
   fragSource=readStage(null,fragment,'frag');
   vertSource=readStage(null,vertex,'vert');
  }
  if(fragSource==null && vertSource==null) throw 'Shader not found: '+fragmentPath;
  // This OpenFL version rebuilds parameter arrays when sources change but
  // reuses fields already present in ShaderData. Clear the old data so the
  // matrix, sampler and attributes are registered for the new program too.
  __data=null;
  glFragmentSource=fragSource==null ? originalFrag : prepareSource(CodenameShaderSource.fragmentHelpers(fragSource),version);
  glVertexSource=prepareSource(vertSource==null ? originalVert : vertSource,version);
  fileName=shaderName=fragmentPath;
  __glSourceDirty=true;refreshFailureState();__init();
  applyDefaults(fragSource);applyDefaults(vertSource);
  return this;
 }
 static function shaderKey(path:String,extension:String):String {
  path=path.replace('\\','/');
  for(root in CodenameModAssets.roots) if(path.startsWith(root+'/')) {path=path.substr(root.length+1);break;}
  var key=CodenameModAssets.assetKey(path);
  if(!key.startsWith('shaders/')) key='shaders/'+key;
  if(key.toLowerCase().endsWith('.'+extension)) key=haxe.io.Path.withoutExtension(key);
  return key;
 }
 static function readStage(root:String,key:String,extension:String):String {
  var suffixes=['.'+extension];
  #if (android || lime_bgfx)
  if(!key.toLowerCase().endsWith('.gles')) suffixes.unshift('.gles.'+extension);
  #end
  for(suffix in suffixes) {
   var file=root==null ? 'assets/'+key+suffix : CodenameModAssets.find(key+suffix,[root]);
   if(file==null) continue;
   var text=backend.AssetLoader.loadText(file);
   if(text==null) continue;
   if(text.charCodeAt(0)==0xFEFF) text=text.substr(1);
   if(text.trim()!='') return text;
  }
  return null;
 }
 public function hget(name:String):Dynamic
 {
  if(name=='data') return data;
  if(Type.getInstanceFields(Type.getClass(this)).contains(name)) return Reflect.getProperty(this,name);
  var field:Dynamic=Reflect.field(data,name);
  if(field==null) return null;
  if(Reflect.hasField(field,'input')) return field.input;
  var values:Array<Dynamic>=field.value;
  return values==null ? null : values.length==1 ? values[0] : values;
 }
 public function hset(name:String,value:Dynamic):Dynamic
 {
  if(Type.getInstanceFields(Type.getClass(this)).contains(name)) {Reflect.setProperty(this,name,value);return value;}
  if(!ClientPrefs.data.shaders) return value;
  var field:Dynamic=Reflect.field(data,name);
  if(field==null) throw 'Unknown shader uniform: '+name+' in '+fileName+' (available: '+Reflect.fields(data).join(', ')+')';
  if(Std.isOfType(value,BitmapData)) field.input=value;
  else field.value=Std.isOfType(value,Array) ? value : [value];
  return value;
 }
 /** Native VarTween uses Haxe reflection. Relay uniforms through a numeric
  * object and publish them after the actual tween manager has updated it. */
 @:keep public static function tweenUniforms(shader:CodenameShader,fields:Dynamic,duration:Float=1,?options:Dynamic):Dynamic {
  var proxy:Dynamic={};for(name in Reflect.fields(fields)) Reflect.setField(proxy,name,shader.hget(name));
  var tweenClass=Type.resolveClass('flixel.tweens.FlxTween');
  var tween:Dynamic=Reflect.callMethod(tweenClass,Reflect.field(tweenClass,'tween'),[proxy,fields,duration,options]);
  var flxG=Type.resolveClass('flixel.FlxG');
  var signal:Dynamic=Reflect.getProperty(Reflect.getProperty(flxG,'signals'),'postUpdate');
  var publish:Void->Void=null;
  publish=function() {
   for(name in Reflect.fields(fields)) shader.hset(name,Reflect.field(proxy,name));
   if(Reflect.getProperty(tween,'active')!=true) Reflect.callMethod(signal,Reflect.field(signal,'remove'),[publish]);
  };
  Reflect.callMethod(signal,Reflect.field(signal,'add'),[publish]);
  return tween;
 }
}

class CodenameCustomShader extends CodenameShader
{
 public function new(name:String,?version:String) {super();loadShaderFile(name,null,version);}
}
#end
