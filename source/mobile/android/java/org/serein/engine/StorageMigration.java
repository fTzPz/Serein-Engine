package org.serein.engine;

import java.io.*;

/** Non-destructive migration from earlier public Serein/Psych folders. */
public final class StorageMigration {
    private StorageMigration() {}

    public static void mergeUserData(File previous, File destination) throws IOException {
        if (!previous.isDirectory()) return;
        File sourceRoot = previous.getCanonicalFile();
        File targetRoot = destination.getCanonicalFile();
        if (sourceRoot.equals(targetRoot)) return;
        for (String name : new String[]{"mods", "modsList.txt", "saves", "sm"}) {
            merge(new File(sourceRoot, name), new File(targetRoot, name), sourceRoot, targetRoot, 0);
        }
    }

    private static void merge(File source, File target, File sourceRoot, File targetRoot, int depth) throws IOException {
        if (depth > 64 || !source.exists()) return;
        // Do not traverse links or write through a destination link supplied by a mod.
        if (!source.getCanonicalFile().equals(source.getAbsoluteFile()) ||
            !target.getCanonicalFile().equals(target.getAbsoluteFile())) return;
        if (!inside(sourceRoot, source) || !inside(targetRoot, target)) return;
        if (source.isDirectory()) {
            if (target.exists() && !target.isDirectory()) return;
            if (!target.isDirectory() && !target.mkdirs()) throw new IOException("Cannot create " + target);
            File[] children = source.listFiles();
            if (children == null) throw new IOException("Cannot read " + source);
            for (File child : children) merge(child, new File(target, child.getName()), sourceRoot, targetRoot, depth + 1);
        } else if (source.isFile() && !target.exists()) {
            File parent = target.getParentFile();
            if (!parent.isDirectory() && !parent.mkdirs()) throw new IOException("Cannot create " + parent);
            File partial = File.createTempFile("serein-migrate-", ".partial", parent);
            try {
                try (InputStream input = new FileInputStream(source); OutputStream output = new FileOutputStream(partial)) {
                    byte[] buffer = new byte[65536]; int count;
                    while ((count = input.read(buffer)) != -1) output.write(buffer, 0, count);
                }
                if (!target.exists() && !partial.renameTo(target)) throw new IOException("Cannot complete " + target);
            } finally {
                if (partial.exists() && !partial.delete()) partial.deleteOnExit();
            }
        }
    }

    private static boolean inside(File root, File file) throws IOException {
        return file.getCanonicalPath().startsWith(root.getCanonicalPath() + File.separator);
    }
}
