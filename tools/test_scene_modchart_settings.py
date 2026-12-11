#!/usr/bin/env python3
"""Independent production-code checks for settings, 3D data/math and modchart scheduling.

Uses the pinned OpenFL Vector3D implementation. PlayField/FlxG are minimal adapters;
these checks do not create a renderer, load a model, or assert device GPU behavior.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRODUCTION = [
    'backend/SettingsValue.hx', 'backend/serein3d/SceneDefinition.hx',
    'backend/serein3d/SceneTimeline.hx', 'modchart/backend/math/View3D.hx',
    'modchart/backend/math/Vector3.hx', 'modchart/engine/events/Event.hx',
    'modchart/engine/events/EventManager.hx', 'modchart/engine/events/EventType.hx',
    'modchart/engine/events/types/SetEvent.hx',
]
STUBS = {
    'import.hx': 'import modchart.backend.math.Vector3;using StringTools;',
    'flixel/FlxG.hx': 'package flixel;class FlxG {public static var width=1280;public static var height=720;}',
    'modchart/Config.hx': 'package modchart;class Config {public static var CAMERA3D_ENABLED=false;}',
    'modchart/engine/PlayField.hx': '''package modchart.engine;
class PlayField {
 public var values:Map<String,Float>=[];
 public var writes:Array<{name:String,value:Float,player:Int}>=[];
 public function new() {}
 public function setPercent(name:String,value:Float,player:Int):Void {
  values.set(name.toLowerCase()+':'+player,value);writes.push({name:name,value:value,player:player});
 }
 public function getPercent(name:String,player:Int):Float {
  var key=name.toLowerCase()+':'+player;return values.exists(key)?values.get(key):0;
 }
}''',
}

HARNESS = r'''import backend.SettingsValue;
import backend.serein3d.SceneDefinition;
import backend.serein3d.SceneTimeline;
import modchart.backend.math.View3D;
import modchart.engine.PlayField;
import modchart.engine.events.Event;
import modchart.engine.events.EventManager;
import modchart.engine.events.types.SetEvent;
class TypedPreferences {
 public var framerate:Int=120;public var noteOffset:Int=0;public var alpha:Float=1;
 public function new() {}
}
class IndependentRegressions {
 static var checks=0;static var failures:Array<String>=[];
 static function check(ok:Bool,message:String):Void {checks++;if(!ok){failures.push(message);Sys.println('FAIL: '+message);}}
 static function close(a:Float,b:Float,eps:Float=1e-7):Bool return Math.isFinite(a) && Math.isFinite(b) && Math.abs(a-b)<=eps;
 static function rejects(action:Void->Void,message:String):Void {
  var rejected=false;try action() catch(e:Dynamic) rejected=true;check(rejected,message);
 }
 static function scene(data:Dynamic):Dynamic return SceneDefinition.parse(haxe.Json.stringify(data));
 static function vectorClose(a:Vector3,b:Vector3):Bool return close(a.x,b.x)&&close(a.y,b.y)&&close(a.z,b.z);
 static function main():Void {
  var prefs=new TypedPreferences();var integer:Dynamic=SettingsValue.number(120,1,15,30,240,true);
  check(Type.typeof(integer)==TInt && integer==135,'integer settings return an actual Int value');
  Reflect.setField(prefs,'framerate',integer);check(prefs.framerate==135,'integer framerate survives reflective preference assignment');
  Reflect.setField(prefs,'noteOffset',SettingsValue.number(0,-1,5,-200,200,true));
  check(prefs.noteOffset==-5,'negative integer input offset retains signed value');
  check(SettingsValue.number(240,1,15,30,240,true)==240,'integer slider clamps at maximum');
  check(SettingsValue.number(-200,-1,5,-200,200,true)==-200,'integer slider clamps at minimum');
  check(close(SettingsValue.number(0.2,1,0.1,0,1,false),0.3),'opacity increments avoid accumulated decimal error');
  check(close(SettingsValue.number(Math.NaN,0,0.1,0,1,false),0),'non-finite saved number recovers to minimum');
  check(SettingsValue.choice('last',1,['first','middle','last'])=='first','choice wraps forwards');
  check(SettingsValue.choice('first',-1,['first','middle','last'])=='last','choice wraps backwards');
  check(SettingsValue.choice('removed',-1,['first','last'])=='first','removed saved choice repairs to a supported value');
  check(SettingsValue.choice('saved',1,[])=='saved','empty options do not overwrite saved value');

  var pf=new PlayField(),manager=new EventManager(pf),events:Array<Event>=[];
  for(i in 0...700) events.push(new SetEvent('Drunk',i*0.25,i,0,manager));
  for(i in 0...events.length) manager.add(events[events.length-1-i]);
  check(manager.totalEvents==700,'named modchart queue retains more than 256 events');
  var chainOK=true;
  for(i in 0...events.length) if(manager.getLastEventBefore(events[i])!=(i==0?null:events[i-1])) chainOK=false;
  check(chainOK,'all 700 chronological predecessor links survive reverse insertion');
  manager.update(699*0.25);
  check(pf.writes.length==700 && pf.getPercent('Drunk',0)==699,'large queue executes every event through exact final beat');
  check(pf.writes[0].value==0 && pf.writes[699].value==699,'execution order follows beat order');
  manager.update(800);check(pf.writes.length==700,'one-shot events do not fire twice');
  manager.update(Math.NaN);check(pf.writes.length==700,'non-finite frame beat is ignored');
  rejects(()->manager.add(new Event(Math.POSITIVE_INFINITY,null,manager)),'non-finite event beat is rejected');

  pf=new PlayField();manager=new EventManager(pf);
  var p0late=new SetEvent('DrUnK',10,1,0,manager);
  var p1=new SetEvent('drunk',8,3,1,manager);
  var p0early=new SetEvent('drunk',5,2,0,manager);
  manager.add(p0late);manager.add(p1);manager.add(p0early);
  check(manager.getLastEventBefore(p0late)==p0early,'case-insensitive named timeline repairs out-of-order predecessor');
  check(manager.getLastEventBefore(p1)==null && manager.getLastEventBefore(p0early)==null,'predecessor links never cross players');
  var equalA=new SetEvent('drunk',10,4,0,manager),equalB=new SetEvent('drunk',10,5,0,manager);
  manager.add(equalA);manager.add(equalB);
  check(manager.getLastEventBefore(equalA)==p0late && manager.getLastEventBefore(equalB)==equalA,'equal-beat declaration order is stable');
  manager.update(10);check(pf.getPercent('drunk',0)==5 && pf.getPercent('drunk',1)==3,'same-beat writes and per-player state stay ordered');
  var boundaryCount=0;manager=new EventManager(new PlayField());
  manager.add(new Event(4.125,_->boundaryCount++,manager));
  manager.update(4.124999);check(boundaryCount==0,'event does not fire before fractional boundary');
  manager.update(4.125);check(boundaryCount==1,'event fires on exact fractional boundary');
  var repeatCount=0;manager.add(new Event(5,_->repeatCount++,manager,true));
  manager.update(5);manager.update(5.25);check(repeatCount==2,'mercy event retains repeating callback');

  var view=new View3D();var origin=new Vector3(640,360,0);
  var original=new Vector3(740,400,0),projected=view.transformVector(original);
  check(projected==original && close(projected.x,740) && close(projected.y,400),'90-degree default keeps zero-depth note positions and mutates in place');
  view.fov=Math.PI/3;projected=view.transformVector(new Vector3(740,360,0));
  check(close(projected.x-640,100*Math.sqrt(3)),'FOV setter updates projection immediately');
  view.fov=2*Math.PI/3;projected=view.transformVector(new Vector3(740,360,0));
  check(close(projected.x-640,100/Math.sqrt(3)),'wider FOV makes displacement smaller');
  view.fov=Math.PI/2;
  var near=view.transformVector(new Vector3(740,360,0)),distant=view.transformVector(new Vector3(740,360,-3));
  check(close(distant.x-640,(near.x-640)/4),'perspective scales displacement with depth');
  projected=view.transformVector(new Vector3(740,360,2));check(projected.z==1e9,'behind-plane projection is clipped without infinities');
  rejects(()->view.fov=0,'zero FOV is rejected');
  rejects(()->view.fov=Math.PI,'180-degree FOV is rejected');
  rejects(()->view.fov=Math.NaN,'non-finite FOV is rejected');
  rejects(()->view.near=-1,'negative near plane is rejected');
  rejects(()->view.far=0,'zero far plane is rejected');
  view.near=1;view.far=1;
  check(view.transformVector(new Vector3(740,360,-5)).z==1e9,'transient degenerate clip range does not emit infinite coordinates');
  view.far=100;
  check(Math.isFinite(view.transformVector(new Vector3(740,360,-5)).x),'projection recovers after near/far range update');
  view=new View3D();view.lookAt(new Vector3(0,0,10),new Vector3(0,0,0),new Vector3(0,1,0));
  var targetScreen=view.transformVector(new Vector3(0,0,0));
  check(close(targetScreen.x,640) && close(targetScreen.y,360),'look-at target projects at the default screen center');
  var input=new Vector3(3,5,-8);view.transformVector(input);
  view.position.x=4;var fresh=new View3D();fresh.lookAt(view.position,view.target,view.up);
  check(vectorClose(view.transformVector(input),fresh.transformVector(input)),'direct camera position mutation invalidates cached basis');
  view.target.y=7;fresh=new View3D();fresh.lookAt(view.position,view.target,view.up);
  check(vectorClose(view.transformVector(input),fresh.transformVector(input)),'direct camera target mutation invalidates cached basis');
  view.up.setTo(1,0,0);fresh=new View3D();fresh.lookAt(view.position,view.target,view.up);
  check(vectorClose(view.transformVector(input),fresh.transformVector(input)),'direct camera up-vector mutation invalidates cached basis');
  view.lookAt(new Vector3(0,0,0),new Vector3(0,0,-1),new Vector3(0,0,1));
  projected=view.transformVector(new Vector3(0,0,-2),new Vector3());
  check(Math.isFinite(projected.x)&&Math.isFinite(projected.y)&&projected.z!=1e9,'parallel up direction uses a finite alternate basis');

  var data=scene({version:1,materials:[{id:'metal',color:'#abcdef'}],objects:[{id:'child',type:'cube',parent:'root',material:'metal'},{id:'root',type:'group'}]});
  check(data.objects[0].parent=='root' && data.objects[0].scale[0]==1,'forward-declared parent and default transform validate');
  check(data.materials[0].color==0xABCDEF && data.camera.fov==60,'scene defaults and RGB color parsing are deterministic');
  rejects(()->scene({version:2}),'unsupported scene version rejected');
  rejects(()->SceneDefinition.parse('[]'),'array is not a scene object');
  rejects(()->scene({version:1,objects:[{id:'camera',type:'group'}]}),'reserved camera object id rejected');
  rejects(()->scene({version:1,objects:[{id:'a',type:'group'},{id:'a',type:'cube'}]}),'duplicate object id rejected');
  rejects(()->scene({version:1,materials:[{id:'m'},{id:'m'}]}),'duplicate material id rejected');
  rejects(()->scene({version:1,objects:[{id:'a',type:'cube',material:'missing'}]}),'unknown material reference rejected');
  rejects(()->scene({version:1,objects:[{id:'a',type:'group',parent:'missing'}]}),'unknown parent reference rejected');
  rejects(()->scene({version:1,objects:[{id:'a',type:'group',parent:'a'}]}),'self-parent rejected');
  rejects(()->scene({version:1,objects:[{id:'a',type:'group',parent:'b'},{id:'b',type:'group',parent:'c'},{id:'c',type:'group',parent:'a'}]}),'indirect parent cycle rejected independent of declaration order');
  rejects(()->scene({version:1,objects:[{id:'a',type:'cube',scale:[1,0,1]}]}),'zero object scale rejected');
  rejects(()->scene({version:1,objects:[{id:'a',type:'cube',size:[1,-2,1]}]}),'negative primitive dimension rejected');
  rejects(()->scene({version:1,objects:[{id:'a',type:'cube',position:[1,2]}]}),'incomplete 3D vector rejected');
  rejects(()->scene({version:1,objects:[{id:'a',type:'cube',visible:'false'}]}),'non-boolean visibility rejected before GPU allocation');
  rejects(()->scene({version:1,camera:{position:[1,2,3],target:[1,2,3]}}),'zero-length camera look direction rejected');
  rejects(()->scene({version:1,camera:{near:10,far:5}}),'inverted camera clip interval rejected');
  rejects(()->SceneDefinition.parse('{"version":1,"camera":{"fov":1e999}}'),'non-finite JSON number rejected');
  rejects(()->scene({version:1,lights:[{id:'sun',type:'directional',direction:[0,0,0]}]}),'zero directional light vector rejected');
  rejects(()->scene({version:1,tracks:[{target:'missing',property:'x',keys:[{beat:0,value:0}]}]}),'unknown track reference rejected');
  rejects(()->scene({version:1,tracks:[{target:'camera',property:'fov',keys:[{beat:0,value:180}]}]}),'out-of-range FOV key rejected');
  rejects(()->scene({version:1,tracks:[{target:'camera',property:'x',keys:[{beat:2,value:1},{beat:1,value:2}]}]}),'descending key times rejected');
  rejects(()->scene({version:1,tracks:[{target:'camera',property:'x',keys:[]}]}),'empty track rejected');
  rejects(()->scene({version:1,tracks:[{target:'camera',property:'x',keys:[{beat:0,value:1,ease:'mystery'}]}]}),'unsupported easing rejected');
  rejects(()->scene({version:1,tracks:[{target:'camera',property:'x',keys:[{beat:0,value:1}]},{target:'camera',property:'x',keys:[{beat:2,value:2}]}]}),'ambiguous duplicate property tracks rejected');
  for(path in ['../model.obj','a/../b.obj','./model.obj','/model.obj','C:/model.obj','https://host/model.obj','models//cube.obj','models/','model\x00.obj'])
   rejects(()->SceneDefinition.relativePath(path),'unsafe model path rejected: '+path);
  check(SceneDefinition.relativePath('models\\level\\cube.obj')=='models/level/cube.obj','Windows relative asset path normalized');
  check(SceneDefinition.relativePath('models/cube.obj')=='models/cube.obj','valid relative model path preserved');

  var keys:Array<Dynamic>=[{beat:0.0,value:0.0,ease:'linear'},{beat:4.0,value:100.0,ease:'linear'}];
  check(SceneTimeline.sample(keys,-1,7)==7,'timeline before first key restores initial transform');
  check(SceneTimeline.sample(keys,0,7)==0 && SceneTimeline.sample(keys,4,7)==100,'timeline samples exact endpoint keys');
  check(SceneTimeline.sample(keys,1,7)==25 && SceneTimeline.sample(keys,9,7)==100,'linear interpolation and end hold');
  SceneTimeline.sample(keys,9,7);check(SceneTimeline.sample(keys,1,7)==25,'backward seek does not retain future tween state');
  for(pair in [{ease:'quadInOut',value:12.5},{ease:'cubeInOut',value:6.25},{ease:'sineInOut',value:(1-Math.sqrt(0.5))*50}]) {
   keys[1].ease=pair.ease;check(close(SceneTimeline.sample(keys,1,7),pair.value),'incoming key easing '+pair.ease);
   check(close(SceneTimeline.sample(keys,2,7),50),'easing midpoint '+pair.ease);
  }
  keys[1].ease='step';check(SceneTimeline.sample(keys,3.999,7)==0 && SceneTimeline.sample(keys,4,7)==100,'step interpolation changes exactly at key beat');
  keys=[{beat:0.0,value:1.0},{beat:0.0,value:2.0},{beat:2.0,value:4.0,ease:'linear'}];
  check(SceneTimeline.sample(keys,0,9)==2 && SceneTimeline.sample(keys,1,9)==3,'equal-time keys use last declaration without zero-length division');
  check(SceneTimeline.sample(keys,Math.NaN,9)==9 && SceneTimeline.sample([],1,9)==9,'invalid beat or missing track restores initial value');
  Sys.println('RESULT: '+checks+' checks, '+failures.length+' failures; pinned OpenFL Vector3D; no GPU or device test.');
  if(failures.length>0) Sys.exit(1);
 }
}'''

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    args = parser.parse_args()
    vector = ROOT / '.haxelib/openfl/pinned/src/openfl/geom/Vector3D.hx'
    if not vector.is_file():
        raise SystemExit('Pinned OpenFL Vector3D source is required: ' + str(vector))
    with tempfile.TemporaryDirectory(prefix='serein-independent-') as temporary:
        dest = Path(temporary)
        for name, body in {**STUBS, 'IndependentRegressions.hx': HARNESS}.items():
            path = dest / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(body)
        for name in PRODUCTION:
            path = dest / name
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / 'source' / name, path)
        target = dest / 'openfl/geom/Vector3D.hx'
        target.parent.mkdir(parents=True)
        shutil.copy2(vector, target)
        subprocess.run([args.haxe, '-cp', str(dest), '--run', 'IndependentRegressions'], cwd=dest, check=True)


if __name__ == '__main__':
    main()
