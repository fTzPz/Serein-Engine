package backend.codename;

import sys.io.File;
import haxe.io.Path;
using StringTools;

typedef CodenameSource = {var code:String;var origin:String;var name:String;}

/** A .pack contains a filename, script, then optional JSON/icon sections. */
class CodenameScriptSource
{
 public static inline var PACK_SEPARATOR:String='________PACKSEP________';

 /** Only discard known platform imports when their identifier is never used.
  * Mask comments and strings, retain aliases/types, and preserve line numbers. */
 public static function removeUnusedNativeImports(code:String):String
 {
  var lines=code.split('\n');
  var imports:Array<{line:Int,name:String}>=[];
  var pattern=~/^[ \t]*import[ \t]+funkin\.backend\.(utils\.(?:NativeAPI|WindowUtils)|system\.framerate\.Framerate)(?:[ \t]+as[ \t]+([A-Za-z_][A-Za-z_0-9]*))?[ \t]*;[ \t]*\r?$/;
  var body=lines.copy();
  for(i in 0...lines.length) if(pattern.match(lines[i])) {
   var alias=pattern.matched(2);
   imports.push({line:i,name:alias!=null ? alias : pattern.matched(1).split('.').pop()});
   body[i]='';
  }
  if(imports.length==0) return code;
  var mask=~/\/\/[^\n]*|\/\*[\s\S]*?\*\/|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'/g;
  // Haxe single-quoted strings may execute $name or ${expression}.
  // Retain identifiers in these strings conservatively, including aliases.
  var usage=mask.map(body.join('\n'),function(match) {
   var token=match.matched(0);
   return token.startsWith("'") && token.indexOf('$')>=0 ? token : ' ';
  });
  for(info in imports) if(!new EReg('\\b'+info.name+'\\b','').match(usage)) lines[info.line]='';
  return lines.join('\n');
 }

 public static function read(path:String):CodenameSource
 {
  return decode(File.getContent(path),path);
 }
 public static function decode(text:String,path:String):CodenameSource
 {
  if(text.startsWith('\uFEFF')) text=text.substr(1);
  if(Path.extension(path).toLowerCase()!='pack')
   return {code:removeUnusedNativeImports(text),origin:path,name:Path.withoutDirectory(path)};
  var separator=text.indexOf(PACK_SEPARATOR);
  // Preserve bare HScript .pack files made by older versions of this adapter.
  if(separator<0) return {code:removeUnusedNativeImports(text),origin:path,name:Path.withoutDirectory(path)};
  var name=text.substr(0,separator).trim();
  if(!['hx','hscript','hxc','hxs','hsc','hsx'].contains(Path.extension(name).toLowerCase()))
   throw 'Unsupported packed script language: '+name+' in '+path;
  var start=separator+PACK_SEPARATOR.length;
  var end=text.indexOf(PACK_SEPARATOR,start);
  return {code:removeUnusedNativeImports(end<0 ? text.substr(start) : text.substring(start,end)),origin:path+'#'+name,name:Path.withoutDirectory(name)};
 }
}
