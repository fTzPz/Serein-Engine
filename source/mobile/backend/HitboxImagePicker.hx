package mobile.backend;

import mobile.objects.HitboxStyle;
import openfl.display.BitmapData;
import openfl.display.PNGEncoderOptions;
import haxe.io.Path;

/** One user-selected image; cancelled/invalid imports preserve the old skin. */
class HitboxImagePicker
{
    public var busy(default, null):Bool = false;
    var report:Bool->String->Void;
    #if android
    var openImage:Dynamic;
    var takeResult:Dynamic;
    #end

    public function new(report:Bool->String->Void)
    {
        this.report = report;
    }

    public function browse():Void
    {
        if (busy) return;
        busy = true;
        try
        {
            #if android
            openImage = lime.system.JNI.createStaticMethod('org/serein/engine/HitboxImageActivity', 'openImage', '()V');
            takeResult = lime.system.JNI.createStaticMethod('org/serein/engine/HitboxImageActivity', 'takeResult', '()Ljava/lang/String;');
            openImage();
            #else
            finish(false, 'Mobile controls are available in the Android build.');
            #end
        }
        catch (error:Dynamic) finish(false, 'Could not open images: ' + Std.string(error));
    }

    public function update():Void
    {
        #if android
        if (!busy || takeResult == null) return;
        try
        {
            var result:String = takeResult();
            if (result == null || result.length == 0) return;
            var value:Dynamic = haxe.Json.parse(result);
            if (value.path != null) accept(Std.string(value.path), true);
            else finish(false, value.error != null ? Std.string(value.error) : 'Image selection cancelled.');
        }
        catch (error:Dynamic) finish(false, 'Image selection failed: ' + Std.string(error));
        #end
    }

    function accept(path:String, temporary:Bool):Void
    {
        var bitmap:BitmapData = null;
        var staging:String = null;
        var backup:String = null;
        var destination = HitboxStyle.imagePath();
        var hadImage = false;
        var success = false;
        var message:String;
        try
        {
            if (!FileSystem.exists(path) || FileSystem.isDirectory(path)) throw 'Choose an image file.';
            // Android's picker checks the 16 MiB input limit before decoding WEBP
            // to PNG. The temporary decoded image can be larger than its source.
            var limit = temporary ? 80 * 1024 * 1024 : 16 * 1024 * 1024;
            if (FileSystem.stat(path).size > limit) throw 'Choose an image smaller than 16 MiB.';
            bitmap = BitmapData.fromBytes(openfl.utils.ByteArray.fromBytes(File.getBytes(path)));
            if (bitmap == null || bitmap.width < 1 || bitmap.height < 1) throw 'This image could not be decoded.';
            if (bitmap.width > 4096 || bitmap.height > 4096) throw 'Use an image up to 4096 x 4096 pixels.';
            FileSystem.createDirectory(Path.directory(destination));
            var suffix = '.import-' + Std.random(0x3FFFFFFF);
            staging = destination + suffix;
            backup = destination + suffix + '.previous';
            var png = bitmap.encode(bitmap.rect, new PNGEncoderOptions());
            if (png == null || png.length == 0) throw 'The image could not be saved.';
            File.saveBytes(staging, png);
            hadImage = FileSystem.exists(destination);
            if (hadImage) FileSystem.rename(destination, backup);
            try FileSystem.rename(staging, destination)
            catch (error:Dynamic)
            {
                if (hadImage) FileSystem.rename(backup, destination);
                throw error;
            }
            success = true;
            HitboxStyle.reloadImage();
            ClientPrefs.data.hitboxStyle = 'Image';
            ClientPrefs.saveSettings();
            message = 'Image imported. Style switched to Image.';
        }
        catch (error:Dynamic) message = 'Import failed: ' + Std.string(error);
        if (bitmap != null) bitmap.dispose();
        clean(staging);
        if (success) clean(backup);
        if (temporary) clean(path);
        finish(success, message);
    }

    static function clean(path:String):Void
    {
        if (path == null) return;
        try {if (FileSystem.exists(path)) FileSystem.deleteFile(path);} catch (_:Dynamic) {}
    }

    function finish(ok:Bool, message:String):Void
    {
        busy = false;
        report(ok, message);
    }
}
