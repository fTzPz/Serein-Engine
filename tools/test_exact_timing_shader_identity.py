#!/usr/bin/env python3
"""Exercise real Song/Conductor timing and Codename shader reload/failure identity.

Haxe 4.3.7 interpreter; graphics, HScript and filesystem lookup bridges are
adapters. Tests do not claim OpenGL driver execution or rendered sustain geometry.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from test_serein_runtime_regressions import ROOT, PRODUCTION, STUBS

ADAPTERS = {
    'backend/Rating.hx': 'package backend;class Rating {public var hitWindow:Float;}',
    'backend/ClientPrefs.hx': 'package backend;class ClientPrefs {public static var data:Dynamic={shaders:true,mobileShaderPrecision:"Medium",antialiasing:true};}',
    'hscript/IHScriptCustomBehaviour.hx': 'package hscript;interface IHScriptCustomBehaviour {public function hget(name:String):Dynamic;public function hset(name:String,value:Dynamic):Dynamic;}',
    'openfl/display/BitmapData.hx': 'package openfl.display;class BitmapData {}',
    'openfl/display/ShaderParameter.hx': 'package openfl.display;class ShaderParameter<T> {public var value:Array<T>;}',
    'openfl/display/ShaderInput.hx': 'package openfl.display;class ShaderInput<T> {public var input:T;}',
    'openfl/display/ShaderParameterType.hx': 'package openfl.display;enum abstract ShaderParameterType(String) {}',
    'backend/AssetLoader.hx': '''package backend;
class AssetLoader {
 public static function loadText(file:String):String return FileSystem.exists(file) ? File.getContent(file) : null;
}''',
    'backend/codename/CodenameModAssets.hx': '''package backend.codename;
class CodenameModAssets {
 public static var roots:Array<String>=[];
 public static function assetKey(key:String):String return StringTools.startsWith(key,"assets/") ? key.substr(7) : key;
 public static function find(key:String,?libraries:Array<String>):String {
  for(root in (libraries==null ? roots : libraries)) {var path=root+'/'+key;if(FileSystem.exists(path)) return path;}return null;
 }
}''',
}
HARNESS = r'''import backend.Song;
import backend.SongTiming;
import backend.Conductor;
import backend.ChartCameraFocus;
import backend.codename.CodenameModAssets;
import shaders.ErrorHandledShader;
class ExposedCodename extends backend.codename.CodenameShader {
 public function compile():Dynamic return __createGLProgram(glVertexSource,glFragmentSource);
}
@:access(backend.Song)
class ExactTimingRegressions {
 static var checks=0;static var failures:Array<String>=[];
 static function check(ok:Bool,message:String):Void {checks++;if(!ok){failures.push(message);Sys.println('FAIL: '+message);}}
 static function close(actual:Float,expected:Float,message:String):Void
  check(Math.isFinite(actual) && Math.abs(actual-expected)<=1e-7*Math.max(1,Math.abs(expected)),message+' ('+actual+' vs '+expected+')');
 static function rejects(fn:Void->Void,message:String):Void {
  var rejected=false;try fn() catch(error:Dynamic) rejected=true;check(rejected,message);
 }
 static function chart(bpm:Float,events:Array<Dynamic>,?notes:Array<backend.Song.SwagSection>):backend.Song.SwagSong
  return cast {bpm:bpm,events:events,notes:notes==null?[]:notes};
 static function write(path:String,text:String):Void {FileSystem.createDirectory(haxe.io.Path.directory(path));File.saveContent(path,text);}
 static function main():Void {
  var events:Array<Dynamic>=[
   [1000.5,[['Change BPM','180','']]],
   [750.25,[['Change BPM','240','']]],
   [875.375,[['Change BPM','60','']]]
  ];
  Conductor.mapBPMChanges(chart(120,events));Conductor.bpm=120;
  close(Conductor.getStep(750.25),6.002,'fractional first tempo boundary keeps the fractional step');
  close(Conductor.getStep(875.375),8.004,'second change integrates the preceding faster segment');
  close(Conductor.getStep(1000.5),8.5045,'third change integrates every previous segment');
  close(Conductor.getStep(1500),14.4985,'post-change position integrates the final tempo');
  check(Conductor.getBPMFromSeconds(750.249999).bpm==120 && Conductor.getBPMFromSeconds(750.25).bpm==240,'tempo changes exactly at its timestamp, with no one-millisecond lookahead');
  for(time in [-1000.0,-0.5,0.0,750.249999,750.25,750.250001,875.375,1000.5,1500.0,4000.0])
   close(Conductor.beatToSeconds(Conductor.getBeat(time)),time,'time/beat inverse at '+time);
  check(Conductor.getStepRounded(750.25)==6 && Conductor.getStepRounded(812.62)==6 && Conductor.getStepRounded(812.625)==7,'integer steps floor the complete integrated fractional position');
  Conductor.bpm=3000;
  close(Conductor.getStep(250),2,'earlier tempo lookup is independent of the currently playing BPM');
  close(Conductor.getStep(760.25-20),5.922,'note offset selects the segment at the adjusted timestamp');

  Conductor.mapBPMChanges(chart(120,[
   [500.2,[['Change BPM','60','']]], [500.1,[['Change BPM','240','']]]
  ]));
  close(Conductor.getBPMFromSeconds(500.15).bpm,240,'sub-millisecond tempo changes sort by Float time');
  close(Conductor.getStep(500.2),500.1/125+0.1/62.5,'sub-millisecond tempo interval is retained');

  var sections:Array<backend.Song.SwagSection>=[
   {sectionNotes:[],sectionBeats:4,mustHitSection:false},
   {sectionNotes:[],sectionBeats:4,mustHitSection:true,changeBPM:true,bpm:180}
  ];
  Conductor.mapBPMChanges(chart(120,[[500,[['Change BPM','240','']]],[1000,[['Change BPM','60','']]]],sections));
  close(Conductor.getBPMFromSeconds(1999.99).bpm,60,'section BPM waits for its authored beat after timed changes');
  close(Conductor.getBPMFromSeconds(2000).bpm,180,'section BPM merges at its exact musical boundary');
  close(Conductor.beatToSeconds(4),2000,'section and event timelines share one inverse map');
  sections[0].sectionBeats=3.125;
  Conductor.mapBPMChanges(chart(120,[],sections));
  close(Conductor.getBPMFromSeconds(1562.5).stepTime,12.5,'fractional section beat lengths are not rounded in the BPM map');

  Conductor.mapBPMChanges(chart(120,[[0,[['Change BPM','180',''],['Change BPM','240','']]]],[
   {sectionNotes:[],sectionBeats:4,mustHitSection:false,changeBPM:true,bpm:60}
  ]));
  check(Conductor.getBPMFromSeconds(0).bpm==240,'at shared time explicit events follow section tempo and preserve declaration order');
  Conductor.mapBPMChanges(chart(120,[[500,[['Change BPM','180','']]]]),[[500,[['Change BPM','240','']]]]);
  check(Conductor.getBPMFromSeconds(500).bpm==180,'external event chart is merged before in-song events, matching runtime dispatch');
  Conductor.mapBPMChanges(chart(120,[[-100,[['Change BPM','60','']]],[-50,[['Change BPM','240','']]]]));
  close(Conductor.getStep(0),0,'pre-roll BPM changes leave step zero anchored at time zero');
  close(Conductor.getStep(-100),-1,'pre-roll segments integrate backwards from the origin');
  close(Conductor.getStep(-225),-2,'times before the first change use the initial chart BPM');
  for(time in [-500.0,-100.0,-75.0,-50.0,-25.0,0.0,100.0])
   close(Conductor.beatToSeconds(Conductor.getBeat(time)),time,'pre-roll time/beat inverse at '+time);

  Conductor.mapBPMChanges(chart(120,[[1500,[['Change BPM','240','']]]]));
  var start=Conductor.getStep(1000);
  check(Math.round(Conductor.getStep(2000)-start)==12,'sustain spanning a tempo change contains all twelve authored steps');
  var expected=[1000.0,1125.0,1250.0,1375.0,1500.0,1562.5,1625.0,1687.5,1750.0,1812.5,1875.0,1937.5];
  for(i in 0...expected.length) close(Conductor.beatToSeconds((start+i)/4),expected[i],'sustain step time '+i);

  var v2:Dynamic={format:'psych_v2',song:'timing-fixture',bpm:120,
   bpmChanges:[{time:500.0,bpm:240.0}],
   notes:[{t:1249.0,d:5,l:0.0},{t:1250.0,d:0,l:0.0},{t:2300.0,d:1,l:0.0}],
   events:([{t:750.25,name:'Camera Focus',v:{target:'player'}},{t:1600.5,name:'Camera Focus',v:{target:'girlfriend'}},
    {t:700.2,name:'Later',v:{val1:'a'}},{t:700.1,name:'Earlier',v:{val1:'b'}}]:Array<Dynamic>)
  };
  var song=Song.parseJSON(haxe.Json.stringify(v2));
  check(song!=null && song.notes.length==3,'v2 creates four-beat sections from the exact tempo map');
  check(song.notes[0].sectionNotes.length==1 && song.notes[1].sectionNotes.length==1,'notes on either side of a tempo-adjusted section boundary stay in the correct section');
  check(!song.notes[0].mustHitSection && song.notes[1].mustHitSection,'future Camera Focus is not applied to the beginning of its section');
  check(song.notes[2].gfSection==true,'girlfriend focus remains the next section default');
  check(song.notes[0].sectionNotes[0][1]==5,'exact timing conversion preserves absolute note lanes');
  var focusEvents:Array<Dynamic>=[];
  for(event in song.events) {var group:Array<Dynamic>=event[1];if(group[0][0]=='Camera Focus') focusEvents.push(event);}
  check(focusEvents.length==2 && focusEvents[0][0]==750.25 && focusEvents[0][1][0][1]=='player'
   && focusEvents[1][0]==1600.5 && focusEvents[1][1][0][1]=='girlfriend','both focus events retain exact timestamps and native dispatch targets');
  check(song.events[1][0]==700.1 && song.events[2][0]==700.2,'all v2 event sorting retains sub-millisecond order');
  Conductor.mapBPMChanges(song);
  close(Conductor.beatToSeconds(4),1250,'v2 conversion and runtime Conductor use the same boundary');
  close(Conductor.getBPMFromSeconds(500).bpm,240,'v2 BPM event reaches the runtime map at the original time');
  for(target in ['player','opponent','girlfriend']) check(ChartCameraFocus.normalize(target)==target,'native camera target '+target);
  check(ChartCameraFocus.normalize(' GF ')=='girlfriend' && ChartCameraFocus.normalize('unknown')==null,'camera target parsing accepts explicit aliases and rejects unknown targets');

  for(bad in [0.0,-1.0,Math.NaN,Math.POSITIVE_INFINITY,Math.NEGATIVE_INFINITY]) {
   rejects(()->SongTiming.build(bad,[],[]),'invalid base BPM is rejected before timeline construction: '+bad);
   rejects(()->Song.downgradeFromV2({bpm:bad,notes:[],events:[]}),'invalid v2 base BPM cannot enter a section loop: '+bad);
   rejects(()->Song.downgradeFromV2({bpm:120,notes:[],events:[],bpmChanges:[{time:250,bpm:bad}]}),'invalid v2 changed BPM cannot enter a section loop: '+bad);
  }
  for(bad in ['0','-1','1e309'])
   check(Song.parseJSON('{"format":"psych_v2","song":"bad-tempo","bpm":'+bad+',"notes":[],"events":[]}')==null,'invalid on-disk v2 BPM returns a load failure: '+bad);
  Conductor.mapBPMChanges(chart(120,[[250,[['Change BPM','0',''],['Change BPM','-1',''],['Change BPM','NaN',''],['Change BPM','Infinity','']]]]));
  check(Conductor.getBPMFromSeconds(1000).bpm==120,'invalid legacy BPM event values do not corrupt a valid tempo map');
  Conductor.bpm=120;Conductor.bpm=Math.NaN;Conductor.bpm=0;
  check(Conductor.bpm==120 && Conductor.stepCrochet==125,'invalid runtime tempo assignments cannot poison crochet values');
  Conductor.clearBPMChanges();Conductor.bpm=102;
  close(Conductor.getStep(1000),6.8,'released gameplay map lets menu music use its own live BPM');
  Conductor.bpm=128;
  close(Conductor.beatToSeconds(4),1875,'calibration music can set its own BPM after gameplay cleanup');

  ErrorHandledShader.brokenShaders.clear();
  write('assets/shaders/default.frag','void main() { gl_FragColor = vec4(0.0); }');
  var bundled=new ExposedCodename();bundled.loadShaderFile('assets/shaders/default.frag');
  check(bundled.fileName=='assets/shaders/default.frag','bundled fragment found without mod override');
  write('mods/a/shaders/shared.frag','void main() { gl_FragColor = vec4(1.0); }');
  write('mods/b/shaders/shared.frag','void main() { gl_FragColor = vec4(0.5); }');
  CodenameModAssets.roots=['mods/a'];
  var shader=new ExposedCodename();shader.loadShaderFile('shared');var first=shader.failureKey;
  flixel.system.FlxAssets.FlxShader.fail=true;var removed=0;shader.onError=function(_) removed++;
  check(shader.compile()==null && shader.failed && ErrorHandledShader.isBroken(first),'actual Codename shader records the failing loaded source pair');
  CodenameModAssets.roots=['mods/b'];shader.loadShaderFile('shared');
  check(!shader.failed && shader.failureKey!=first,'loading same Codename filename from a different mod refreshes failure identity');
  flixel.system.FlxAssets.FlxShader.fail=false;
  check(shader.compile()!=null && !shader.failed,'replacement Codename source compiles independently');
  CodenameModAssets.roots=['mods/a'];shader.loadShaderFile('shared');var calls=flixel.system.FlxAssets.FlxShader.compileCalls;
  check(shader.failed && shader.failureKey==first,'reloading original failing Codename source restores its quarantine');
  check(shader.compile()==null && removed==2 && flixel.system.FlxAssets.FlxShader.compileCalls==calls,'cached Codename failure still invokes removal without a second driver call');
  Sys.println('RESULT: '+checks+' exact timing/shader identity checks, '+failures.length+' failures; no GPU/device execution.');
  if(failures.length>0) Sys.exit(1);
 }
}'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    args = parser.parse_args()
    for platform in ('desktop', 'android'):
        with tempfile.TemporaryDirectory(prefix='serein-exact-' + platform + '-') as folder:
            dest = Path(folder)
            for name, body in {**STUBS, **ADAPTERS, 'ExactTimingRegressions.hx': HARNESS}.items():
                path = dest/name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(body)
            for name in PRODUCTION + ['backend/Conductor.hx', 'backend/codename/CodenameShader.hx', 'backend/codename/CodenameShaderSource.hx']:
                path = dest/name
                path.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(ROOT/'source'/name,path)
            command = [args.haxe,'-cp',str(dest),'-cp',str(ROOT/'shared'),'-D','MODS_ALLOWED','-D','HSCRIPT_ALLOWED']
            if platform == 'android':
                command += ['-D','android']
            subprocess.run(command+['--run','ExactTimingRegressions'],cwd=dest,check=True,timeout=30)


if __name__ == '__main__':
    main()
