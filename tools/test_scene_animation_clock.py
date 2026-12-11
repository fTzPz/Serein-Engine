#!/usr/bin/env python3
"""Narrow clock regression using pinned Away3D animator/state implementations.

The exact production alignAnimationClock method runs against real AnimatorBase,
AnimationStateBase and AnimationClipState. Display events and model data are
adapters; this does not instantiate a GPU context or render a model.
"""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
AWAY = ROOT/'.haxelib/away3d/pinned'

ADAPTERS = {
    'openfl/Vector.hx': 'package openfl;typedef Vector<T>=Array<T>;',
    'openfl/Lib.hx': 'package openfl;class Lib {public static var uptime:Int=0;public static function getTimer():Int return uptime;}',
    'openfl/events/Event.hx': 'package openfl.events;class Event {public static var ENTER_FRAME="frame";public var type:String;public function new(type:String){this.type=type;}}',
    'openfl/display/Sprite.hx': '''package openfl.display;class Sprite {
 public function new() {} public function hasEventListener(type:String):Bool return false;
 public function addEventListener(type:String,fn:Dynamic):Void {} public function removeEventListener(type:String,fn:Dynamic):Void {}
}''',
    'openfl/geom/Vector3D.hx': '''package openfl.geom;class Vector3D {
 public var x:Float=0;public var y:Float=0;public var z:Float=0;public var length(get,never):Float;
 public function new() {}function get_length():Float return Math.sqrt(x*x+y*y+z*z);
}''',
    'away3d/library/assets/IAsset.hx': 'package away3d.library.assets;interface IAsset {}',
    'away3d/library/assets/Asset3DType.hx': 'package away3d.library.assets;class Asset3DType {public static var ANIMATOR="animator";}',
    'away3d/library/assets/NamedAssetBase.hx': '''package away3d.library.assets;class NamedAssetBase {
 public var completed=0;public function new() {}public function hasEventListener(type:String):Bool return false;
 public function dispatchEvent(event:openfl.events.Event):Void {if(event.type=='complete')completed++;}
}''',
    'away3d/entities/Mesh.hx': 'package away3d.entities;class Mesh {public function translateLocal(axis:openfl.geom.Vector3D,distance:Float):Void {}}',
    'away3d/animators/IAnimator.hx': 'package away3d.animators;interface IAnimator {}',
    'away3d/animators/IAnimationSet.hx': 'package away3d.animators;interface IAnimationSet {public function getAnimation(name:String):away3d.animators.nodes.AnimationNodeBase;}',
    'away3d/animators/states/IAnimationState.hx': '''package away3d.animators.states;interface IAnimationState {
 public var positionDelta(get,never):openfl.geom.Vector3D;public function phase(value:Float):Void;
 public function update(time:Int):Void;public function offset(time:Int):Void;
}''',
    'away3d/animators/nodes/AnimationNodeBase.hx': '''package away3d.animators.nodes;class AnimationNodeBase extends away3d.library.assets.NamedAssetBase {
 public var stateConstructor:away3d.animators.IAnimator->AnimationNodeBase->away3d.animators.states.IAnimationState;
}''',
    'away3d/animators/nodes/AnimationClipNodeBase.hx': '''package away3d.animators.nodes;
class AnimationClipNodeBase extends AnimationNodeBase {
 public var looping=false;public var totalDuration=1000;public var lastFrame=1;public var fixedFrameRate=true;
 public var durations:openfl.Vector<UInt>=[1000,1000];
 public function new() {super();stateConstructor=function(a,n)return new away3d.animators.states.AnimationClipState(a,cast n);}
}''',
    'away3d/events/AnimatorEvent.hx': '''package away3d.events;class AnimatorEvent extends openfl.events.Event {
 public static var START='start';public static var STOP='stop';public static var CYCLE_COMPLETE='cycle';
 public function new(type:String,animator:Dynamic)super(type);
}''',
    'away3d/events/AnimationStateEvent.hx': '''package away3d.events;class AnimationStateEvent extends openfl.events.Event {
 public static var PLAYBACK_COMPLETE='complete';public function new(type:String,a:Dynamic,s:Dynamic,n:Dynamic)super(type);
}''',
}

HARNESS = r'''import away3d.animators.AnimatorBase;
import away3d.animators.states.AnimationClipState;
import away3d.animators.states.AnimationStateBase;
import away3d.animators.nodes.AnimationClipNodeBase;
class ClipSet implements away3d.animators.IAnimationSet {
 public var clip=new AnimationClipNodeBase();public function new() {}
 public function getAnimation(name:String):away3d.animators.nodes.AnimationNodeBase return clip;
}
@:access(away3d.animators.AnimatorBase)
class ClockAnimator extends AnimatorBase implements away3d.animators.IAnimator {
 public var clips:ClipSet;
 public function new(uptime:Int,speed:Float) {
  clips=new ClipSet();super(clips);_activeAnimationName='clip';_activeNode=clips.clip;_activeState=getAnimationState(_activeNode);
  openfl.Lib.uptime=uptime;start();autoUpdate=false;playbackSpeed=speed;reset('clip',0);
 }
 override function updateDeltaTime(delta:Int):Void {
  super.updateDeltaTime(delta);
  // VertexAnimator requests currentGeometry after updating. Reading the
  // clip frame executes the same real AnimationClipState.updateFrames path.
  var frame=(cast _activeState:AnimationClipState).currentFrame;
 }
}
@:access(away3d.animators.states.AnimationStateBase)
class ClockRegressions {
 static var checks=0;
 static function check(value:Bool,message:String):Void {checks++;if(!value)throw message;}
 static function local(animator:ClockAnimator):Int return (cast animator.activeState:AnimationStateBase)._time;
 static function main():Void {
  var old=new ClockAnimator(0,1);
  old.update(10000);old.reset('clip',0);old.update(10000);
  check(old.clips.clip.completed==1,'baseline update-before-reset must reproduce the premature completion');
  for(uptime in [0,2000,50000]) for(speed in [0.5,1.0,2.0]) {
   var animator=new ClockAnimator(uptime,speed);var runtime=new ClockRuntime(10000);
   runtime.alignAnimationClock(animator,'clip');
   check(animator.time==10000 && local(animator)==0,'clock alignment starts at clip zero for uptime '+uptime+' speed '+speed);
   check(animator.clips.clip.completed==0,'clock alignment cannot emit completion for uptime '+uptime+' speed '+speed);
   animator.update(10250);
   check(local(animator)==Std.int(250*speed) && animator.clips.clip.completed==0,'subsequent song delta advances normally');
  }
  var animator=new ClockAnimator(50000,1);var runtime=new ClockRuntime(10000);
  runtime.alignAnimationClock(animator,'clip');animator.update(11000);
  check(animator.clips.clip.completed==1,'real completion occurs at the authored clip duration');
  runtime=new ClockRuntime(11000);runtime.alignAnimationClock(animator,'clip');
  check(local(animator)==0 && animator.clips.clip.completed==1,'replaying the clip resets without a second premature completion');
  Sys.println('RESULT: '+checks+' animation clock checks passed; real pinned Away3D clocks/states, no GPU.');
 }
}'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE','haxe'))
    args = parser.parse_args()
    production=(ROOT/'source/backend/serein3d/Scene3DRuntime.hx').read_text()
    match=re.search(r'    function alignAnimationClock\(.*?(?=\n    public function playAnimation)',production,re.S)
    if not match:
        raise SystemExit('Production alignment method not found')
    method=match.group().replace('function alignAnimationClock','public function alignAnimationClock',1)
    runtime='import away3d.animators.AnimatorBase;class ClockRuntime {var songTime:Float;public function new(time:Float){songTime=time;}\n'+method+'\n}'
    with tempfile.TemporaryDirectory(prefix='serein-clock-') as folder:
        dest=Path(folder)
        for name,body in {**ADAPTERS,'ClockRuntime.hx':runtime,'ClockRegressions.hx':HARNESS}.items():
            path=dest/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_text(body)
        for name in ['away3d/animators/AnimatorBase.hx','away3d/animators/states/AnimationStateBase.hx','away3d/animators/states/AnimationClipState.hx']:
            path=dest/name
            path.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(AWAY/name,path)
        subprocess.run([args.haxe,'-cp',str(dest),'--run','ClockRegressions'],cwd=dest,check=True,timeout=30)


if __name__=='__main__':
    main()
