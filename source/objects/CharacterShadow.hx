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
  if (frames != owner.frames) frames = owner.frames;
  frame = owner.frame;
  x = owner.x + settings.offset[0];
  y = owner.y + settings.offset[1];
  origin.copyFrom(owner.origin);
  offset.copyFrom(owner.offset);
  scale.set(owner.scale.x * settings.scale[0], owner.scale.y * settings.scale[1]);
  skew.set(settings.skew[0], settings.skew[1]);
  flipX = owner.flipX != settings.flipX;
  flipY = owner.flipY != settings.flipY;
  angle = owner.angle;
  alpha = owner.alpha * CharacterShadowData.ALPHA;
  visible = owner.visible && settings.enabled;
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
