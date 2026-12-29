package mobile.backend;

/** Common GLSL ES preparation for Psych runtime shaders and Codename CustomShader. */
class MobileShader
{
 public static function source(value:String):String
 {
  #if lime_bgfx
  return backend.codename.CodenameShaderSource.prepare(value, null, true);
  #elseif android
  if(value==null) return null;
  // GLES does not allow desktop versions or source-level uniform defaults.
  value=backend.codename.CodenameShaderSource.prepare(value,null,true);
  // OpenFL caches programs by their original source. Include the precision
  // choice so a newly created shader cannot reuse the other precision's GL program.
  value=~/^[ \t]*\/\/ Serein GLES precision: (?:High|Medium)\r?\n/gm.replace(value,'');
  return '// Serein GLES precision: '+(ClientPrefs.data.mobileShaderPrecision=='Medium'?'Medium':'High')+'\n'+value;
  #else
  return value;
  #end
 }
 public static function program(value:String,fragment:Bool):String
 {
  #if android
  value=GlslCompat.prepare(source(value),fragment);
  if(value!=null && ClientPrefs.data.mobileShaderPrecision=='Medium')
   value=~/\bprecision\s+highp\s+float\s*;/g.replace(value,'precision mediump float;');
  if(value!=null && !GlslCompat.hasPrecision(value))
  {
   // Match the default precision of shared varyings in both stages on GLES 2.
   var precision=ClientPrefs.data.mobileShaderPrecision=='Medium' ? 'mediump' : 'highp';
   var header='#ifdef GL_ES\n#ifdef GL_FRAGMENT_PRECISION_HIGH\nprecision '+precision+' float;\n#else\nprecision mediump float;\n#endif\nprecision mediump int;\n#endif\n';
   value=header+value;
  }
  value=GlslCompat.extensions(value,fragment);
  #end
  return backend.codename.CodenameShaderSource.program(value);
 }
}
