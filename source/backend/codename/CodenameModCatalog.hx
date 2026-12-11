package backend.codename;

import haxe.Json;
import haxe.io.Path;
import sys.io.File;

typedef CodenameCatalogSong = {var folder:String;var name:String;var difficulties:Array<String>;}

/** Menu discovery uses the same overlays as gameplay, without loading scripts. */
class CodenameModCatalog
{
 public static function songs(root:String):Array<CodenameCatalogSong>
 {
  var libraries=CodenameModAssets.layers(root);
  var songs:Array<CodenameCatalogSong>=[];
  for(folder in CodenameModAssets.folders('songs',libraries))
  {
   var base='songs/'+folder;
   var diffs:Array<String>=[];
   for(file in CodenameModAssets.files(base+'/charts','json',libraries))
   {
    var name=Path.withoutExtension(Path.withoutDirectory(file));
    if(!['events','meta'].contains(name.toLowerCase())) diffs.push(name);
   }
   if(diffs.length==0) continue;
   var meta:Dynamic=null;
   try {
    var file=CodenameModAssets.find(base+'/meta.json',libraries);
    if(file!=null) meta=Json.parse(File.getContent(file));
   } catch(error:Dynamic) {}
   var ordered:Array<String>=[];
   if(meta!=null) for(value in CodenameData.list(meta.difficulties))
    for(diff in diffs) if(diff.toLowerCase()==Std.string(value).toLowerCase() && !ordered.contains(diff)) ordered.push(diff);
   for(diff in diffs) if(!ordered.contains(diff)) ordered.push(diff);
   songs.push({folder:folder,name:meta!=null && meta.displayName!=null ? Std.string(meta.displayName) : folder,difficulties:ordered});
  }
  return songs;
 }
}
