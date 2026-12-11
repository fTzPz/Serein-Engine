package funkin.savedata;

import backend.codename.CodenameCompat;
import flixel.FlxG;
import haxe.Serializer;
import haxe.Unserializer;

/** Codename score types and persistence, isolated from Psych and other packs.
 * The public schema follows CodenameEngine's FunkinSave (see licenses/). */
@:keep
class FunkinSave
{
 public static var highscores(get,never):CodenameScoreMap;
 static var scores:CodenameScoreMap = new CodenameScoreMap();
 static var scope:String = null;
 static function get_highscores():CodenameScoreMap {init();return scores;}

 public static function init():Void
 {
  var next=CodenameCompat.packFolder;
  if(scope==next) return;
  scope=next;scores=new CodenameScoreMap();
  load();
 }
 public static function load():Void
 {
  scores=new CodenameScoreMap();
  var stored:Dynamic=FlxG.save.data.codenameHighscores;
  if(stored==null) return;
  var records:Dynamic=Reflect.field(stored,key());
  if(!Std.isOfType(records,Array)) return;
  for(record in (cast records:Array<Dynamic>)) try {
   var entry:HighscoreEntry=Unserializer.run(record.entry);
   var score:SongScore=Unserializer.run(record.score);
   if(entry!=null && score!=null) scores.set(entry,score);
  } catch(error:Dynamic) {}
 }
 static function key():String return 'pack_'+haxe.crypto.Md5.encode(scope==null ? '' : scope);
 public static function flush():Void
 {
  init();
  if(FlxG.save.data.codenameHighscores==null) FlxG.save.data.codenameHighscores={};
  var records:Array<Dynamic>=[];
  for(entry=>score in scores) records.push({entry:Serializer.run(entry),score:Serializer.run(score)});
  Reflect.setField(FlxG.save.data.codenameHighscores,key(),records);
  FlxG.save.flush();
 }
 public static function getSongEntry(name:String,diff:String,?variation:String,?changes:Array<HighscoreChange>):HighscoreEntry
  return HSongEntry(name.toLowerCase(),diff.toLowerCase(),variation==null ? '' : variation,changes==null ? [] : changes);
 public static function getSongHighscore(name:String,diff:String,?variation:String,?changes:Array<HighscoreChange>):SongScore
  return safeGetHighscore(getSongEntry(name,diff,variation,changes));
 public static function getWeekHighscore(name:String,diff:String):SongScore
  return safeGetHighscore(HWeekEntry(name.toLowerCase(),diff.toLowerCase()));
 public static function safeGetHighscore(entry:HighscoreEntry):SongScore
 {
  var score=highscores.get(entry);
  return score==null ? {score:0,accuracy:0,misses:0,hits:[],date:null} : score;
 }
 public static function setSongHighscore(name:String,diff:String,?variation:String,highscore:SongScore,?changes:Array<HighscoreChange>,force:Bool=false):Bool
 {
  var entry=getSongEntry(name,diff,variation,changes);
  var old=safeGetHighscore(entry);
  if(!force && old.date!=null && old.score>=highscore.score) return false;
  scores.set(entry,highscore);flush();return true;
 }
}

/** Public, non-inline iterators are required by interpreted key/value loops. */
@:keep
class CodenameScoreMap implements haxe.Constraints.IMap<HighscoreEntry,SongScore>
{
 var data:haxe.ds.EnumValueMap<HighscoreEntry,SongScore> = new haxe.ds.EnumValueMap();
 public function new() {}
 public function set(key:HighscoreEntry,value:SongScore):Void data.set(key,value);
 public function get(key:HighscoreEntry):SongScore return data.get(key);
 public function exists(key:HighscoreEntry):Bool return data.exists(key);
 public function remove(key:HighscoreEntry):Bool return data.remove(key);
 public function keys():Iterator<HighscoreEntry> return data.keys();
 public function iterator():Iterator<SongScore> return data.iterator();
 public function keyValueIterator():KeyValueIterator<HighscoreEntry,SongScore> return data.keyValueIterator();
 public function clear():Void data.clear();
 public function toString():String return data.toString();
 public function copy():haxe.Constraints.IMap<HighscoreEntry,SongScore>
 {
  var result=new CodenameScoreMap();
  for(key=>value in data) result.set(key,value);
  return result;
 }
}

enum HighscoreEntry {
 HWeekEntry(weekName:String,difficulty:String);
 HSongEntry(songName:String,difficulty:String,variation:Null<String>,changes:Array<HighscoreChange>);
}
enum HighscoreChange { CCoopMode; COpponentMode; }
typedef SongScore = {var score:Int;var accuracy:Float;var misses:Int;var hits:Map<String,Int>;var date:String;}
