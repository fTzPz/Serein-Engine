package backend;

using StringTools;

/** Stable chart IDs: opponent 0, player 1, GF 2, additional lines 3 and above.
 * Additional lines use absolute columns 12+; section ownership never remaps them. */
class ChartStrumlines
{
 public static function lineForColumn(column:Int):Int
  return column < 4 ? 1 : column < 8 ? 0 : Std.int(column / 4);
 public static function columnStart(id:Int):Int return id == 0 ? 4 : id == 1 ? 0 : id * 4;
 public static function list(song:Dynamic, initialize:Bool=false):Array<Dynamic>
 {
  var value=Reflect.field(song,'jsliceStrumLines');
  if(Std.isOfType(value,Array) && (cast value:Array<Dynamic>).length>=3) return cast value;
  if(!initialize) return [];
  var result:Array<Dynamic>=[
   {name:'Opponent',type:0,characters:[song.player2],strumLinePos:0.17,strumScale:0.65,visible:true,inputPlayer:0},
   {name:'BF Player',type:1,characters:[song.player1],strumLinePos:0.83,strumScale:0.65,visible:true,inputPlayer:1},
   {name:'GF',type:2,characters:[song.gfVersion==null ? 'gf' : song.gfVersion],strumLinePos:0.5,strumScale:0.65,visible:true,inputPlayer:0}
  ];
  Reflect.setField(song,'jsliceStrumLines',result);return result;
 }
 public static function prepareSong(song:Dynamic):Void
 {
  var lines=list(song);
  if(lines.length==0) return;
  if(lines.length>32) throw 'Serein supports up to 32 four-key strumlines.';
  for(i in 0...lines.length) {
   var line=lines[i];
   if(line==null || !Std.isOfType(line.characters,Array) || line.type<0 || line.type>2 || (i<3 && line.type!=i)) throw 'Invalid Serein strumline '+i;
  }
  for(i in 0...3) {
   var chars:Array<Dynamic>=lines[i].characters;
   if(chars.length>0) Reflect.setField(song,i==0 ? 'player2' : i==1 ? 'player1' : 'gfVersion',Std.string(chars[0]));
  }
  for(section in (cast song.notes:Array<Dynamic>)) for(note in (cast section.sectionNotes:Array<Dynamic>))
   if(note[1]>=12 && lineForColumn(Std.int(note[1]))>=lines.length) throw 'Note references an unknown Serein strumline.';
 }
 public static function add(song:Dynamic,role:Int=2):Int
 {
  var lines=list(song,true),id=lines.length;
  lines.push({name:'Strumline '+id,type:role,characters:[role==1 ? 'bf' : role==0 ? 'dad' : 'gf'],
   strumLinePos:0.5,strumScale:0.65,visible:true,inputPlayer:0,actorSpacing:160,actorX:0,actorY:0});
  return id;
 }
 public static function characters(text:String):Array<String>
  return [for(value in text.split(',')) if(value.trim()!='') value.trim()];
 public static function player(line:Dynamic,opponent:Bool=false,coop:Bool=false):Int
 {
  if(line.inputPlayer!=null) return Std.int(Math.max(0,Math.min(2,line.inputPlayer)));
  var role=Std.int(line.type);
  if(coop && role==0) return 2;
  if(coop && role==1) return 1;
  return role==(opponent ? 0 : 1) ? 1 : 0;
 }
}
