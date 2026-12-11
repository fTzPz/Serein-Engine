package backend.codename;

import flixel.FlxSprite;
import flixel.util.FlxColor;

/** Methods supplied by Codename's Flixel fork, on ordinary Psych sprites.
 * Only used when a sprite has no native implementation of that method. */
class CodenameSpriteTools {
 public static function owner(item:Dynamic,root:Dynamic):Dynamic {
  var visited=new haxe.ds.ObjectMap<Dynamic,Bool>();
  function search(group:Dynamic):Dynamic {
   if(group==null || visited.exists(group)) return null;visited.set(group,true);
   var members:Array<Dynamic>=Reflect.getProperty(group,'members');
   if(members==null) {var inner=Reflect.getProperty(group,'group');return inner==null ? null : search(inner);}
   if(members.contains(item)) return group;
   for(member in members) {var found=search(member);if(found!=null) return found;}
   return null;
  }
  return search(root);
 }
 public static function method(sprite:FlxSprite,name:String):Dynamic {
  return switch(name) {
   case 'makeSolid': function(width:Float,height:Float,color:FlxColor=FlxColor.WHITE,unique:Bool=false,?key:String):FlxSprite {
    sprite.makeGraphic(1,1,color,unique,key);sprite.scale.set(Std.int(width),Std.int(height));sprite.updateHitbox();return sprite;
   };
   case 'addAnim': function(name:String,prefix:String,frameRate:Float=24,?looped:Bool,?forced:Bool,?indices:Array<Int>,x:Float=0,y:Float=0,?animType:Dynamic,animateAtlasLabel:Bool=false):Dynamic {
    if(indices!=null && indices.length>0) sprite.animation.addByIndices(name,prefix,indices,'',frameRate,looped==true);
    else sprite.animation.addByPrefix(name,prefix,frameRate,looped==true);
    var addOffset=Reflect.field(sprite,'addOffset');
    if(Reflect.isFunction(addOffset)) Reflect.callMethod(sprite,addOffset,[name,x,y]);
    if(forced==true) sprite.animation.play(name,true);
    return sprite.animation.getByName(name);
   };
   case 'playAnim': Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic {
    var context=args.length>2 ? args[2] : null;
    var reverse=Std.isOfType(context,Bool) ? context==true : args.length>3 && args[3]==true;
    var frame=Std.isOfType(context,Bool) ? (args.length>3 ? args[3] : 0) : (args.length>4 ? args[4] : 0);
    sprite.animation.play(args[0],args.length>1 && args[1]==true,reverse,frame);
    return null;
   });
   case 'hasAnim','hasAnimation': sprite.animation.exists;
   case 'getAnim': sprite.animation.getByName;
   case 'removeAnim','removeAnimation': sprite.animation.remove;
   case 'getAnimName': function():String return sprite.animation.curAnim==null ? '' : sprite.animation.curAnim.name;
   case 'isAnimFinished': function():Bool return sprite.animation.curAnim==null || sprite.animation.curAnim.finished;
   case 'isAnimReversed': function():Bool return sprite.animation.curAnim!=null && sprite.animation.curAnim.reversed;
   case 'getNameList': sprite.animation.getNameList;
   case 'stopAnim','stopAnimation': sprite.animation.stop;
   default: null;
  };
 }
}
