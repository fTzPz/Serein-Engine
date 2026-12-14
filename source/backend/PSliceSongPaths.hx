package backend;

using StringTools;

typedef PSliceChartPath = {var folder:String; var chart:String;}

/** P-Slice keeps Erect charts in a separate song folder. */
class PSliceSongPaths
{
 public static function resolve(folder:String, chart:String, exists:String->Bool, allowRemixFolders:Bool = true):PSliceChartPath
 {
  var direct = {folder:folder, chart:chart};
  if(exists(folder + '/' + chart)) return direct;
  // Psych accepts both the suffix-free Normal chart and an explicit -normal.
  // Menu availability must resolve the same file that Song.getChart will load.
  var normal = normalAlias(folder, chart);
  if(normal != null && exists(folder + '/' + normal)) return {folder:folder, chart:normal};
  if(!allowRemixFolders) return direct;
  for(difficulty in ['erect', 'nightmare'])
   if(chart == folder + '-' + difficulty)
   {
    var remix = folder.endsWith('-erect') ? folder : folder + '-erect';
    var remixChart = remix + '-' + difficulty;
    if(exists(remix + '/' + remixChart)) return {folder:remix, chart:remixChart};
   }
  return direct;
 }

 public static function normalAlias(folder:String, chart:String):Null<String>
 {
  if(chart == folder) return folder + '-normal';
  if(chart == folder + '-normal') return folder;
  return null;
 }

 public static function available(songs:Array<String>, difficulties:Array<String>, exists:String->Bool):Array<String>
 {
  return [for(difficulty in difficulties) if(hasAll(songs, difficulty, exists)) difficulty];
 }

 static function hasAll(songs:Array<String>, difficulty:String, exists:String->Bool):Bool
 {
  if(difficulty == null || difficulty.trim().length == 0) return false;
  var key = Paths.formatToSongPath(difficulty.trim());
  var suffix = key == 'normal' ? '' : '-' + key;
  for(song in songs)
  {
   var path = resolve(song, song + suffix, exists);
   if(!exists(path.folder + '/' + path.chart)) return false;
  }
  return true;
 }

 // Serein v1: preserve chart-declared P-Slice stages and their source offsets.
 // StageData loads the bundled JSON stage's objects and character/camera positions.
 // Interactive native stage behaviors not represented in JSON still need porting.
 public static function psychStage(stage:String):String
 {
  return stage;
 }
}
