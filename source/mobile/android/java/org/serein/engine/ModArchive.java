package org.serein.engine;

import java.io.*;
import java.util.*;
import java.util.zip.*;

/** Filesystem-only ZIP importer, also exercised by the desktop regression runner. */
public final class ModArchive {
    private static final Set<String> CONTENT = new HashSet<>(Arrays.asList(
        "assets", "mods", "addons", "images", "songs", "data", "scripts", "characters",
        "stages", "stages3d", "models3d", "weeks", "custom_events", "custom_notetypes", "sounds", "music", "shaders", "fonts", "videos"));

    private static boolean ignored(String path) {
        for (String part : path.split("/"))
            if (part.equals("__MACOSX") || part.equals(".DS_Store") || part.startsWith("._")) return true;
        return false;
    }
    private static boolean metadata(String path) {
        String name = path.substring(path.lastIndexOf('/') + 1).toLowerCase(Locale.ROOT);
        return name.startsWith("readme") || name.startsWith("license") || name.startsWith("copying") || name.startsWith("changelog") || name.startsWith(".");
    }
    static String wrapper(ZipFile zip) {
        List<String> paths = new ArrayList<>();
        Enumeration<? extends ZipEntry> entries = zip.entries();
        while (entries.hasMoreElements()) {
            ZipEntry entry = entries.nextElement();
            String path = entry.getName().replace('\\', '/');
            if (!entry.isDirectory() && !ignored(path) && !metadata(path)) paths.add(path);
        }
        String prefix = "";
        for (int depth = 0; depth < 32 && !paths.isEmpty(); depth++) {
            String candidate = null;
            for (String path : paths) {
                String rest = path.substring(prefix.length());
                int slash = rest.indexOf('/');
                if (slash < 0) return prefix;
                String first = rest.substring(0, slash);
                if (CONTENT.contains(first.toLowerCase(Locale.ROOT))) return prefix;
                if (candidate == null) candidate = first + "/";
                else if (!candidate.equals(first + "/")) return prefix;
            }
            prefix += candidate;
        }
        return prefix;
    }
    public static void extract(File archive, File destination) throws IOException {
        if (!destination.isDirectory() && !destination.mkdirs()) throw new IOException("Cannot create mod folder");
        String root = destination.getCanonicalPath() + File.separator;
        try (ZipFile zip = new ZipFile(archive)) {
            String wrapper = wrapper(zip);
            Enumeration<? extends ZipEntry> entries = zip.entries();
            while (entries.hasMoreElements()) {
                ZipEntry entry = entries.nextElement();
                String path = entry.getName().replace('\\', '/');
                if (ignored(path)) continue;
                if (!new File(destination, path).getCanonicalPath().startsWith(root)) throw new IOException("Invalid archive path");
                if (!wrapper.isEmpty() && path.startsWith(wrapper)) path = path.substring(wrapper.length());
                if (path.isEmpty() || entry.isDirectory()) continue;
                File output = new File(destination, path);
                if (!output.getCanonicalPath().startsWith(root)) throw new IOException("Invalid archive path");
                if (!output.getParentFile().isDirectory() && !output.getParentFile().mkdirs()) throw new IOException("Cannot create mod directory");
                try (InputStream in = zip.getInputStream(entry); OutputStream out = new FileOutputStream(output)) {
                    byte[] buffer = new byte[131072]; int n;
                    while ((n = in.read(buffer)) != -1) out.write(buffer, 0, n);
                }
            }
        }
    }
}
