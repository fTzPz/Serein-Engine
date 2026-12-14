package backend.codename;

import sys.FileSystem;
import haxe.io.Path;
import sys.io.File;
using StringTools;

/** Reads extracted native folders without copying or renaming their contents. */
class CodenameModLayout
{
 public static function directory(path:String):Bool
  return FileSystem.exists(path) && FileSystem.isDirectory(path);

 public static function assetRoot(root:String):String
  return directory(root+'/assets') ? root+'/assets' : root;

 /** Identify a pack from its own native files, never inherited base songs. */
 public static function isCodenamePack(root:String):Bool
 {
  if(!directory(root)) return false;
  var assets=assetRoot(root);
  if(FileSystem.exists(assets+'/data/config/modpack.ini')) return true;
  for(song in CodenameModAssets.entries(assets+'/songs'))
   for(file in CodenameModAssets.entries(assets+'/songs/'+song+'/charts'))
    if(Path.extension(file).toLowerCase()=='json' && !directory(assets+'/songs/'+song+'/charts/'+file)
     && !['events','meta'].contains(Path.withoutExtension(file).toLowerCase())) return true;
  for(folder in ['data/characters','data/stages'])
   for(file in CodenameModAssets.entries(assets+'/'+folder))
    if(Path.extension(file).toLowerCase()=='xml' && !directory(assets+'/'+folder+'/'+file)) return true;
  if(directory(assets+'/data/global') || directory(assets+'/data/states') || FileSystem.exists(assets+'/data/global.hx')) return true;
  for(name in ['mod.json','pack.json']) try {
   var path=root+'/'+name;
   if(FileSystem.exists(path)) {
    var info:Dynamic=haxe.Json.parse(File.getContent(path));
    if(info!=null && info.engine!=null && Std.string(info.engine).toLowerCase().indexOf('codename')>=0) return true;
   }
  } catch(error:Dynamic) {}
  return false;
 }

 /** Standard J-slice installation: assets plus a shared mods/ folder. */
 public static function installedPacks(base:String):Array<String>
 {
  var result:Array<String>=[];
  if(isCodenamePack(base+'/assets')) result.push('assets');
  for(name in CodenameModAssets.entries(base+'/mods')) {
   var root=base+'/mods/'+name;
   // A complete engine distribution can have only shared base assets and
   // no base charts. Its native child mods must still be discoverable.
   if(isCodenamePack(root)) result.push('mods/'+name);
   if(directory(root+'/assets') && directory(root+'/mods'))
    for(child in CodenameModAssets.entries(root+'/mods'))
     if(isCodenamePack(root+'/mods/'+child)) result.push('mods/'+name+'/mods/'+child);
  }
  // Older user installs remain readable, but new installs need no legacy folder.
  var legacy=base+'/codename_mods';
  if(directory(legacy)) for(name in packs(legacy))
   if(name.split('/')[0]!='Compatibility-Test' && isCodenamePack(legacy+'/'+name)) result.push('codename_mods/'+name);
  return result;
 }

 public static function engineRoot(root:String):String
 {
  root=root.replace('\\','/');
  if(directory(root+'/assets') && directory(root+'/mods')) return root;
  if(Path.withoutDirectory(root)=='assets' && directory(Path.directory(root)+'/mods')) return Path.directory(root);
  var parent=Path.directory(root);
  while(parent!='')
  {
   if(Path.withoutDirectory(parent)=='mods')
   {
    var engine=Path.directory(parent);
    if(directory(engine+'/assets')) return engine;
   }
   var next=Path.directory(parent);
   if(next==parent) break;
   parent=next;
  }
  return null;
 }

 public static function baseAssets(root:String):String
 {
  var engine=engineRoot(root);
  if(engine==null) return null;
  var assets=engine+'/assets';
  return assets==assetRoot(root) ? null : assets;
 }

 /** Return mod-relative menu entries; the engine's own assets remain playable. */
 public static function packs(base:String):Array<String>
 {
  var result:Array<String>=[];
  var directEngine=directory(base+'/assets') && directory(base+'/mods');
  if(directEngine)
  {
   result.push('assets');
   for(mod in CodenameModAssets.entries(base+'/mods'))
    if(directory(base+'/mods/'+mod)) result.push('mods/'+mod);
  }
  for(name in CodenameModAssets.entries(base))
  {
   if(directEngine && ['assets','mods','addons','lua','manifest','plugins'].contains(name)) continue;
   var root=base+'/'+name;
   if(!directory(root)) continue;
   result.push(name);
   if(directory(root+'/assets') && directory(root+'/mods'))
    for(mod in CodenameModAssets.entries(root+'/mods'))
     if(directory(root+'/mods/'+mod)) result.push(name+'/mods/'+mod);
  }
  return result;
 }

 public static function libraryNames(path:String):Array<String>
 {
  var name=Path.withoutDirectory(path);
  if(name=='assets')
   return ['default',Path.withoutDirectory(Path.directory(path))];
  return [name.replace('[HIGH]','').replace('[LOW]','').trim()];
 }
}
