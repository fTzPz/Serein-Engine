package org.serein.engine;

import android.app.Activity;
import android.content.Intent;
import android.content.res.AssetManager;
import android.os.Build;
import android.os.Environment;
import android.provider.Settings;
import android.net.Uri;
import android.content.pm.PackageManager;
import android.view.Display;
import android.view.Surface;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;
import org.haxe.extension.Extension;
import java.io.*;
import java.util.WeakHashMap;

/** Storage and display requests shared by the Haxe engine and Android activities. */
public final class MobileBridge {
    private static final String STORAGE_PREFS = "serein-storage";
    private static volatile float targetFPS = 60;
    private static volatile File activeStorage;

    public static String getStorageType() {
        String value = Extension.mainActivity.getSharedPreferences(STORAGE_PREFS, 0).getString("type", "INTERNAL");
        return "EXTERNAL".equals(value) ? "EXTERNAL" : "INTERNAL";
    }
    private static boolean canUseExternalStorage() {
        Activity a = Extension.mainActivity;
        return Build.VERSION.SDK_INT >= 30 ? Environment.isExternalStorageManager() :
            Build.VERSION.SDK_INT < 23 || a.checkSelfPermission("android.permission.WRITE_EXTERNAL_STORAGE") == PackageManager.PERMISSION_GRANTED;
    }
    public static String setStorageType(String type) {
        if (!"INTERNAL".equals(type) && !"EXTERNAL".equals(type)) return getStorageType();
        Activity a = Extension.mainActivity;
        if ("EXTERNAL".equals(type) && !canUseExternalStorage()) {
            a.runOnUiThread(() -> {
                try {
                    if (Build.VERSION.SDK_INT >= 30)
                        a.startActivity(new Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION, Uri.parse("package:" + a.getPackageName())));
                    else if (Build.VERSION.SDK_INT >= 23)
                        a.requestPermissions(new String[]{"android.permission.READ_EXTERNAL_STORAGE", "android.permission.WRITE_EXTERNAL_STORAGE"}, 107);
                    android.widget.Toast.makeText(a, "Allow storage access, then select EXTERNAL again.", android.widget.Toast.LENGTH_LONG).show();
                } catch (Exception e) {android.util.Log.w("Serein", "Storage permission unavailable", e);}
            });
            return getStorageType();
        }
        a.getSharedPreferences(STORAGE_PREFS, 0).edit().putString("type", type).apply();
        return type;
    }
    static File storageRoot() {
        if (activeStorage != null) return activeStorage;
        if ("EXTERNAL".equals(getStorageType()) && canUseExternalStorage())
            return new File(Environment.getExternalStorageDirectory(), ".SereinEngine");
        File root = Extension.mainActivity.getExternalFilesDir(null);
        return root != null ? root : Extension.mainActivity.getFilesDir();
    }
    private static final WeakHashMap<SurfaceView, Boolean> attached = new WeakHashMap<>();

    public static String prepareStorage() {
        Activity activity = Extension.mainActivity;
        if ("EXTERNAL".equals(getStorageType()) && !canUseExternalStorage())
            activity.getSharedPreferences(STORAGE_PREFS, 0).edit().putString("type", "INTERNAL").apply();
        File root = storageRoot();
        try {
            if (!root.isDirectory() && !root.mkdirs()) throw new IOException("Cannot create " + root);
            if ("EXTERNAL".equals(getStorageType())) {
                File publicRoot = Environment.getExternalStorageDirectory();
                // Copy missing user files only. Never delete the old folder or replace
                // an existing destination; old private app data requires an export.
                for (String legacy : new String[]{".PsychEngine106", ".JSliceEngine", "JSliceEngine"}) {
                    try { StorageMigration.mergeUserData(new File(publicRoot, legacy), root); }
                    catch (IOException failure) { android.util.Log.w("Serein", "Legacy storage migration incomplete: " + legacy, failure); }
                }
            }
            android.content.pm.PackageInfo installed = activity.getPackageManager().getPackageInfo(activity.getPackageName(), 0);
            // Debug/rebuilt APKs may retain versionCode; every actual installation
            // must refresh engine assets while leaving user mods untouched.
            String version = installed.versionCode + ":" + installed.lastUpdateTime + ":serein-platform-1";
            File marker = new File(root, "bundle-version.txt");
            String old = "";
            if (marker.exists()) try (BufferedReader r = new BufferedReader(new FileReader(marker))) { old = r.readLine(); }
            if (!version.equals(old)) {
                AssetManager assets = activity.getAssets();
                // Existing Psych/Codename code uses filesystem paths. Materialize its packaged
                // resources once; mods are never overwritten by an engine update.
                copyAssets(assets, "assets", new File(root, "assets"), true);
                copyAssets(assets, "mods", new File(root, "mods"), false);
                copyAssets(assets, "modsList.txt", new File(root, "modsList.txt"), false);
                try (FileWriter w = new FileWriter(marker)) { w.write(version); }
            }
            new File(root, "mods").mkdirs();
            activeStorage = root;
            return root.getAbsolutePath();
        } catch (Exception e) { android.util.Log.e("Serein", "Unable to prepare game files", e); return null; }
    }

    private static void copyAssets(AssetManager assets, String name, File destination, boolean replace) throws IOException {
        String[] children = assets.list(name);
        if (children != null && children.length > 0) {
            if (!destination.isDirectory() && !destination.mkdirs()) throw new IOException("Cannot create " + destination);
            for (String child : children) copyAssets(assets, name + "/" + child, new File(destination, child), replace);
        } else {
            if (!replace && destination.exists()) return;
            if (destination.getParentFile() != null) destination.getParentFile().mkdirs();
            try (InputStream in = assets.open(name); OutputStream out = new FileOutputStream(destination)) {
                byte[] buffer = new byte[131072]; int n;
                while ((n = in.read(buffer)) != -1) out.write(buffer, 0, n);
            } catch (FileNotFoundException missingOptionalFolder) {
                if (!name.equals("modsList.txt") && !name.equals("mods") && !name.equals("codename_mods")) throw missingOptionalFolder;
            }
        }
    }

    public static float getMaximumRefreshRate() {
        Display display = Extension.mainActivity.getWindowManager().getDefaultDisplay();
        float maximum = display.getRefreshRate();
        if (Build.VERSION.SDK_INT >= 23) {
            Display.Mode current = display.getMode();
            for (Display.Mode mode : display.getSupportedModes()) {
                if (mode.getPhysicalWidth() == current.getPhysicalWidth() && mode.getPhysicalHeight() == current.getPhysicalHeight())
                    maximum = Math.max(maximum, mode.getRefreshRate());
            }
        }
        return Math.min(165, maximum);
    }

    public static void setTargetFrameRate(float fps) {
        targetFPS = Math.max(30, Math.min(fps, getMaximumRefreshRate()));
        final Activity activity = Extension.mainActivity;
        activity.runOnUiThread(() -> {
            WindowManager.LayoutParams params = activity.getWindow().getAttributes();
            params.preferredRefreshRate = targetFPS;
            if (Build.VERSION.SDK_INT >= 23 && Build.VERSION.SDK_INT < 30) {
                Display display = activity.getWindowManager().getDefaultDisplay();
                Display.Mode current = display.getMode(); Display.Mode best = current;
                float score = Float.MAX_VALUE;
                for (Display.Mode mode : display.getSupportedModes()) {
                    if (mode.getPhysicalWidth() != current.getPhysicalWidth() || mode.getPhysicalHeight() != current.getPhysicalHeight()) continue;
                    float candidate = Math.abs(mode.getRefreshRate() - targetFPS);
                    if (mode.getRefreshRate() + 0.5f < targetFPS) candidate += 1000;
                    if (candidate < score) {score = candidate; best = mode;}
                }
                params.preferredDisplayModeId = best.getModeId();
            }
            activity.getWindow().setAttributes(params);
            visitSurfaces(activity.getWindow().getDecorView());
        });
    }

    private static void applySurface(SurfaceHolder holder) {
        if (Build.VERSION.SDK_INT >= 30) {
            Surface surface = holder.getSurface();
            if (surface != null && surface.isValid()) {
                try {
                    if (Build.VERSION.SDK_INT >= 31) surface.setFrameRate(targetFPS, Surface.FRAME_RATE_COMPATIBILITY_DEFAULT, Surface.CHANGE_FRAME_RATE_ONLY_IF_SEAMLESS);
                    else surface.setFrameRate(targetFPS, Surface.FRAME_RATE_COMPATIBILITY_DEFAULT);
                } catch (IllegalArgumentException | IllegalStateException e) {android.util.Log.w("Serein", "Refresh-rate request rejected", e);}
            }
        }
    }

    private static void visitSurfaces(View view) {
        if (view instanceof SurfaceView) {
            SurfaceView surface = (SurfaceView)view;
            if (!attached.containsKey(surface)) {
                attached.put(surface, true);
                surface.getHolder().addCallback(new SurfaceHolder.Callback() {
                    public void surfaceCreated(SurfaceHolder holder) {applySurface(holder);}
                    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {applySurface(holder);}
                    public void surfaceDestroyed(SurfaceHolder holder) {}
                });
            }
            applySurface(surface.getHolder());
        }
        if (view instanceof ViewGroup) {
            ViewGroup group = (ViewGroup)view;
            for (int i = 0; i < group.getChildCount(); i++) visitSurfaces(group.getChildAt(i));
        }
    }

    public static void importMod(boolean codename) {
        Activity activity = Extension.mainActivity;
        activity.runOnUiThread(() -> activity.startActivity(new Intent(activity, ModImportActivity.class).putExtra("codename", codename)));
    }
    public static void haptic() {
        Activity activity = Extension.mainActivity;
        activity.runOnUiThread(() -> activity.getWindow().getDecorView().performHapticFeedback(android.view.HapticFeedbackConstants.VIRTUAL_KEY));
    }
}
