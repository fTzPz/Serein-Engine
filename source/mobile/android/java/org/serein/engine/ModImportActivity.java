package org.serein.engine;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.widget.Toast;
import android.database.Cursor;
import android.provider.OpenableColumns;
import java.io.*;
import java.util.*;
import java.util.zip.*;

/** Uses Android's file picker so mod imports do not require broad storage access. */
public class ModImportActivity extends Activity {
    public void onCreate(Bundle bundle) {
        super.onCreate(bundle);
        if (bundle == null) {
            Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
            intent.addCategory(Intent.CATEGORY_OPENABLE); intent.setType("*/*");
            startActivityForResult(intent, 106);
        }
    }
    protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request != 106 || result != RESULT_OK || data == null || data.getData() == null) {finish();return;}
        Toast.makeText(this, "Importing mod…", Toast.LENGTH_SHORT).show();
        new Thread(() -> {
            File temporary = null;
            try {
                String name = "imported-mod";
                try (Cursor cursor = getContentResolver().query(data.getData(), null, null, null, null)) {
                    if (cursor != null && cursor.moveToFirst()) {
                        int column = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                        if (column >= 0) name = cursor.getString(column);
                    }
                }
                name = name.replaceAll("(?i)\\.zip$", "").replaceAll("[^a-zA-Z0-9_ .-]", "_");
                if (name.length() == 0 || name.equals(".") || name.equals("..")) name = "imported-mod";
                File root = MobileBridge.storageRoot();
                File parent = new File(root, "mods");
                parent.mkdirs(); File destination = new File(parent, name);
                if (destination.exists()) destination = new File(parent, name + "-" + System.currentTimeMillis());
                temporary = File.createTempFile("mod-import-", ".zip", getCacheDir());
                try (InputStream in = getContentResolver().openInputStream(data.getData()); OutputStream out = new FileOutputStream(temporary)) {
                    byte[] buffer = new byte[131072]; int n;
                    while ((n = in.read(buffer)) != -1) out.write(buffer, 0, n);
                }
                ModArchive.extract(temporary, destination);
                message("Mod imported. Reopen the Mods menu to refresh.");
            } catch (Exception e) {message("Import failed: " + e.getMessage());}
            finally {if (temporary != null) temporary.delete();runOnUiThread(this::finish);}
        }, "Psych-mod-import").start();
    }
    private void message(String text) {runOnUiThread(() -> Toast.makeText(this, text, Toast.LENGTH_LONG).show());}
}
