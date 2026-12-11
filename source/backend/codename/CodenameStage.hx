package backend.codename;

/** Stage script owner: named sprites and drawing operations point to the live state. */
@:access(states.PlayState)
class CodenameStage
{
 public var game:PlayState;
 public var stageName:String;
 public var characterPoses:Map<String,Dynamic>=[];
 public var stageSprites(get,never):Map<String,Dynamic>;
 function get_stageSprites():Map<String,Dynamic> return game.variables;
 public var defaultZoom(get,set):Float;
 function get_defaultZoom():Float return game.defaultCamZoom;
 function set_defaultZoom(value:Float):Float return game.defaultCamZoom=value;
 public function new(game:PlayState) {
  this.game=game;stageName=PlayState.curStage;
  var path=CodenameModAssets.find('data/stages/'+stageName+'.xml');
  if(path!=null) characterPoses=CodenameData.stage(File.getContent(path),CodenameCompat.chart).codenameCharacterPoses;
 }
 public function getSprite(name:String):Dynamic return game.variables.get(name);
 public function beatHit(beat:Int):Void for(sprite in game.variables)
  if(Reflect.hasField(sprite,'beatAnims')) Reflect.callMethod(sprite,Reflect.field(sprite,'beatHit'),[beat]);
 public function add(sprite:flixel.FlxBasic):flixel.FlxBasic return game.add(sprite);
 public function remove(sprite:flixel.FlxBasic,splice:Bool=false):flixel.FlxBasic return game.remove(sprite,splice);
 public function insert(index:Int,sprite:flixel.FlxBasic):flixel.FlxBasic return game.insert(index,sprite);
}
