#!/usr/bin/env python3
"""Execute production Lua initialization/cleanup against a deterministic Lua API.

This checks loader control flow, stack error selection and state ownership. It
does not execute arbitrary mod callbacks or replace a Windows playthrough.
"""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def method(source, start, end):
    return source[source.index(start):source.index(end, source.index(start))]


HARNESS = r'''using StringTools;
class LuaState {
 public var stack:Array<Dynamic>=[];public var closes=0;public function new(){}
}
class Lua {
 public static inline var LUA_OK=0;public static inline var LUA_ERRRUN=2;public static inline var LUA_ERRMEM=4;public static inline var LUA_ERRERR=5;
 public static function tostring(s:LuaState,index:Int):String {
  var value=index<0 ? s.stack[s.stack.length+index] : s.stack[index-1];
  return value is String ? value : null;
 }
 public static function pop(s:LuaState,n:Int):Void for(i in 0...n)s.stack.pop();
 public static function close(s:LuaState):Void {s.closes++;s.stack=[];}
}
class LuaL {
 public static var status=0;public static var error:Dynamic='controlled load failure';
 public static var throws=false;public static var calls:Array<String>=[];
 static function load(s:LuaState,kind:String):Int {
  calls.push(kind);if(throws)throw 'loader exception';if(status!=0)s.stack.push(error);return status;
 }
 public static function dofile(s:LuaState,file:String):Int return load(s,'file');
 public static function dostring(s:LuaState,code:String):Int return load(s,'string');
}
abstract FlxColor(Int) from Int to Int {public static inline var WHITE:Int=0xffffff;public static inline var RED:Int=0xff0000;}
class PlayState {
 public static var instance:PlayState;public var messages:Array<String>=[];public function new(){}
 public function addTextToDebug(message:String,color:FlxColor):Void messages.push(message);
}
class FlxG {public static var log={warn:function(s:String):Void backend.Startup.mark(s)};}
class TraceDisplay {public static function addLuaTrace(s:String,c:Dynamic,d:Bool):Void backend.Startup.mark(s);}
class Loader {
 public static var lua_Errors=0;public static var scriptsByState:Map<Loader,Dynamic>=[];public var lua:LuaState=new LuaState();public var scriptName:String;public var closed=false;
 public function new(source:String){scriptName=source;}
 public static function getBool(name:String):Bool return false;
 /*PRODUCTION*/
}
@:access(Loader)
class LuaInitializationTests {
 static var count=0;static function check(ok:Bool,message:String):Void {if(!ok)throw message;count++;}
 static function main():Void {
  var file=Sys.args()[0];PlayState.instance=new PlayState();
  LuaL.status=3;var script=new Loader(file),state=script.lua;
  check(!script.loadScriptSource(),'syntax error rejects script');
  check(script.lua==null && script.closed && state.closes==1,'syntax failure closes its state once');
  check(PlayState.instance.messages[0].indexOf(file)>=0 && PlayState.instance.messages[0].indexOf('controlled load failure')>=0,'syntax error retains file and message');
  check(LuaL.calls[0]=='file','existing file uses file loader');
  script.stop();check(state.closes==1,'repeated cleanup is safe');
  LuaL.status=2;script=new Loader(file);state=script.lua;
  check(!script.loadScriptSource(),'runtime initialization error rejects script');
  check(state.closes==1 && PlayState.instance.messages[1].indexOf('controlled load failure')>=0,'runtime error uses top of stack, not status as index');
  LuaL.status=0;script=new Loader(file);state=script.lua;
  check(script.loadScriptSource(),'valid file loads');
  check(script.lua==state && !script.closed && state.closes==0,'successful state remains usable');
  check(script.scriptName==file,'valid file retains origin');script.stop();
  script=new Loader('function onCreate() end');
  check(script.loadScriptSource(),'inline Lua loads');
  check(script.scriptName=='unknown' && LuaL.calls[LuaL.calls.length-1]=='string','inline source uses string loader');script.stop();
  script=new Loader(file);state=script.lua;script.closed=true;
  check(!script.loadScriptSource() && state.closes==1 && script.lua==null,'close during initialization releases state');
  LuaL.throws=true;script=new Loader(file);state=script.lua;
  check(!script.loadScriptSource() && state.closes==1,'loader exception closes state');
  check(backend.Startup.messages.join('\n').indexOf('loader exception')>=0,'loader exception is logged');LuaL.throws=false;
  PlayState.instance=null;LuaL.status=2;LuaL.error={problem:'table error'};script=new Loader(file);
  check(!script.loadScriptSource(),'non-string Lua error is contained');
  check(backend.Startup.messages.join('\n').indexOf('Runtime Error')>=0,'error before game instance is logged safely');
  Sys.println('PASS: '+count+' production Lua initializer/cleanup checks (Lua API double)');
 }
}'''


if __name__ == '__main__':
    text = (ROOT/'source/psychlua/FunkinLua.hx').read_text()
    # Guard the real constructor wiring as well as the extracted loader.
    constructor = method(text, 'public function new(scriptName:', 'function loadScriptSource():Bool')
    assert 'if (!loadScriptSource())' in constructor, 'production constructor bypasses tested initializer'
    assert 'context.scriptList.remove(this)' in constructor, 'failed script stays in host list'
    assert 'loadSucceeded = true;' in constructor
    playstate = (ROOT/'source/states/PlayState.hx').read_text()
    named = method(playstate, 'public function startLuasNamed(', 'public function startHScriptsNamed(')
    assert 'return loaded.loadSucceeded;' in named, 'named script falsely reports success'
    assert '!backend.ScriptRuntimeProfile.allowLua()' in named
    def extract(name):
        start=text.index(name);brace=text.index('{',start);end=brace+1;level=1
        while level:
            if text[end]=='{':level+=1
            elif text[end]=='}':level-=1
            end+=1
        return text[start:end]
    production='\n'.join(extract(n) for n in ['function loadScriptSource():Bool','public function stop()','public static function luaTrace(','public function getErrorMessage('])
    with tempfile.TemporaryDirectory(prefix='psych-lua-init-') as temp:
        dest = Path(temp)
        (dest/'backend').mkdir()
        (dest/'backend/Startup.hx').write_text('package backend;class Startup {public static var messages:Array<String>=[];public static function mark(text:String):Void messages.push(text);}')
        (dest/'LuaInitializationTests.hx').write_text('import sys.FileSystem;\n'+HARNESS.replace('/*PRODUCTION*/',production))
        fixture=dest/'broken.lua';fixture.write_text('function broken(\n')
        subprocess.run(['haxe','-cp',str(dest),'--run','LuaInitializationTests',str(fixture)],check=True)
