#!/usr/bin/env python3
"""Validate the actual supplied Shucks charts, notes, stages and audio paths."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
HARNESS=r'''
import backend.codename.CodenameData as D;
import backend.codename.CodenameModAssets as A;
import backend.codename.CodenameModCatalog as Catalog;
import backend.codename.CodenameAudio as Audio;
import sys.io.File;
import sys.FileSystem;
import haxe.Json;
using StringTools;

class ShucksDataTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;checks++;}
 static function main():Void {
  var chartCount=0,noteCount=0,stageCount=0,characterCount=0;
  for(root in Sys.args()) {
   A.mount(root);
   var songs=Catalog.songs(root);
   check(songs.length>0,root+": songs discovered");
   for(song in songs) for(diff in song.difficulties) {
    var path=A.find("songs/"+song.folder+"/charts/"+diff+".json");
    var raw=Json.parse(File.getContent(path));
    var metaPath=A.find("songs/"+song.folder+"/meta.json");
    var meta=D.mergeMeta(raw,metaPath==null ? null : Json.parse(File.getContent(metaPath)));
    var chart=D.legacyChart(raw,meta,song.folder);
    var converted=D.convert(chart,meta,song.folder);
    var expected:Array<String>=[],actual:Array<String>=[];
    for(i in 0...D.list(chart.strumLines).length) {
     var line=chart.strumLines[i];
     for(n in D.list(line.notes))
      expected.push(Json.stringify([D.number(n.time),Std.int(D.number(n.id))+(D.number(line.type)==1 ? 0 : D.number(line.type)==2 ? 8 : 4),D.number(n.sLen),D.number(n.type)==0 ? "" : Std.string(chart.noteTypes[Std.int(D.number(n.type))-1]),i]));
    }
    for(section in D.list(converted.notes)) for(n in D.list(section.sectionNotes)) actual.push(Json.stringify(n));
    expected.sort(Reflect.compare);actual.sort(Reflect.compare);
    check(expected.join("\n")==actual.join("\n"),path+": preserve every note, time, lane, sustain, type and strumline");
    check(D.list(converted.events).length==D.list(chart.events).length,path+": preserve every event");
    var inst=Audio.find(true,song.folder,diff,chart,meta,"Inst");
    check(inst!=null && FileSystem.exists(inst),path+": instrumental path");
    for(i in 0...D.list(chart.strumLines).length) {
     var vocals=Audio.line(true,song.folder,diff,chart,i);
     if(vocals!=null) check(FileSystem.exists(vocals),path+": vocal stem");
    }
    var stage=A.find("data/stages/"+converted.stage+".xml");
    if(stage!=null) {D.stage(File.getContent(stage),chart);stageCount++;}
    for(line in D.list(chart.strumLines)) for(id in D.list(line.characters)) {
     var char=A.find("data/characters/"+id+".xml");
     if(char!=null) {var data=D.character(File.getContent(char),Std.string(id));check(data.animations.length>0,char+": character animations");characterCount++;}
    }
    chartCount++;noteCount+=actual.length;
   }
   var reverse=A.find('data/characters/dbtgHuh.xml');
   if(root.indexOf('Hotfix')!=-1) check(A.find('images/stages/shucks/bg_.png')!=null && A.find('images/stages/shucks/bg_.png').endsWith('bg_.PNg'),'original Hotfix mixed-case stage image resolves on Android');
   if(reverse!=null) {
    var data=D.character(File.getContent(reverse),'dbtgHuh');
    var indices:Array<Int>=data.animations[0].indices;
    check(indices.length==26 && indices[0]==25 && indices[25]==0,'Collection precached character keeps its original reverse range 25..0');
   }
   A.clear();
  }
  Sys.println("PASS: "+checks+" real Shucks data checks; "+chartCount+" charts, "+noteCount+" notes; "+stageCount+" stage loads, "+characterCount+" character loads");
 }
}
'''
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mods",nargs="+",type=Path)
    args=parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="psych-shucks-data-") as directory:
        dest=Path(directory);package=dest/"backend/codename";package.mkdir(parents=True)
        for name in ("CodenameData","CodenameModAssets","CodenameModLayout","CodenameModCatalog","CodenameAudio"):
            shutil.copy2(ROOT/"source/backend/codename"/(name+".hx"),package/(name+".hx"))
        (dest/"ShucksDataTests.hx").write_text(HARNESS)
        subprocess.run(["haxe","-cp",str(dest),"--run","ShucksDataTests",*[str(p.resolve()) for p in args.mods]],cwd=ROOT,check=True)
if __name__=="__main__":
    main()

