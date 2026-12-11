#!/usr/bin/env python3
"""Validate the supplied native pack with production adapters and HScript parser.

This is a format/resource check, not a claim that every gameplay or editor callback
has run. Pass the engine container (the directory containing assets and mods).
"""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HARNESS = r'''import backend.codename.CodenameData as Data;
import sys.io.File;
import sys.FileSystem as FS;
using StringTools;
class SuppliedTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;checks++;}
 static function files(root:String,ext:String):Array<String> {
  var result:Array<String>=[];
  for(name in FS.readDirectory(root)) {
   var path=root+'/'+name;
   if(FS.isDirectory(path)) result=result.concat(files(path,ext));
   else if(path.endsWith(ext)) result.push(path);
  }
  result.sort(Reflect.compare);return result;
 }
 static function image(root:String,key:String):Bool return FS.exists(root+'/images/'+key+'.png') || FS.exists(root+'/images/'+key+'/Animation.json');
 static function main():Void {
  var root=Sys.args()[0]+'/assets', charts=0,characters=0,stages=0,scripts=0;
  for(path in files(root+'/songs','.json')) if(path.indexOf('/charts/')>=0 && !path.endsWith('/events.json')) {
   var chart:Dynamic=haxe.Json.parse(File.getContent(path));
   var songRoot=haxe.io.Path.directory(haxe.io.Path.directory(path));
   var meta=Data.mergeMeta(chart,haxe.Json.parse(File.getContent(songRoot+'/meta.json')));
   var original:Dynamic=chart;
   var folder=haxe.io.Path.withoutDirectory(songRoot);
   chart=Data.legacyChart(chart,meta,folder);
   for(events in [songRoot+'/events.json',songRoot+'/charts/events.json']) if(FS.exists(events)) Data.combineEvents(chart,haxe.Json.parse(File.getContent(events)));
   var issues=Data.issues(chart,meta);check(issues.length==0,path+': '+issues.join('; '));
   var converted=Data.convert(chart,meta,folder), expected=0,seen=0;
   for(line in Data.list(chart.strumLines)) expected+=Data.list(line.notes).length;
   for(section in Data.list(converted.notes)) seen+=Data.list(section.sectionNotes).length;
   check(expected==seen,path+': all notes must survive');
   if(!Data.nativeChart(original)) {
    var legacy:Dynamic=original.song==null ? original : original.song;
    var sourceNotes=0;
    for(section in Data.list(legacy.notes)) sourceNotes+=Data.list(section.sectionNotes).filter(note->Data.number(note[1])>=0).length;
    check(sourceNotes==seen,path+': all legacy notes must survive');
   }
   check(converted.song==folder,path+': preserve spaces and case');
   check(FS.exists(songRoot+'/song/Inst.ogg'),path+': instrumental');
   for(line in Data.list(chart.strumLines)) for(id in Data.list(line.characters)) check(FS.exists(root+'/data/characters/'+id+'.xml'),path+': character '+id);
   check(FS.exists(root+'/data/stages/'+converted.stage+'.xml'),path+': stage '+converted.stage);
   charts++;
  }
  for(path in files(root+'/data/characters','.xml')) {
   var id=haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(path));
   var character=Data.character(File.getContent(path),id);
   check(image(root,character.image),path+': image '+character.image);
   check(character.animations.length>0,path+': animations');characters++;
  }
  for(path in files(root+'/data/stages','.xml')) {
   var stage=Data.stage(File.getContent(path));
   for(object in Data.list(stage.objects)) if(object.type=='sprite' || object.type=='animatedSprite') check(image(root,object.image),path+': image '+object.image);
   for(extension in Data.list(stage.codenameExtensions)) check(FS.exists(root+'/'+extension.path+'.hx'),path+': extension '+extension.path);
   check(stage.codenamePositions.boyfriend[0]==stage.boyfriend[0],path+': default native positions');stages++;
  }
  var school=Data.stage(File.getContent(root+'/data/stages/school.xml'));
  check(school.stageUI=='pixel' && school.codenameExtensions[0].path=='data/scripts/pixel','school uses its extension');
  var girls:Dynamic=null;for(object in Data.list(school.objects)) if(object.name=='bgGirls') girls=object;
  check(girls!=null && girls.codenameMode=='onbeat' && girls.codenameBeatInterval==1,'native beat animation settings');
  var limo=Data.stage(File.getContent(root+'/data/stages/limo.xml')),overlay:Dynamic=null,dancer:Dynamic=null;
  for(object in Data.list(limo.objects)) {if(object.name=='overlayShit') overlay=object;if(object.name=='dancer1') dancer=object;}
  check(dancer!=null && dancer.filters==2,'high-memory children retained with quality filter');
  check(overlay.codenameProperties[0].value==0.5,'typed XML alpha');
  check(limo.codenamePositions.girlfriend[0]==400 && limo.codenamePositions.girlfriend[1]==130,'empty girlfriend node retains original default');
  check(limo.camera_boyfriend[0]==-300,'native camera offset');
  var tank=Data.stage(File.getContent(root+'/data/stages/tank.xml')),cloud:Dynamic=null;
  for(object in Data.list(tank.objects)) if(object.name=='tankClouds') cloud=object;
  check(cloud.codenameProperties[0].name=='velocity.x' && cloud.codenameProperties[0].value==10,'nested velocity property');
  var parser=new hscript.Parser();parser.allowTypes=parser.allowMetadata=parser.allowJSON=parser.allowRegex=true;
  parser.preprocessorValues=['desktop'=>true,'windows'=>true,'sys'=>true,'HSCRIPT_ALLOWED'=>true,'CODENAME_ENGINE'=>true];
  for(path in files(root,'.hx')) {parser.parseString(File.getContent(path)+'\n',path);scripts++;}
  check(charts==67 && characters==27 && stages==9 && scripts==35,'complete supplied fixture inventory');
  Sys.println('PASS: '+checks+' supplied-file checks; '+charts+' charts, '+characters+' characters, '+stages+' stages, '+scripts+' HScript files parsed');
 }
}'''

if __name__ == '__main__':
    pack = Path(sys.argv[1]).resolve() if len(sys.argv)>1 else ROOT
    if not (pack/'assets').is_dir():
        raise SystemExit('Pass the supplied Codename container with its assets directory')
    with tempfile.TemporaryDirectory(prefix='psych-codename-supplied-') as temp:
        dest=Path(temp)
        module=dest/'backend/codename/CodenameData.hx'
        module.parent.mkdir(parents=True)
        shutil.copy2(ROOT/'source/backend/codename/CodenameData.hx',module)
        (dest/'SuppliedTests.hx').write_text(HARNESS)
        subprocess.run(['haxe','-cp',str(dest),'-cp',str(ROOT/'vendor/hscript-improved'),'-D','hscriptPos','--run','SuppliedTests',str(pack)],check=True)
