package objects;

import backend.CharacterShadowData;
import backend.CharacterShadowData.CharacterShadowSettings;
import flixel.FlxSprite;
import flixel.FlxCamera;
import flixel.addons.effects.FlxSkewedSprite;

/** Reuses the owner's current frame; there is no second animation timeline. */
class CharacterShadow extends FlxSkewedSprite
{
 public function new()
 {
  super();
  active = false;
  color = 0xFF000000;
 }

 public function syncFrom(owner:FlxSprite, settings:CharacterShadowSettings):Void
 {
  if (owner == null || settings == null || !settings.enabled || owner.frames == null || owner.frame == null)
  {
   visible = false;
   return;
  }
  if (frames != owner.frames) frames = owner.frames;
  frame = owner.frame;
  x = owner.x + CharacterShadowData.component(settings.offset,0,5,-9000,9000);
  y = owner.y + CharacterShadowData.component(settings.offset,1,240,-9000,9000);
  origin.copyFrom(owner.origin);
  offset.copyFrom(owner.offset);
  scale.set(owner.scale.x * CharacterShadowData.component(settings.scale,0,1,0,10), owner.scale.y * CharacterShadowData.component(settings.scale,1,0.4,0,10));
  skew.set(CharacterShadowData.component(settings.skew,0,0,-89,89), CharacterShadowData.component(settings.skew,1,0,-89,89));
  flipX = owner.flipX != settings.flipX;
  flipY = owner.flipY != settings.flipY;
  angle = owner.angle;
  // Full color reuses the actual texture frame and its ordinary sprite tint.
  // Never reuse the owner's transform object by reference.
  color = settings.reflection == true ? owner.color : 0xFF000000;
  alpha = owner.alpha * CharacterShadowData.opacity(settings);
  visible = owner.visible && settings.enabled && alpha > 0 && scale.x != 0 && scale.y != 0;
  cameras = owner.cameras;
  scrollFactor.copyFrom(owner.scrollFactor);
  antialiasing = owner.antialiasing;
 }

 // A skewed silhouette can enter the camera while its unskewed frame is outside.
 override public function isOnScreen(?camera:FlxCamera):Bool return true;

 override public function draw():Void
 {
  if (visible) super.draw();
 }
}
