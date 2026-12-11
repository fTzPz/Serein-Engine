package org.serein.engine;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Bundle;
import org.haxe.extension.Extension;
import org.json.JSONObject;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;

/** Private picker for Touch Lab. Editor audio/JSON request tokens stay separate. */
public final class HitboxImageActivity extends Activity {
    private static String response = "";
    private static synchronized void complete(String key, String value) {
        try { response = new JSONObject().put(key, value).toString(); }
        catch (Exception ignored) { response = "{\"error\":\"Image import failed.\"}"; }
    }
    public static synchronized String takeResult() {
        String result = response; response = ""; return result;
    }
    public static void openImage() {
        synchronized (HitboxImageActivity.class) { response = ""; }
        Activity activity = Extension.mainActivity;
        if (activity == null) { complete("error", "Game activity is unavailable."); return; }
        activity.runOnUiThread(() -> {
            try { activity.startActivity(new Intent(activity, HitboxImageActivity.class)); }
            catch (Exception error) { complete("error", "Could not open the image picker."); }
        });
    }
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        if (state != null) return;
        try {
            Intent pick = new Intent(Intent.ACTION_OPEN_DOCUMENT);
            pick.addCategory(Intent.CATEGORY_OPENABLE);
            pick.setType("image/*");
            pick.putExtra(Intent.EXTRA_MIME_TYPES, new String[]{"image/png", "image/jpeg", "image/webp"});
            startActivityForResult(pick, 1);
        } catch (Exception error) { complete("error", "No image picker is available."); finish(); }
    }
    @Override protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request != 1) return;
        if (result != RESULT_OK || data == null || data.getData() == null) {
            complete("cancelled", "Image selection cancelled."); finish(); return;
        }
        new Thread(() -> {
            File input = null, output = null;
            Bitmap bitmap = null;
            boolean success = false;
            try {
                input = File.createTempFile("serein-touch-input-", ".image", getCacheDir());
                try (InputStream in = getContentResolver().openInputStream(data.getData());
                     FileOutputStream out = new FileOutputStream(input)) {
                    if (in == null) throw new IllegalArgumentException("Cannot read selected image.");
                    byte[] buffer = new byte[65536]; long total = 0; int count;
                    while ((count = in.read(buffer)) != -1) {
                        total += count;
                        if (total > 16L * 1024 * 1024) throw new IllegalArgumentException("Image exceeds 16 MiB.");
                        out.write(buffer, 0, count);
                    }
                }
                BitmapFactory.Options bounds = new BitmapFactory.Options(); bounds.inJustDecodeBounds = true;
                BitmapFactory.decodeFile(input.getAbsolutePath(), bounds);
                if (bounds.outWidth < 1 || bounds.outHeight < 1 || bounds.outWidth > 4096 || bounds.outHeight > 4096)
                    throw new IllegalArgumentException("Choose an image up to 4096 x 4096 pixels.");
                bitmap = BitmapFactory.decodeFile(input.getAbsolutePath());
                if (bitmap == null) throw new IllegalArgumentException("This image could not be decoded.");
                output = File.createTempFile("serein-touch-", ".png", getCacheDir());
                try (FileOutputStream out = new FileOutputStream(output)) {
                    if (!bitmap.compress(Bitmap.CompressFormat.PNG, 100, out))
                        throw new IllegalArgumentException("This image could not be converted to PNG.");
                }
                complete("path", output.getAbsolutePath()); success = true;
            } catch (Exception error) {
                complete("error", error.getMessage() == null ? "Image import failed." : error.getMessage());
            } finally {
                if (input != null) input.delete();
                if (!success && output != null) output.delete();
                if (bitmap != null) bitmap.recycle();
                runOnUiThread(this::finish);
            }
        }, "Serein-Touch-Image").start();
    }
}
