#!/usr/bin/env python3
"""Replay lighting cues in the production stage with isolated actors, then probe its GLSL."""
from pathlib import Path
import json
import os
import re
import shutil
import subprocess
import tempfile

import test_mobile_shader_gles as shader_test
from serein_gles_probe import GLESProbe

ROOT = Path(__file__).resolve().parents[1]
STAGE = ROOT / 'source/states/stages/BackstageLighting.hx'
DATA = ROOT / 'assets/shared'
ADAPTERS = {
    'import.hx': 'using StringTools;import backend.ClientPrefs;import flixel.FlxSprite;',
    'backend/ClientPrefs.hx': 'package backend;class ClientPrefs {public static var data={lowQuality:false,shaders:true};}',
    'objects/Character.hx': 'package objects;class Character {public var shader:Dynamic;public function new(){}}',
    'flixel/FlxSprite.hx': 'package flixel;class FlxSprite {public var alpha:Float=1;public function new(){}}',
    'shaders/ErrorHandledShader.hx': '''package shaders;
class ErrorHandledShader {
 public var failed=false;
 public var lampColor:{value:Array<Float>}={value:[]};
 public dynamic function onError(e:Dynamic):Void {}
 public function new(name:String) {}
}''',
    'states/stages/BaseStage.hx': '''package states.stages;
import objects.Character;
class BaseStage {
 public var paused=false;
 public var boyfriend=new Character();
 public var dad=new Character();
 public var gf=new Character();
 public var objects:Map<String,FlxSprite>=[];
 public function getStageObject(id:String):FlxSprite return objects.get(id);
 public function new() {}
 public function createPost():Void {}
 public function update(elapsed:Float):Void {}
 public function beatHit():Void {}
 public function destroy():Void {}
 public function eventCalled(n:String,a:String,b:String,x:Null<Float>,y:Null<Float>,t:Float):Void {}
}''',
    'StageReplay.hx': '''import states.stages.BackstageLighting;
import sys.io.File;
@:access(states.stages.BackstageLighting)
class StageReplay {
 static var checks=0;
 static function check(value:Bool,message:String) {if(!value) throw message; checks++;}
 static function main() {
  var args=Sys.args();
  var data:Dynamic=haxe.Json.parse(File.getContent(args[0]));
  var events:Dynamic=haxe.Json.parse(File.getContent(args[1]));
  var s=new BackstageLighting();
  for (obj in (cast data.objects:Array<Dynamic>)) if (obj.name!=null) s.objects.set(obj.name,new FlxSprite());
  var lamps=['orangeLight','lightAbove','brightLightSmall','lightgreen','lightred'];
  for (id in lamps) check(s.objects.exists(id),'Missing light '+id);
  var modEffect={id:'mod'};
  s.gf.shader=modEffect;
  s.createPost();s.createPost();
  check(s.effects.length==3 && s.gf.shader==modEffect,'safe actor ownership');
  var last=0.,lights=0,spots=0;
  for (group in (cast events.events:Array<Dynamic>)) {
   var t:Float=group[0];check(t>=last,'event order');
   s.update((t-last)/1000);last=t;
   for (event in (cast group[1]:Array<Dynamic>)) {
    var name:String=event[0],value=Std.string(event[1]);
    if (name=='Serein Backstage Light') {
     lights++;
     check(['dad','gf','bf','all','dim','ambient'].contains(value),'light ID');
    }
    if (name=='Dadbattle Spotlight') spots++;
    s.eventCalled(name,value,Std.string(event[2]),Std.parseFloat(value),null,t);
   }
   for (id in lamps) {
    var a=s.objects[id].alpha;
    check(Math.isFinite(a) && a>=0 && a<=1,'invalid opacity');
   }
  }
  check(lights==30 && spots==6,'authored event inventory');
  s.eventCalled('Serein Backstage Light','BF','10',null,null,last);
  check(s.transition==3,'upper bound');
  s.eventCalled('Serein Backstage Light','bf','0',null,null,last);
  check(s.transition==0.06,'lower bound');
  s.update(1);
  check(s.current[1]>s.current[0],'player light');
  s.paused=true;var prev=s.current.copy();
  s.eventCalled('Serein Backstage Light','dad','bad',null,null,last); s.update(1);
  check(s.transition==0.24 && prev.join(',')==s.current.join(','),'paused');
  s.paused=false;s.update(1);
  check(s.current[0]>s.current[1],'opponent light');
  s.dad.shader.onError('driver error');check(s.dad.shader==null,'shader failure cleanup');
  s.destroy();check(s.gf.shader==modEffect && s.boyfriend.shader==null,'cleanup');
  ClientPrefs.data.shaders=false; ClientPrefs.data.lowQuality=true;
  s=new BackstageLighting();s.createPost();s.beatHit();s.update(0.1);
  check(s.pulse==0 && s.effects.length==0 && s.dad.shader==null,'low quality');
  Sys.println('PASS '+checks+' stage checks with actor doubles, '+lights+' lighting and '+spots+' spotlight events');
 }
}'''
}


def main():
    os.environ.setdefault('EGL_PLATFORM', 'surfaceless')
    os.environ.setdefault('MESA_GLES_VERSION_OVERRIDE', '2.0')
    haxe = os.environ.get('HAXE', 'haxe')
    with tempfile.TemporaryDirectory() as temp:
        dest=Path(temp)
        for name, source in ADAPTERS.items():
            (dest/name).parent.mkdir(exist_ok=True, parents=True)
            (dest/name).write_text(source)
        shutil.copy2(STAGE, dest/'states/stages/BackstageLighting.hx')
        subprocess.run([haxe,'-cp',str(dest),'--run','StageReplay',str(DATA/'stages/mainStageErect.json'),
                        str(DATA/'data/dad-battle-erect/events.json')], cwd=ROOT, check=True)
        fragment=re.search(r"@:glFragmentSource\('(.*?)'\)", STAGE.read_text(), re.S)[1]
        cases=shader_test.CASES
        try:
            shader_test.CASES=[{'name':'backstage','fragment':fragment}]
            programs=shader_test.create_programs(haxe,dest/'gl')
        finally:
            shader_test.CASES=cases
        probes=0
        with GLESProbe(client_version=2) as probe:
            for program in programs:
                stem=dest/'gl'/program['stem']
                for tex in [(128,64,32,128), (0,0,0,255), (0,0,0,0)]:
                    rgb=[1.12,0.8,0.5]
                    expected=[round(min(c*g,tex[3])) for c,g in zip(tex,rgb)]+[tex[3]]
                    r=probe.probe(stem.with_suffix('.vert'),stem.with_suffix('.frag'),render=True,
                                  uniforms={'lampColor':rgb},texture_pixel=tex,expected_pixel=expected)
                    if not r['passed']:
                        raise RuntimeError(json.dumps(r))
                    probes+=1
        print('PASS',probes,'Backstage fragment shader probes, software GLES 2')


if __name__ == '__main__':
    main()
