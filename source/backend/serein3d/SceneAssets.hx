package backend.serein3d;

#if SEREIN_3D
import openfl.display.BitmapData;
import openfl.geom.Matrix;
import openfl.utils.Assets;
import openfl.utils.ByteArray;

/** Uses the engine's active-mod/global-mod/bundled asset resolution. */
class SceneAssets
{
    public static function bytes(relative:String):ByteArray
    {
        relative = SceneDefinition.relativePath(relative);
        var path = Paths.getPath(relative, BINARY);
        #if sys
        if (sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path))
            return ByteArray.fromBytes(sys.io.File.getBytes(path));
        #end
        if (Assets.exists(path, BINARY)) return Assets.getBytes(path);
        throw '3D asset not found: ' + relative;
    }

    public static function bitmap(relative:String):BitmapData
    {
        relative = SceneDefinition.relativePath(relative);
        var path = Paths.getPath(relative, IMAGE);
        var bitmap:BitmapData = null;
        #if sys
        if (sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path)) bitmap = BitmapData.fromFile(path);
        #end
        if (bitmap == null && Assets.exists(path, IMAGE)) bitmap = Assets.getBitmapData(path).clone();
        if (bitmap == null) throw '3D texture not found: ' + relative;
        // Stage3D baseline textures require power-of-two sizes. Keep shared asset bitmaps untouched.
        var width = textureSize(bitmap.width);
        var height = textureSize(bitmap.height);
        if (width == bitmap.width && height == bitmap.height) return bitmap;
        var resized = new BitmapData(width, height, true, 0);
        resized.draw(bitmap, new Matrix(width / bitmap.width, 0, 0, height / bitmap.height), null, null, null, true);
        bitmap.dispose();
        return resized;
    }

    static function textureSize(size:Int):Int
    {
        var result = 1;
        while (result < size && result < 2048) result <<= 1;
        return result;
    }
}
#end
