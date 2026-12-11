package mobile.backend;

/** Freeplay's two arrows and actions; X/Y and the main-menu overlay are omitted. */
class MenuControlLayout
{
 public static function buttons(width:Float,height:Float,freeplay:Bool=true):Array<Dynamic>
 {
  if(!freeplay) return [];
  var size=124.0;
  size=Math.min(size,Math.min(width/5,height/4));
  var gap=0.0;
  var bottom=height-size;
  var top=bottom-size-gap;
  var start=width-3*size-2*gap;
  var navSize=size;
  var navBottom=bottom;
  var navTop=top;
  return [
   {name:'UP',field:'buttonUp',x:0.0,y:navTop,size:navSize},
   {name:'DOWN',field:'buttonDown',x:0.0,y:navBottom,size:navSize},
   {name:'Z',field:'buttonZ',x:start+2*(size+gap),y:top,size:size},
   {name:'C',field:'buttonC',x:start,y:bottom,size:size},
   {name:'B',field:'buttonB',x:start+size+gap,y:bottom,size:size},
   {name:'A',field:'buttonA',x:start+2*(size+gap),y:bottom,size:size}
  ];
 }
}
