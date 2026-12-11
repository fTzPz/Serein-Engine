package backend.codename;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.math.FlxPoint;
import flixel.addons.effects.FlxSkewedSprite;
import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import flixel.util.FlxDestroyUtil;

/** Codename draw hooks over Flixel's skew renderer. A hook may draw twice,
 * as Shucks' Shadow does, without recursively invoking itself. */
@:keep
class CodenameSkewedSprite extends FlxSkewedSprite {
 public var onDraw:FlxSprite->Void;
 public var forceIsOnScreen:Bool=false;
 public var frameOffset:FlxPoint=FlxPoint.get();
 public var zoomFactor:Float=1;
 var insideDrawHook=false;
 override public function destroy():Void {
  onDraw=null;frameOffset=FlxDestroyUtil.put(frameOffset);super.destroy();
 }
 override function drawComplex(camera:FlxCamera):Void {
  _frame.prepareMatrix(_matrix,FlxFrameAngle.ANGLE_0,checkFlipX(),checkFlipY());
  _matrix.translate(-origin.x,-origin.y);_matrix.scale(scale.x,scale.y);
  if(matrixExposed) _matrix.concat(transformMatrix);
  else {
   if(bakedRotationAngle<=0) {updateTrig();if(angle!=0) _matrix.rotateWithTrig(_cosAngle,_sinAngle);}
   updateSkewMatrix();_matrix.concat(_skewMatrix);
  }
  getScreenPosition(_point,camera);_point.subtract(offset.x+frameOffset.x,offset.y+frameOffset.y);_point.add(origin.x,origin.y);
  _matrix.translate(_point.x,_point.y);
  if(zoomFactor!=1 && camera.zoom!=0) {
   var factor=(1-zoomFactor)/camera.zoom+zoomFactor;
   var ox=camera.width*0.5,oy=camera.height*0.5;
   _matrix.setTo(_matrix.a*factor,_matrix.b*factor,_matrix.c*factor,_matrix.d*factor,
    (_matrix.tx-ox)*factor+ox,(_matrix.ty-oy)*factor+oy);
  }
  if(isPixelPerfectRender(camera)) {_matrix.tx=Math.floor(_matrix.tx);_matrix.ty=Math.floor(_matrix.ty);}
  camera.drawPixels(_frame,framePixels,_matrix,colorTransform,blend,antialiasing,shader);
 }
 override public function isOnScreen(?camera:FlxCamera):Bool return forceIsOnScreen || super.isOnScreen(camera);
 override public function draw():Void {
  if(onDraw!=null && !insideDrawHook) {
   insideDrawHook=true;
   try onDraw(this) catch(error:Dynamic) {
    onDraw=null;
    #if HSCRIPT_ALLOWED
    CodenameBindings.report("sprite.onDraw","draw",error);
    #else
    trace(error);
    #end
    super.draw();
   }
   insideDrawHook=false;
  } else super.draw();
 }
}

