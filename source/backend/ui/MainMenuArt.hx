package backend.ui;

import openfl.display.BitmapData;
import openfl.geom.ColorTransform;
import openfl.geom.Point;
import openfl.utils.AssetType;
import openfl.utils.Assets;
#if sys
import sys.FileSystem;
#end

/** Pixel processing owns a fresh bitmap, outside the GPU-only sprite cache. */
class MainMenuArt
{
 public static function storySheet():BitmapData
 {
  var key = backend.Language.getFileTranslation('images/mainmenu106/story-mode') + '.png';
  var path = backend.Paths.getPath(key, AssetType.IMAGE, null, true);
  var art:BitmapData = null;
  #if sys
  if (FileSystem.exists(path)) art = BitmapData.fromFile(path);
  else
  #end
  art = Assets.getBitmapData(path, false);
  if (art == null) throw 'Missing main menu image: ' + path;
  var crop = art.getColorBoundsRect(0xFF000000, 0, false);
  if (crop.width <= 0 || crop.height <= 0) crop = art.rect;
  var width = Std.int(crop.width), height = Std.int(crop.height);
  var idle = new BitmapData(width, height, true, 0);
  idle.copyPixels(art, crop, new Point());
  var selected = idle.clone();
  selected.colorTransform(selected.rect, new ColorTransform(-1, -1, -1, 1, 255, 255, 255));
  var sheet = new BitmapData(width * 2, height, true, 0);
  sheet.copyPixels(idle, idle.rect, new Point());
  sheet.copyPixels(selected, selected.rect, new Point(width, 0));
  art.dispose();
  idle.dispose();
  selected.dispose();
  return sheet;
 }
}
