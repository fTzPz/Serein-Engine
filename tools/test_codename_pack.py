#!/usr/bin/env python3
"""Read a local Codename pack, parse its scripts without running them and count notes."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HARNESS = r'''
import backend.codename.CodenameData as Data;
import sys.io.File;
import sys.FileSystem as FS;
import haxe.io.Path;
using StringTools;
class PackCheck {
    static var files:Array<String> = [];
    static function walk(dir:String):Void {
        for (f in FS.readDirectory(dir)) {
            var path = Path.join([dir,f]);
            if (FS.isDirectory(path)) walk(path);
            else files.push(path);
        }
    }
    static function read(path:String):Dynamic return haxe.Json.parse(File.getContent(path));
    static function main() {
        var root = Sys.args()[0];
        walk(root);
        files.sort(Reflect.compare);
        var charts=0, scripts=0, notes=0, lines=0, actors=0, stages=0, errors=0, named=0;
        for (path in files) try {
            if (path.indexOf('/charts/')>=0 && path.endsWith('.json') && !path.endsWith('/events.json')) {
                var dir = Path.directory(Path.directory(path)), id = Path.withoutDirectory(dir);
                var raw = read(path);
                var meta = Data.mergeMeta(raw,FS.exists(dir+'/meta.json') ? read(dir+'/meta.json') : {});
                var chart = Data.legacyChart(raw,meta,id);
                for (e in [dir+'/events.json',dir+'/charts/events.json']) if (FS.exists(e)) Data.combineEvents(chart,read(e));
                var issues = Data.issues(chart,meta);
                if (issues.length > 0) throw issues.join(', ');
                var converted = Data.convert(chart,meta,id);
                var expected=0, actual=0;
                for (line in Data.list(chart.strumLines)) {
                    lines++;
                    expected+=Data.list(line.notes).length;
                    for (character in Data.list(line.characters))
                        if (!FS.exists(root+'/data/characters/'+character+'.xml')) throw 'Missing actor '+character;
                }
                for (s in Data.list(converted.notes)) actual+=Data.list(s.sectionNotes).length;
                if (actual != expected) throw 'Note count changed';
                var stage = Data.stage(File.getContent(root+'/data/stages/'+converted.stage+'.xml'),chart);
                var poses:Map<String,Dynamic> = stage.codenameCharacterPoses;
                for (key in poses.keys()) if (!['dad','boyfriend','girlfriend'].contains(key)) named++;
                notes+=actual;
                charts++;
            } else if (path.endsWith('.xml') && path.indexOf('/data/characters/')>=0) {
                Data.character(File.getContent(path), Path.withoutExtension(Path.withoutDirectory(path)));
                actors++;
            } else if (path.endsWith('.xml') && path.indexOf('/data/stages/')>=0) {
                Data.stage(File.getContent(path)); stages++;
            } else if (path.endsWith('.hx')) {
                var p = new hscript.Parser();
                p.allowTypes=p.allowMetadata=p.allowJSON=p.allowRegex=true;
                p.preprocessorValues=['desktop'=>true,'windows'=>true,'sys'=>true,'HSCRIPT_ALLOWED'=>true,'CODENAME_ENGINE'=>true];
                p.parseString(File.getContent(path)+'\n',path);
                scripts++;
            }
        } catch (e:Dynamic) {errors++; Sys.println(path+': '+e);}
        Sys.println(haxe.Json.stringify({charts:charts,lines:lines,notes:notes,characters:actors,stages:stages,scripts:scripts,namedPoses:named,errors:errors}));
        if (errors>0 || charts==0) Sys.exit(1);
    }
}
'''
if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit('Pass the local mod directory, containing songs/ and data/')
    with tempfile.TemporaryDirectory() as temp:
        dest=Path(temp)
        module=dest/'backend/codename/CodenameData.hx'
        module.parent.mkdir(parents=True)
        shutil.copy2(ROOT/'source/backend/codename/CodenameData.hx',module)
        (dest/'PackCheck.hx').write_text(HARNESS)
        sys.exit(subprocess.run(['haxe','-cp',str(dest),'-cp',str(ROOT/'vendor/hscript-improved'),'-D','hscriptPos','--run','PackCheck',str(Path(sys.argv[1]).resolve())]).returncode)
