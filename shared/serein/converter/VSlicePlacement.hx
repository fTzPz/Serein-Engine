package serein.converter;

/** Original V-Slice foot-origin geometry. Only apply to native geometry with
 * the measured, scaled idle bounds; never substitute legacy Psych dimensions. */
class VSlicePlacement {
    public static function calculate(feetX:Float, feetY:Float, idleWidth:Float, idleHeight:Float,
        offsetX:Float, offsetY:Float, characterCameraX:Float, characterCameraY:Float,
        stageCameraX:Float, stageCameraY:Float):Dynamic {
        for (n in [feetX,feetY,idleWidth,idleHeight,offsetX,offsetY,characterCameraX,characterCameraY,stageCameraX,stageCameraY])
            if(!Math.isFinite(n))return null;
        if(idleWidth<=0||idleHeight<=0)return null;
        var x=feetX-idleWidth/2+offsetX;
        var y=feetY-idleHeight+offsetY;
        return {x:x,y:y,cameraX:x+idleWidth/2+characterCameraX+stageCameraX,
            cameraY:y+idleHeight/2+characterCameraY+stageCameraY};
    }
}
