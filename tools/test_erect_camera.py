#!/usr/bin/env python3
"""Execute the shipped Lua camera script and replay the reported songs' events."""
import ctypes
import ctypes.util
import json
import subprocess
import shutil
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
if not (ROOT/'example_mods/erect/scripts/erect-events.lua').is_file():
    print('SKIP: optional legacy Moon Erect pack is not shipped; the release uses built-in P-Slice assets.')
    sys.exit(0)
lua = ctypes.CDLL(ctypes.util.find_library('lua5.4'))
lua.luaL_newstate.restype = ctypes.c_void_p
lua.luaL_openlibs.argtypes = [ctypes.c_void_p]
lua.luaL_loadstring.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
lua.lua_pcallk.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_ssize_t, ctypes.c_void_p]
lua.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
lua.lua_tolstring.restype = ctypes.c_char_p
lua.lua_close.argtypes = [ctypes.c_void_p]

state = lua.luaL_newstate()
lua.luaL_openlibs(state)
def execute(source):
    if lua.luaL_loadstring(state, source.encode()) or lua.lua_pcallk(state, 0, 0, 0, 0, None):
        raise RuntimeError(lua.lua_tolstring(state, -1, None).decode())

execute('''
properties={defaultCamZoom=1.05,camZoomingMult=1,playbackRate=1,['camGame.zoom']=1.05,['camHUD.zoom']=1}
curBpm=160;curBeat=0;zooms=true;stageId="stage";count=0
function getEasingValue(name,t)
 if name=='expoOut' then return 1-2^(-10*t) end
 if name=='expoIn' then return 2^(10*t-10) end
 if name=='sineOut' then return math.sin(t*math.pi/2) end
 if name=='sineInOut' then return -math.cos(math.pi*t)/2+0.5 end
 if name=='quadOut' then return 1-(1-t)^2 end
 if name=='quadIn' then return t*t end
 if name=='quartIn' then return t^4 end
 if name=='smoothStepInOut' then return t*t*(3-2*t) end
 if name=='smoothStepIn' then local u=t/2;return 2*u*u*(3-2*u) end
 if name=='elasticOut' then return 2^(-10*t)*math.sin((t-0.1)*2*math.pi/0.4)+1 end
 if name=='elasticInOut' then
  local u=t-0.5
  if t<0.5 then return -0.5*2^(10*u)*math.sin((u-0.1)*2*math.pi/0.4) end
  return 2^(-10*u)*math.sin((u-0.1)*2*math.pi/0.4)*0.5+1
 end
 assert(name=='linear','unknown easing '..name);return t
end
function getProperty(key) return properties[key] end
function setProperty(key,value) properties[key]=value end
function getPropertyFromClass(class,key) if key=="curStage" then return stageId end;return zooms end
function cameraSetTarget(target)
 properties['camFollow.x']=target=='boyfriend' and 1000 or 300
 properties['camFollow.y']=500
end
function check(ok,why) assert(ok,why);count=count+1 end
function close(a,b,why) check(math.abs(a-b)<0.00001,why) end
''')
execute((ROOT/'example_mods/erect/scripts/erect-events.lua').read_text())
execute('''
onCreatePost()
onEvent('Moon Zoom Camera','1.2','32,expoOut,stage')
onUpdatePost(1.5)
close(properties.defaultCamZoom,1.05+(1.26-1.05)*(1-2^-5),'steps and expoOut midpoint')
onUpdatePost(1.5)
close(properties.defaultCamZoom,1.26,'32 steps at 160 BPM take three seconds')
close(properties['camGame.zoom'],1.26,'camera reaches the same baseline')
onEvent('Moon Zoom Camera','1','8,linear,stage');onUpdatePost(0.375)
close(properties.defaultCamZoom,1.155,'retarget from current zoom')
onEvent('Moon Zoom Camera','1.3','8,linear,stage');onUpdatePost(0)
close(properties.defaultCamZoom,1.155,'retarget never jumps')
onEvent('Moon Zoom Camera','1','0,linear,stage');onUpdatePost(1)
close(properties.defaultCamZoom,1.05,'instant cancels an unfinished transition')
onBeatHit();onUpdatePost(0)
close(properties['camGame.zoom'],1.065,'beat bop is separate from zoom baseline')
onUpdatePost(2)
check(properties['camGame.zoom']>1.05 and properties['camGame.zoom']<1.0501,'bop decays without drifting')
zooms=false;onEvent('Moon Zoom Camera','4','0,linear,stage');onUpdatePost(0)
close(properties.defaultCamZoom,1.05,'camera zoom preference honored');zooms=true
properties.playbackRate=2;onEvent('Moon Zoom Camera','1.2','32,linear,stage');onUpdatePost(1.5)
close(properties.defaultCamZoom,1.26,'playback rate changes transition duration');properties.playbackRate=1
onEvent('Moon Focus Camera','0','20,-10');onEvent('Moon Focus Camera','0','20,-10')
close(properties['camFollow.x'],1020,'repeated focus offsets never accumulate')
close(properties['camFollow.y'],490,'focus Y offset')
onEvent('Moon Zoom Camera','1','0,linear,stage');onEvent('Moon Zoom Camera','1.2','32,expo,stage');onUpdatePost(1.5)
close(properties.defaultCamZoom,1.05+0.21/32,'source expo shorthand uses In easing')
''')
# Check the display-free easing doubles against the actual pinned Flixel class.
with tempfile.TemporaryDirectory(prefix='psych-easing-') as temp:
    temp=Path(temp);lib=temp/'flixel/tweens';lib.mkdir(parents=True)
    shutil.copy2(ROOT/'.haxelib/flixel/pinned/flixel/tweens/FlxEase.hx',lib/'FlxEase.hx')
    names=['linear','expoIn','expoOut','sineOut','sineInOut','quadIn','quadOut','quartIn','smoothStepIn','smoothStepInOut','elasticOut','elasticInOut']
    code='import flixel.tweens.FlxEase; class Eases { static function main() {var out:Array<Dynamic>=[];for(name in '+json.dumps(names)+')for(t in [0.1,0.25,0.5,0.75,0.9])out.push([name,t,Reflect.callMethod(FlxEase,Reflect.field(FlxEase,name),[t])]);Sys.println(haxe.Json.stringify(out));}}'
    (temp/'Eases.hx').write_text(code)
    values=json.loads(subprocess.check_output(['haxe','-cp',str(temp),'--run','Eases'],text=True))
    for name,t,value in values: execute('close(getEasingValue('+json.dumps(name)+','+str(t)+'),'+str(value)+',"native easing double matches pinned Flixel")')
for folder in sorted((ROOT/'example_mods/erect/data').iterdir()):
    song=folder.name
    chart=json.loads((ROOT/f'example_mods/erect/data/{song}/{song}-erect.json').read_text())['song']
    stage=json.loads((ROOT/'assets/base_game/shared/stages'/ (chart['stage']+'.json')).read_text())
    commands=['stageId='+json.dumps(chart['stage'])+';properties.defaultCamZoom='+str(stage['defaultZoom'])+';onCreatePost();curBpm='+str(chart['bpm'])]
    previous=0
    for at,events in chart['events']:
        delta=(at-previous)/1000
        for _ in range(int(delta*120)):
            commands.append('onUpdatePost(1/120)')
        commands.append(f'onUpdatePost({delta-int(delta*120)/120})')
        for name,v1,v2 in events:
            if name.startswith('Moon '): commands.append('onEvent('+','.join(json.dumps(v) for v in [name,v1,v2])+')')
        commands.append("check(properties['camGame.zoom']>0.5 and properties['camGame.zoom']<2,'reported chart zoom remains bounded')")
        previous=at
    commands.append("onUpdatePost(30);check(properties['camGame.zoom']>0.5 and properties['camGame.zoom']<2,'reported chart settles')")
    execute('\n'.join(commands))
execute("print('PASS: '..count..' actual Lua Erect camera checks')")
lua.lua_close(state)
