package backend.codename;

import sys.FileSystem;
import sys.io.File;
import haxe.io.Path;
using StringTools;

/** Deterministic overlay lookup shared by data, scripts, shaders, audio and NDLLs. */
class CodenameModAssets
{
 public static final extensions = ['hx','hscript','hxc','hxs','hsc','hsx','pack'];
 public static var roots(default,null):Array<String> = [];

 public static function mount(root:String):Void {
  roots=layers(root);
 }

 /** Resolve a mod without changing the running mod or executing its globals. */
 public static function layers(root:String):Array<String>
 {
  var low:Array<String>=[], normal:Array<String>=[], high:Array<String>=[];
  var addons:Map<String,String>=[];
  var addonBases=['codename_addons'];
  var engine=CodenameModLayout.engineRoot(root);
  if(engine!=null && engine!=root) addonBases.push(engine+'/addons');
  addonBases.push(root+'/addons');
  for(base in addonBases)
   for(name in entries(base)) if(FileSystem.isDirectory(base+'/'+name))
    addons.set(name.toLowerCase(),base+'/'+name);
  // A local addon replaces its shared copy, including the disabled marker.
  var names=[for(name in addons.keys()) name];names.sort(Reflect.compare);
  for(name in names)
  {
   var path=addons.get(name);
   if(FileSystem.exists(path+'/disabled')) continue;
   var list=name.startsWith('[low]') ? low : name.startsWith('[high]') ? high : normal;
   list.unshift(CodenameModLayout.assetRoot(path));
  }
  var main=[CodenameModLayout.assetRoot(root)];
  var inherited=CodenameModLayout.baseAssets(root);
  if(inherited!=null) main.push(inherited);
  return high.concat(normal).concat(main).concat(low);
 }

 /** Native Paths/Assets callers may include the engine's assets prefix. */
 public static function assetKey(key:String):String
 {
  key=CodenameData.safePath(key);
  return key.startsWith('assets/') ? CodenameData.safePath(key.substr(7)) : key;
 }

 public static function clear():Void {roots=[];}

 public static function entries(path:String):Array<String>
 {
  if(!FileSystem.exists(path) || !FileSystem.isDirectory(path)) return [];
  var names=FileSystem.readDirectory(path).filter(n->!n.startsWith('.'));
  names.sort(compareNames);
  return names;
 }

 static function compareNames(a:String,b:String):Int {
  var order=Reflect.compare(a.toLowerCase(),b.toLowerCase());
  return order==0 ? Reflect.compare(a,b) : order;
 }

 // Exact paths win; a folded match must be unique. Resolve each directory
 // component, not only the filename. Avoid stale folder listings after import.
 static function within(root:String,key:String):String
 {
  if(key=='') return CodenameModLayout.directory(root) ? root : null;
  var current=root;
  for(part in key.split('/')) {
   if(!CodenameModLayout.directory(current)) return null;
   var exact=current+'/'+part;
   if(FileSystem.exists(exact)) {current=exact;continue;}
   var matched:String=null;
   for(name in entries(current)) if(name.toLowerCase()==part.toLowerCase()) {
    if(matched!=null) return null;
    matched=name;
   }
   if(matched==null) return null;
   current+='/'+matched;
  }
  return FileSystem.exists(current) ? current : null;
 }

 static function folderIn(root:String,key:String):String
 {
  var path=within(root,key);
  return path!=null && CodenameModLayout.directory(path) ? path : null;
 }

 public static function find(key:String,?libraries:Array<String>):String
 {
  key=assetKey(key);
  for(root in (libraries==null ? roots : libraries)) {
   var path=within(root,key);
   if(path!=null) return path;
  }
  return null;
 }

 public static function script(key:String,?libraries:Array<String>):String
 {
  key=assetKey(key);
  var ext=Path.extension(key).toLowerCase();
  var order=extensions;
  if(extensions.contains(ext)) {
   key=Path.withoutExtension(key);
   order=[ext].concat(extensions.filter(value->value!=ext));
  }
  var directory=Path.directory(key),stem=Path.withoutDirectory(key);
  // Library priority wins even when the requested extension differs. Keep the
  // physical filename so uppercase extensions also work on case-sensitive hosts.
  for(root in (libraries==null ? roots : libraries))
  {
   var folder=folderIn(root,directory);
   if(folder==null) continue;
   var names=entries(folder);
   for(extension in order) for(name in names)
    if(Path.withoutExtension(name).toLowerCase()==stem.toLowerCase() && Path.extension(name).toLowerCase()==extension) {
     var file=folder+'/'+name;
     if(!FileSystem.isDirectory(file)) return file;
    }
  }
  return null;
 }

 /** Overlay-aware directory names for song discovery; no mount side effects. */
 public static function folders(folder:String,?libraries:Array<String>):Array<String>
 {
  folder=assetKey(folder);
  var names:Map<String,String>=[];
  for(root in (libraries==null ? roots : libraries)) {
   var physical=folderIn(root,folder);
   if(physical==null) continue;
   for(name in entries(physical))
    if(FileSystem.isDirectory(physical+'/'+name) && !names.exists(name.toLowerCase())) names.set(name.toLowerCase(),name);
  }
  var keys=[for(name in names.keys()) name];keys.sort(Reflect.compare);
  return [for(key in keys) names.get(key)];
 }

 public static function files(folder:String,extension:String,?libraries:Array<String>):Array<String>
 {
  folder=assetKey(folder);extension=extension.toLowerCase();
  var names:Map<String,String>=[];
  for(root in (libraries==null ? roots : libraries)) {
   var physical=folderIn(root,folder);
   if(physical==null) continue;
   for(name in entries(physical))
    if(Path.extension(name).toLowerCase()==extension && !FileSystem.isDirectory(physical+'/'+name) && !names.exists(name.toLowerCase()))
     names.set(name.toLowerCase(),physical+'/'+name);
  }
  var keys=[for(name in names.keys()) name];keys.sort(Reflect.compare);
  return [for(key in keys) names.get(key)];
 }

 /** Lists logical paths once; an overlay never runs the shadowed script twice. */
 public static function scripts(folder:String, recursive:Bool=false):Array<String>
 {
  folder=assetKey(folder);
  var keys:Map<String,String>=[];
  function visit(physical:String,rel:String)
  {
   var names=entries(physical);
   names.sort(function(a,b) {
    var stem=compareNames(Path.withoutExtension(a),Path.withoutExtension(b));
    return stem!=0 ? stem : extensions.indexOf(Path.extension(a).toLowerCase())-extensions.indexOf(Path.extension(b).toLowerCase());
   });
   for(name in names)
   {
    var key=rel+'/'+name, path=physical+'/'+name;
    if(FileSystem.isDirectory(path)) { if(recursive) visit(path,key); continue; }
    if(!extensions.contains(Path.extension(name).toLowerCase()) || name.startsWith('LIB_')) continue;
    var stem=Path.withoutExtension(key).toLowerCase();
    if(!keys.exists(stem)) keys.set(stem,path);
   }
  }
  for(root in roots) {
   var physical=folderIn(root,folder);
   if(physical!=null) visit(physical,folder);
  }
  var names=[for(k in keys.keys()) k];
  names.sort((a,b)->Reflect.compare(a.toLowerCase(),b.toLowerCase()));
  return [for(k in names) keys.get(k)];
 }

 public static function owns(path:String):Bool
 {
  path=path.replace('\\','/');
  for(root in roots) if(path.startsWith(root+'/')) return true;
  return false;
 }

 public static function read(key:String):String
 {
  var path=find(key);
  return path==null ? null : File.getContent(path);
 }
}
