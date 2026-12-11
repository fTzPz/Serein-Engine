package backend.codename;

import sys.FileSystem;
import haxe.io.Path;
using StringTools;

/** Native Codename path signatures, independent of OpenFL asset loading. */
class CodenameAssetPaths
{
 public static function extensions(value:Dynamic,defaults:Array<String>):Array<String>
 {
  if(value==null) return defaults.copy();
  var values:Array<Dynamic>=Std.isOfType(value,Array) ? cast value : [value];
  var result:Array<String>=[];
  for(item in values) {
   var ext=Std.string(item).toLowerCase();
   while(ext.startsWith('.')) ext=ext.substr(1);
   if(!~/^[a-z0-9]+$/.match(ext)) throw 'Invalid asset extension: '+item;
   if(!result.contains(ext)) result.push(ext);
  }
  return result.length==0 ? defaults.copy() : result;
 }

 public static function get(key:String,?library:String,?extension:Dynamic,?defaults:Array<String>):String
 {
  if(CodenameModAssets.owns(key) && FileSystem.exists(key) && !FileSystem.isDirectory(key)) return key;
  key=CodenameModAssets.assetKey(key);
  var suffixes=extension==null && defaults==null ? [''] : extensions(extension,defaults==null ? ['png'] : defaults);
  var existing=Path.extension(key).toLowerCase();
  var paths=suffixes.contains('') || suffixes.contains(existing) ? [key] : [for(ext in suffixes) key+'.'+ext];
  var libraries=CodenameModAssets.roots;
  if(library!=null && library!='') {
   var selected=libraries.filter(root->CodenameModLayout.libraryNames(root).contains(library));
   // A named native library can also be a directory inside an asset layer.
   var nested:Array<String>=[];
   var name=CodenameData.safePath(library);
   for(root in libraries) if(FileSystem.exists(root+'/'+name) && FileSystem.isDirectory(root+'/'+name)) nested.push(root+'/'+name);
   libraries=nested.concat(selected);
   if(libraries.length==0) libraries=CodenameModAssets.roots;
  }
  // Resolve every format in an overlay before falling through to the next.
  for(root in libraries) for(path in paths) {
   var file=CodenameModAssets.find(path,[root]);
   if(file!=null && !FileSystem.isDirectory(file)) return file;
  }
  return paths[0];
 }
}
