#!/usr/bin/env python3
"""Execute production Android ZIP extraction on the JVM, without Android stubs."""
from pathlib import Path
import shutil, subprocess,tempfile,zipfile,sys
ROOT=Path(__file__).resolve().parents[1]
JAVA=r'''package org.serein.engine;
import java.io.*;
import java.util.zip.*;
public class ArchiveTests {
 public static void main(String[] args) throws Exception {
  ModArchive.extract(new File(args[0]),new File(args[1]));
  if (!new File(args[1],args[2]).isFile()) throw new RuntimeException("Mod content stayed inside wrapper: "+args[2]);
  System.out.println("PASS: actual ModArchive import "+new File(args[0]).getName());
 }
}'''
def main():
 with tempfile.TemporaryDirectory(prefix='jslice-import-') as d:
  dest=Path(d);pkg=dest/'org/serein/engine';pkg.mkdir(parents=True)
  shutil.copy2(ROOT/'source/mobile/android/java/org/serein/engine/ModArchive.java',pkg)
  (pkg/'ArchiveTests.java').write_text(JAVA)
  subprocess.run(['java','-m','jdk.compiler/com.sun.tools.javac.Main','-d',str(dest),*[str(p) for p in pkg.glob('*.java')]],check=True)
  cases=[({'README.txt':'outer','Outer/Inner/weeks/week.json':'{}','__MACOSX/._x':'meta'},'weeks/week.json'),
         ({'images/only.png':'image'},'images/only.png'),
         ({'models3d/pyramid.obj':'v 0 0 0'},'models3d/pyramid.obj'),
         ({'Pack/stages3d/demo.json':'{}'},'stages3d/demo.json'),
         ({'Pack/assets/songs/Song/charts/normal.json':'{}','Pack/mods/Leaf/pack.json':'{}'},'assets/songs/Song/charts/normal.json')]
  for i,(files,expected) in enumerate(cases):
   archive=dest/f'case{i}.zip'
   with zipfile.ZipFile(archive,'w') as z:
    for n,b in files.items():z.writestr(n,b)
   subprocess.run(['java','-cp',str(dest),'org.serein.engine.ArchiveTests',str(archive),str(dest/f'out{i}'),expected],check=True)
  for arg in sys.argv[1:]:
   archive=Path(arg).resolve();expected='data/global.hx' if 'Hotfix' in archive.name else 'weeks/frostbiteReboot.json'
   subprocess.run(['java','-cp',str(dest),'org.serein.engine.ArchiveTests',str(archive),str(dest/('real-'+archive.stem)),expected],check=True)
if __name__=='__main__':main()
