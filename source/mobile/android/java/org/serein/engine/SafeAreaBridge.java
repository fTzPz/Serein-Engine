package org.serein.engine;

import android.app.Activity;
import android.graphics.Rect;
import android.os.Build;
import android.view.DisplayCutout;
import android.view.SurfaceView;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import java.lang.ref.WeakReference;
import org.haxe.extension.Extension;

public final class SafeAreaBridge {
    private static volatile int[] insets = new int[6];
    private static WeakReference<View> observedRoot = new WeakReference<>(null);

    private SafeAreaBridge() {}

    public static void refresh() {
        Activity activity = Extension.mainActivity;
        if (activity == null) return;
        activity.runOnUiThread(() -> {
            if (activity != Extension.mainActivity) return;
            View root = activity.getWindow().getDecorView();
            if (observedRoot.get() != root) {
                WeakReference<View> reference = new WeakReference<>(root);
                observedRoot = reference;
                root.getViewTreeObserver().addOnGlobalLayoutListener(() -> {
                    View current = reference.get();
                    if (current != null && observedRoot == reference) measure(current);
                });
            }
            measure(root);
        });
    }

    /** Left, top, right, bottom, surface width and surface height in native pixels. */
    public static int[] snapshot() { return insets.clone(); }

    private static void measure(View root) {
        if (!root.isLaidOut()) return;
        View surface = findSurface(root);
        if (surface == null) surface = root;
        int width = surface.getWidth();
        int height = surface.getHeight();
        if (width <= 0 || height <= 0) return;

        Rect safe = safeWindowBounds(root);
        int[] origin = new int[2];
        surface.getLocationInWindow(origin);
        insets = new int[] {
            Math.max(0, safe.left - origin[0]), Math.max(0, safe.top - origin[1]),
            Math.max(0, origin[0] + width - safe.right), Math.max(0, origin[1] + height - safe.bottom),
            width, height
        };
    }

    private static Rect safeWindowBounds(View root) {
        int[] position = new int[2];
        root.getLocationInWindow(position);
        Rect safe = new Rect(position[0], position[1], position[0] + root.getWidth(), position[1] + root.getHeight());
        WindowInsets window = root.getRootWindowInsets();
        if (window == null) return safe;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            android.graphics.Insets edges = window.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
            safe.left += edges.left;
            safe.top += edges.top;
            safe.right -= edges.right;
            safe.bottom -= edges.bottom;
            return safe;
        }
        Rect edges = new Rect(window.getSystemWindowInsetLeft(), window.getSystemWindowInsetTop(),
            window.getSystemWindowInsetRight(), window.getSystemWindowInsetBottom());
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            DisplayCutout cutout = window.getDisplayCutout();
            if (cutout != null) {
                edges.left = Math.max(edges.left, cutout.getSafeInsetLeft());
                edges.top = Math.max(edges.top, cutout.getSafeInsetTop());
                edges.right = Math.max(edges.right, cutout.getSafeInsetRight());
                edges.bottom = Math.max(edges.bottom, cutout.getSafeInsetBottom());
            }
        }
        safe.left += edges.left;
        safe.top += edges.top;
        safe.right -= edges.right;
        safe.bottom -= edges.bottom;
        return safe;
    }

    private static View findSurface(View view) {
        if (view instanceof SurfaceView && view.isLaidOut()) return view;
        if (!(view instanceof ViewGroup)) return null;
        ViewGroup group = (ViewGroup)view;
        for (int i = 0; i < group.getChildCount(); i++) {
            View surface = findSurface(group.getChildAt(i));
            if (surface != null) return surface;
        }
        return null;
    }
}
