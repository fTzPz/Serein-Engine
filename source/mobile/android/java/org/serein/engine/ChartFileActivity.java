package org.serein.engine;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.provider.OpenableColumns;
import android.widget.EditText;
import org.haxe.extension.Extension;
import org.json.JSONObject;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

/** Storage Access Framework bridge. Audio stays binary; URI permissions are
 * consumed here and editors receive a private, readable cache copy. Request
 * tokens keep a late result from reaching a different or destroyed editor. */
public class ChartFileActivity extends Activity {
    private static String response = "";
    private static final Map<String, String> responses = new HashMap<>();
    private static final Set<String> pending = new HashSet<>();
    private static final Set<String> cancelled = new HashSet<>();
    private static final int PICK = 107, SAVE = 108;

    public static synchronized String takeResult() {
        String value = response; response = ""; return value;
    }
    public static synchronized String takeRequestResult(String token) {
        String value = responses.remove(token); return value == null ? "" : value;
    }
    public static synchronized void cancelRequest(String token) {
        if (token == null) return;
        if (pending.contains(token)) cancelled.add(token);
        String result = responses.remove(token);
        if (result != null) {
            try { discardTemporary(new JSONObject(result)); } catch (Exception ignored) {}
        }
    }
    private static void start(String mode, String path, String name, String mime, String token) {
        synchronized (ChartFileActivity.class) {
            if (token == null) response = "";
            else { pending.add(token); cancelled.remove(token); responses.remove(token); }
        }
        Activity activity = Extension.mainActivity;
        if (activity == null) { complete(token, result("error", "The game activity is unavailable.")); return; }
        activity.runOnUiThread(() -> {
            try {
                activity.startActivity(new Intent(activity, ChartFileActivity.class)
                    .putExtra("mode", mode).putExtra("exportPath", path)
                    .putExtra("name", name).putExtra("mime", mime).putExtra("token", token));
            } catch (Exception e) {
                if (path != null) new File(path).delete();
                complete(token, result("error", message(e)));
            }
        });
    }

    // Preserve the converter's original JNI ABI and JSON-text result.
    public static void openJson() { start("open", null, null, null, null); }
    public static void openZip() { start("zip", null, null, null, null); }
    public static void saveZip(String path) { start("save", path, "Serein-converted.zip", "application/zip", null); }
    public static void openAudio() { start("audio", null, null, null, null); }
    public static void openAudioFile(String token) { start("audio", null, null, null, token); }
    public static void openPngFile(String token) { start("png", null, null, null, token); }
    public static void openAtlasFile(String token) { start("atlas", null, null, null, token); }
    public static void openJsonFile(String token) { start("json-file", null, null, null, token); }
    public static void saveFile(String path, String name, String mime, String token) { start("save", path, name, mime, token); }
    public static void saveJson(String path, String name, String token) { start("save", path, name, "application/json", token); }

    /** Native text input for devices without a hardware keyboard. */
    public static void editText(String title, String value) { editTextRequest(title, value, null); }
    public static void editTextRequest(String title, String value, String token) {
        synchronized (ChartFileActivity.class) {
            if (token == null) response = "";
            else { pending.add(token); cancelled.remove(token); responses.remove(token); }
        }
        Activity activity = Extension.mainActivity;
        if (activity == null) { complete(token, result("error", "The game activity is unavailable.")); return; }
        activity.runOnUiThread(() -> {
            try {
                EditText input = new EditText(activity);
                input.setSingleLine(true);
                input.setText(value == null ? "" : value);
                input.setSelectAllOnFocus(true);
                AlertDialog dialog = new AlertDialog.Builder(activity).setTitle(title).setView(input)
                    .setPositiveButton("Apply", (d, which) -> complete(token, result("text", input.getText().toString())))
                    .setNegativeButton("Cancel", (d, which) -> complete(token, result("cancelled", true)))
                    .setOnCancelListener(d -> complete(token, result("cancelled", true))).create();
                dialog.setOnShowListener(d -> {
                    input.requestFocus();
                    if (dialog.getWindow() != null)
                        dialog.getWindow().setSoftInputMode(android.view.WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_VISIBLE);
                });
                dialog.show();
            } catch (Exception e) { complete(token, result("error", message(e))); }
        });
    }

    private static String message(Exception error) { return error.getMessage() == null ? error.toString() : error.getMessage(); }
    private static JSONObject result(String key, Object value) {
        JSONObject json = new JSONObject();
        try { json.put(key, value); } catch (Exception ignored) {}
        return json;
    }
    private static void discardTemporary(JSONObject value) {
        if (value.optBoolean("temporary", false)) {
            String path = value.optString("path", "");
            if (!path.isEmpty()) new File(path).delete();
        }
    }
    private static synchronized void complete(String token, JSONObject value) {
        if (token == null) { response = value.toString(); return; }
        pending.remove(token);
        if (cancelled.remove(token)) discardTemporary(value);
        else responses.put(token, value.toString());
    }

    @Override public void onCreate(Bundle bundle) {
        super.onCreate(bundle);
        if (bundle != null) return;
        try {
            String mode = getIntent().getStringExtra("mode");
            boolean save = "save".equals(mode);
            Intent picker = new Intent(save ? Intent.ACTION_CREATE_DOCUMENT : Intent.ACTION_OPEN_DOCUMENT);
            picker.addCategory(Intent.CATEGORY_OPENABLE);
            String mime = getIntent().getStringExtra("mime");
            picker.setType(save ? (mime == null ? "application/octet-stream" : mime) : "*/*");
            if ("png".equals(mode)) picker.setType("image/png");
            // Atlas metadata may be XML, JSON or plain text with a generic provider MIME type.
            if ("audio".equals(mode)) picker.putExtra(Intent.EXTRA_MIME_TYPES,
                new String[]{"audio/*", "application/ogg", "application/octet-stream"});
            if (save) {
                String name = getIntent().getStringExtra("name");
                picker.putExtra(Intent.EXTRA_TITLE, name == null ? "Serein-file" : name);
            }
            startActivityForResult(picker, save ? SAVE : PICK);
        } catch (Exception e) { complete(token(), result("error", message(e))); cleanup(); finish(); }
    }

    private String token() { return getIntent().getStringExtra("token"); }
    private String displayName(Uri uri) {
        try (Cursor cursor = getContentResolver().query(uri, new String[]{OpenableColumns.DISPLAY_NAME}, null, null, null)) {
            if (cursor != null && cursor.moveToFirst()) {
                int column = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                if (column >= 0) return cursor.getString(column);
            }
        } catch (Exception ignored) {}
        return "Selected file";
    }
    private static void copy(InputStream input, OutputStream output, long limit) throws IOException {
        if (input == null || output == null) throw new IOException("Cannot open selected document.");
        byte[] buffer = new byte[65536]; int count; long total = 0;
        while ((count = input.read(buffer)) != -1) {
            total += count;
            if (limit > 0 && total > limit) throw new IOException("Selected file is too large.");
            output.write(buffer, 0, count);
        }
    }

    @Override protected void onActivityResult(int request, int resultCode, Intent data) {
        super.onActivityResult(request, resultCode, data);
        if (request != PICK && request != SAVE) return;
        final String token = token();
        if (resultCode != RESULT_OK || data == null || data.getData() == null) {
            complete(token, result("cancelled", true)); cleanup(); finish(); return;
        }
        final Uri uri = data.getData();
        final String mode = getIntent().getStringExtra("mode");
        final String path = getIntent().getStringExtra("exportPath");
        new Thread(() -> {
            try {
                if (request == SAVE) {
                    if (path == null) throw new IOException("Export expired; please export again.");
                    try (InputStream input = new FileInputStream(path);
                         OutputStream output = getContentResolver().openOutputStream(uri, "wt")) {
                        copy(input, output, 0);
                    }
                    complete(token, result("saved", true).put("path", uri.toString()));
                } else if ("zip".equals(mode) || "audio".equals(mode) || "json-file".equals(mode)
                        || "png".equals(mode) || "atlas".equals(mode)) {
                    String extension = "zip".equals(mode) ? ".zip" : "audio".equals(mode) ? ".ogg"
                        : "png".equals(mode) ? ".png" : "atlas".equals(mode) ? ".atlas" : ".json";
                    long limit = "zip".equals(mode) ? 1536L * 1024 * 1024 : "audio".equals(mode) ? 256L * 1024 * 1024
                        : "atlas".equals(mode) ? 16L * 1024 * 1024 : 64L * 1024 * 1024;
                    File file = File.createTempFile("serein-picked-", extension, getCacheDir());
                    try (InputStream input = getContentResolver().openInputStream(uri); OutputStream output = new FileOutputStream(file)) {
                        copy(input, output, limit);
                    } catch (Exception e) { file.delete(); throw e; }
                    complete(token, result("path", file.getAbsolutePath()).put("temporary", true).put("name", displayName(uri)));
                } else {
                    try (InputStream input = getContentResolver().openInputStream(uri); ByteArrayOutputStream output = new ByteArrayOutputStream()) {
                        copy(input, output, 64L * 1024 * 1024);
                        complete(token, result("text", new String(output.toByteArray(), StandardCharsets.UTF_8)));
                    }
                }
            } catch (Exception e) { complete(token, result("error", message(e))); }
            finally { cleanup(); runOnUiThread(this::finish); }
        }, "Serein-editor-files").start();
    }
    private void cleanup() {
        if ("save".equals(getIntent().getStringExtra("mode"))) {
            String path = getIntent().getStringExtra("exportPath");
            if (path != null) new File(path).delete();
        }
    }
}
