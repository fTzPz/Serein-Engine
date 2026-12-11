#!/usr/bin/env python3
"""Exercise production storage migration on a real JVM, including collisions and symlinks."""
from pathlib import Path
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
TEST=r'''package org.serein.engine;
import java.nio.file.*;
public final class StorageTests {
 static void check(boolean result,String message) { if(!result) throw new AssertionError(message); }
 public static void main(String[] args) throws Exception {
  Path root=Paths.get(args[0]),old=root.resolve("old"),now=root.resolve("new"),outside=root.resolve("outside");
  Files.createDirectories(old.resolve("mods/Pack"));Files.createDirectories(now.resolve("mods/Pack"));Files.createDirectories(outside);
  Files.writeString(old.resolve("mods/Pack/song.json"),"old chart");
  Files.writeString(now.resolve("mods/Pack/song.json"),"user edit");
  Files.writeString(old.resolve("mods/Pack/new.lua"),"return 42");
  Files.createDirectories(old.resolve("saves"));Files.writeString(old.resolve("saves/progress.json"),"saved progress");
  Files.writeString(old.resolve("modsList.txt"),"Pack|1");
  Files.writeString(outside.resolve("secret"),"outside");
  Files.createSymbolicLink(old.resolve("mods/escape"),outside);
  Files.createDirectories(old.resolve("mods/destinationLink"));Files.writeString(old.resolve("mods/destinationLink/file"),"must not escape");
  Files.createSymbolicLink(now.resolve("mods/destinationLink"),outside);
  StorageMigration.mergeUserData(old.toFile(),now.toFile());
  check(Files.readString(now.resolve("mods/Pack/song.json")).equals("user edit"),"Existing mod overwritten");
  check(Files.readString(now.resolve("mods/Pack/new.lua")).equals("return 42"),"Missing new mod file");
  check(Files.readString(now.resolve("saves/progress.json")).equals("saved progress"),"Save not migrated");
  check(Files.exists(old.resolve("mods/Pack/new.lua")),"Original removed");
  check(!Files.exists(now.resolve("mods/escape")),"Followed source symlink");
  check(!Files.exists(outside.resolve("file")),"Followed destination symlink");
  StorageMigration.mergeUserData(old.toFile(),now.toFile());
  check(Files.readString(now.resolve("mods/Pack/song.json")).equals("user edit"),"Repeat migration overwrote data");
  System.out.println("PASS: native storage merge, collisions, original preservation, symlink boundaries, repeated startup");
 }
}'''


def main():
    with tempfile.TemporaryDirectory(prefix='serein-storage-test-') as temporary:
        root=Path(temporary);test=root/'StorageTests.java';test.write_text(TEST)
        source=ROOT/'source/mobile/android/java/org/serein/engine/StorageMigration.java'
        subprocess.run(['java','-m','jdk.compiler/com.sun.tools.javac.Main','-d',str(root),str(source),str(test)],check=True)
        subprocess.run(['java','-cp',str(root),'org.serein.engine.StorageTests',str(root/'data')],check=True)


if __name__=='__main__':main()
