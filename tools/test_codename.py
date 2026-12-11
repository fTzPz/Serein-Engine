#!/usr/bin/env python3
"""Run the actual Codename format adapter in Haxe without a display or native DLLs."""
from pathlib import Path
import subprocess
import tempfile
import shutil

ROOT = Path(__file__).resolve().parents[1]
HARNESS = r'''import backend.codename.CodenameData as Data;
class CodenameTests {
 static var count=0;
 static function check(ok:Bool, message:String):Void { if(!ok) throw message; count++; }
 static function close(a:Float,b:Float,message:String):Void check(Math.abs(a-b)<0.00001,message);
 static function fixture():Dynamic return haxe.Json.parse('{"codenameChart":true,"stage":"stage","scrollSpeed":2,"noteTypes":["Alt Animation"],"strumLines":[{"type":0,"characters":["dad"],"notes":[{"time":500.25,"id":1,"type":0,"sLen":250.75}]},{"type":1,"characters":["bf"],"notes":[{"time":1001.5,"id":2,"type":1,"sLen":333.125},{"time":1500.25,"id":0,"type":0,"sLen":0}]},{"type":2,"characters":["gf"],"notes":[]}],"events":[{"name":"BPM Change","time":1001.5,"params":[180]},{"name":"Camera Movement","time":0,"params":[0]},{"name":"Play Animation","time":1500,"params":[1,"hey",true]}]}');
 static function main():Void {
  var raw:Dynamic=fixture(),meta:Dynamic={bpm:120};
  check(Data.nativeChart(raw),'native chart detection');
  check(!Data.nativeChart({song:{notes:[]}}),'legacy chart detection');
  check(Data.issues(raw,meta).length==0,'valid two-lane chart');
  var converted=Data.convert(raw,meta,'My Song');
  check(converted.song=='My Song','retain exact folder name');
  check(converted.player1=='bf' && converted.player2=='dad' && converted.gfVersion=='gf','roles');
  check(converted.format=='psych_v1_codename','avoid double lane conversion');
  var notes:Array<Dynamic>=[];for(s in (cast converted.notes:Array<Dynamic>))for(n in (cast s.sectionNotes:Array<Dynamic>))notes.push(n);
  check(notes.length==3,'keep every note once');
  close(notes[0][0],500.25,'opponent fractional time');
  check(notes[0][1]==5,'opponent lane'); close(notes[0][2],250.75,'opponent sustain');
  close(notes[1][0],1001.5,'BPM boundary note time'); check(notes[1][1]==2,'player lane');
  close(notes[1][2],333.125,'player fractional sustain'); check(notes[1][3]=='Alt Animation','1-based note type');
  close(converted.notes[0].sectionBeats,2.003,'fractional section before BPM change');
  check(converted.notes[1].changeBPM && converted.notes[1].bpm==180,'BPM boundary section');
  close(converted.codenameTiming[1].songTime,1001.5,'exact native BPM milliseconds');
  close(converted.codenameTiming[1].stepCrochet,15000/180,'new step crochet');
  check(converted.codenameTiming[0].bpm==120,'initial timing anchor');
  check(converted.events.length==3,'native event dispatch includes BPM');
  var ev=haxe.Json.parse(converted.events[2][1][0][1]);check(ev.params.length==3 && ev.params[1]=='hey','all event parameters');
  Data.combineEvents(raw,haxe.Json.parse('[{"name":"Play Animation","time":1500,"params":[1,"hey",true]},{"name":"Camera Position","time":500,"params":[100,200]}]'));
  check(raw.events.length==4,'deduplicate separate events');
  check(raw.events[1].name=='Camera Position','event chronology');
  raw=fixture();raw.strumLines[1].keyCount=6;check(Data.issues(raw,meta).length>0,'reject multikey');
  raw=fixture();raw.strumLines[2].notes=[{time:100,id:0,type:0,sLen:0}];check(Data.issues(raw,meta).length==0,'accept additional CPU note line');var multi=Data.convert(raw,meta,'extra');var extraNotes:Array<Dynamic>=[];for(sec in (cast multi.notes:Array<Dynamic>))for(n in (cast sec.sectionNotes:Array<Dynamic>))extraNotes.push(n);check(extraNotes.length==4 && extraNotes[0][4]==2 && extraNotes[0][1]==8,'preserve GF columns and native line identity');
  raw=fixture();raw.strumLines[0].characters=['dad','pico'];check(Data.issues(raw,meta).length==0,'accept multiple characters per line');
  raw=fixture();raw.strumLines.push({type:2,characters:['extra'],notes:[]});check(Data.issues(raw,meta).length==0,'accept multiple additional characters');
  raw=fixture();raw.strumLines[0].scrollSpeed=3;check(Data.issues(raw,meta).length==0,'accept independent CPU scroll speed');raw.strumLines.push({type:0,characters:['pico'],notes:[{time:500.25,id:1,type:0,sLen:0}]});var simultaneous=Data.convert(raw,meta,'duet');var both:Array<Dynamic>=simultaneous.notes[0].sectionNotes;check(both.length==2 && both[0][4]!=both[1][4],'same-time same-key notes keep both line IDs');close(Data.strumStart(1280,0.25,1,1),96,'native default starting X');close(Data.strumStart(1280,0.75,0.5,2),764,'native scale and spacing multiplier');
  raw=fixture();raw.strumLines[1].notes[0].id=4;check(Data.issues(raw,meta).length>0,'reject invalid lane');
  raw=fixture();raw.events.push({time:500,name:'Continuous BPM Change',params:[200,32]});check(Data.issues(raw,meta).length>0,'reject BPM ramps');
  raw=fixture();check(Data.issues(raw,{bpm:0}).length>0,'reject missing BPM');
  raw.events.push({name:'BPM Change',time:0,params:[130]});var initial=Data.convert(raw,meta,'test');check(initial.bpm==130,'BPM event at zero');
  var merged=Data.mergeMeta({meta:{bpm:180}},{bpm:120,displayName:'Title'});check(merged.bpm==180 && merged.displayName=='Title','metadata merge');
  check(Data.safePath('My Mod/data/character.xml')=='My Mod/data/character.xml','spaces in safe paths');
  var old:Dynamic={song:{bpm:120,player1:'bf-pixel',player2:'senpai',gf:'gf-pixel',stage:'school',notes:[
   {mustHitSection:false,lengthInSteps:16,sectionNotes:[[500,0,125],[750,4,0]]},
   {mustHitSection:true,lengthInSteps:16,changeBPM:true,bpm:180,sectionNotes:[[2100,1,200],[2200,5,0]]}]}};
  var nativeOld=Data.legacyChart(old,{},'Senpai');
  check(nativeOld.strumLines[0].notes[0].time==500 && nativeOld.strumLines[1].notes[0].time==750,'legacy opponent section lane ownership');
  check(nativeOld.strumLines[1].notes[1].time==2100 && nativeOld.strumLines[0].notes[1].time==2200,'legacy player section lane ownership');
  check(nativeOld.strumLines[0].notes[0].sLen==125 && nativeOld.strumLines[2].characters[0]=='gf-pixel','legacy sustain and gf spelling');
  check(nativeOld.events[1].time==2000 && nativeOld.events[1].params[0]==180,'legacy BPM change retains section boundary');
  check(old.song.notes[0].sectionNotes[0][1]==0 && old.song.notes[1].sectionNotes[0][1]==1,'legacy input is not mutated');
  var typed=Data.legacyChart({song:{notes:[{mustHitSection:true,sectionNotes:[[0,0,0,2],[100,1,0,3],[200,2,0,4],[300,3,0,5]]}]}},{bpm:120},'Typed');
  check(typed.noteTypes.join(',')=='Hey!,Hurt Note,GF Sing,No Anim Note','all legacy numeric built-in note types survive');
  check(typed.strumLines[1].notes[3].type==4,'legacy No Animation keeps its note type ID');
  check(Data.legacyChart({song:{notes:[],stage:'schoolEvil'}},{bpm:190},'Thorns').stage=='school-evil','legacy native stage spelling');
  var duet=Data.legacyChart(haxe.Json.parse('{"song":{"format":"psych_v1","notes":[{"mustHitSection":true,"sectionNotes":[[500,4,125,""],[500,8,250,""]]}]}}'),{bpm:120},'GF Duet');
  check(duet.strumLines[0].notes.length==1 && duet.strumLines[2].notes.length==1,'independent GF and opponent enter separate native lines');
  var restored=Data.convert(duet,{bpm:120},'GF Duet');var rows:Array<Dynamic>=restored.notes[0].sectionNotes;
  var opp:Array<Dynamic>=null;var gfRow:Array<Dynamic>=null;for(row in rows){if(row[1]==4)opp=row;if(row[1]==8)gfRow=row;}check(rows.length==2 && opp!=null && gfRow!=null && opp[4]!=gfRow[4] && opp[2]==125 && gfRow[2]==250,'GF/opponent same-time native round trip');
  for(path in ['../test','/test','C:/test','data/../test','data\\..\\test']) {
   var rejected=false;try Data.safePath(path) catch(e:Dynamic) rejected=true;check(rejected,'reject path traversal '+path);
  }
  var c=Data.character('<!DOCTYPE codename-engine-character><character sprite="BOYFRIEND" y="350" flipX="true" isPlayer="true" color="#31B0D1" camx="12" holdTime="5"><anim name="idle" anim="BF idle dance" x="-5" fps="24"/><anim name="singLEFT" anim="BF LEFT" indices="0,2..4" loop="true"/></character>','bf');
  check(c.image=='characters/BOYFRIEND' && c.position[1]==350,'XML character image and position');
  check(c.flip_x && c._editor_isPlayer && c.sing_duration==5,'XML character properties');
  check(c.healthbar_colors[0]==49 && c.healthbar_colors[1]==176 && c.healthbar_colors[2]==209,'XML health colors');
  check(c.animations[0].anim=='idle' && c.animations[0].name=='BF idle dance' && c.animations[0].offsets[0]==-5,'XML animations');
  check(c.animations[1].indices.length==4 && c.animations[1].indices[3]==4,'animation indices and ranges');
  var stage=Data.stage('<stage zoom="0.85" folder="stages/test"><solid name="bg" color="#223344" width="1280" height="720"/><dad x="120" y="80"/><sprite name="front" sprite="front" x="20" scale="2" scroll="0.8"><anim name="idle" anim="front" loop="true"/></sprite><boyfriend x="800" y="150"/></stage>');
  check(stage.defaultZoom==0.85 && stage.opponent[0]==120 && stage.boyfriend[1]==150,'stage positions and zoom');
  check(stage.objects[0].type=='square' && stage.objects[0].scale[0]==1280,'solid background');
  check(stage.objects[1].type=='dadGroup' && stage.objects[2].type=='animatedSprite','stage draw order');
  check(stage.codenamePositions.dad[0]==120,'retain native character position names');
  check(stage.objects[2].image=='stages/test/front' && stage.objects[2].scroll[0]==0.8,'stage folder and scroll');
  var invalid=false;try Data.stage('<stage><extension name="custom"/></stage>') catch(e:Dynamic) invalid=true;check(invalid,'reject unsupported XML node');
  Sys.println('PASS: '+count+' actual Haxe Codename format checks');
 }
}'''

if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='psych-codename-tests-') as temp:
        dest=Path(temp)
        module=dest/'backend/codename/CodenameData.hx'
        module.parent.mkdir(parents=True)
        shutil.copy2(ROOT/'source/backend/codename/CodenameData.hx',module)
        (dest/'CodenameTests.hx').write_text(HARNESS)
        subprocess.run(['haxe','-cp',str(dest),'-main','CodenameTests','--interp'],check=True)
