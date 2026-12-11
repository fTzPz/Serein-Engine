package backend.codename;

using StringTools;

/** Native Codename audio is resolved only for a selected Codename song. */
class CodenameAudio
{
 public static function find(active:Bool, song:String, difficulty:String, chart:Dynamic, meta:Dynamic, kind:String, ?postfix:String):String
 {
  if (!active || song == null || song == '') return null;
  var suffix = '';
  if (kind == 'Inst') suffix = meta != null && meta.instSuffix != null ? Std.string(meta.instSuffix) : '';
  else
  {
   var role = postfix == 'Opponent' ? 0 : 1;
   var index = chart == null ? -1 : CodenameData.roleIndex(chart, role);
   if (index >= 0)
   {
    var line = CodenameData.list(chart.strumLines)[index];
    if (line.vocalsSuffix != null) suffix = Std.string(line.vocalsSuffix);
   }
   if (suffix == '' && meta != null && meta.vocalsSuffix != null) suffix = Std.string(meta.vocalsSuffix);
   if (suffix == '' && postfix != null) suffix = '-' + postfix;
  }
  var candidates = names(kind, suffix, difficulty);
  // A shared Voices track must play only once, on the player channel.
  if (kind == 'Inst' || postfix == null || postfix == 'Player') candidates = candidates.concat(names(kind, '', difficulty));
  return resolve(song, candidates);
 }

 public static function line(active:Bool, song:String, difficulty:String, chart:Dynamic, index:Int):String
 {
  if (!active || song == null || song == '' || chart == null) return null;
  var lines = CodenameData.list(chart.strumLines);
  if (index < 0 || index >= lines.length || lines[index] == null) return null;
  var suffix = lines[index].vocalsSuffix == null ? '' : Std.string(lines[index].vocalsSuffix);
  return resolve(song, names('Voices', suffix, difficulty));
 }

 static function names(kind:String, suffix:String, difficulty:String):Array<String>
 {
  if (suffix.length > 0 && !suffix.startsWith('-')) suffix = '-' + suffix;
  var result:Array<String> = [];
  if (difficulty != null && difficulty != '') result.push(kind + suffix + '-' + difficulty + '.ogg');
  result.push(kind + suffix + '.ogg');
  return result;
 }

 static function resolve(song:String, candidates:Array<String>):String
 {
  var folder = 'songs/' + CodenameData.safePath(song) + '/song/';
  for (name in CodenameData.unique(candidates))
  {
   try CodenameData.safePath(name) catch(e:Dynamic) continue;
   var path = CodenameModAssets.find(folder + name);
   if (path != null) return path;
  }
  return null;
 }
}
