#!/usr/bin/env python3
"""Production song resolver/import + transport lifecycle with filesystem fixtures.

Sound decoding and hardware playback are deliberately not simulated: a recording
FlxSound double checks seek/pause/resume/pitch/length operations, while resolver
and binary import run unchanged against real files and a packaged-asset registry.
"""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRODUCTION = ['backend/SongAudioResolver.hx', 'backend/SongAudio.hx',
              'backend/SongAudioPlayback.hx', 'backend/AssetFile.hx',
              'backend/codename/CodenameData.hx']
STUBS = {
'backend/Paths.hx': r'''package backend;
class Paths {
 public static function getModsSearchRoots(?key:String):Array<String> return roots;
 public static var currentTrackedSounds:Map<String,openfl.media.Sound>=[];
 public static var localTrackedAssets:Array<String>=[];
 public static var roots:Array<String>=['mods/'];
 public static function formatToSongPath(value:String):String return StringTools.replace(value.toLowerCase(),' ','-');
 public static function getModsRootDirectories():Array<String> return roots;
 public static function getPrimaryModsRoot():String return roots[0];
}''',
'backend/Mods.hx': '''package backend;class Mods {
 public static var currentModDirectory:String='';public static var globals:Array<String>=[];
 public static function getGlobalMods():Array<String> return globals;
}''',
'backend/AssetLoader.hx': '''package backend;class AssetLoader {
 public static var loads:Array<String>=[];
 public static function loadSound(path:String):openfl.media.Sound {loads.push(path);return new openfl.media.Sound(path);}
}''',
'backend/ClientPrefs.hx': '''package backend;class ClientPrefs {public static var data={codenameStreamedMusic:false,codenameStreamedVocals:false};}''',
'backend/codename/CodenameCompat.hx': '''package backend.codename;class CodenameCompat {
 public static var active:Bool=false;public static var difficulty:String='normal';
 public static var chart:Dynamic=null;public static var meta:Dynamic=null;
}''',
'backend/codename/CodenameModAssets.hx': '''package backend.codename;class CodenameModAssets {public static var roots:Array<String>=[];}''',
'backend/codename/CodenamePaths.hx': '''package backend.codename;class CodenamePaths {} class CodenameAssets {public static var streamed:Array<String>=[];public static function getMusic(path:String):openfl.media.Sound {streamed.push(path);return new openfl.media.Sound(path);}}''',
'openfl/media/Sound.hx': '''package openfl.media;class Sound {public var path:String;public function new(path:String){this.path=path;}}''',
'openfl/utils/Assets.hx': '''package openfl.utils;class Assets {
 public static var registry:Map<String,haxe.io.Bytes>=[];
 public static function list():Array<String> return [for(key in registry.keys())key];
 public static function getBytes(path:String):haxe.io.Bytes return registry.get(path);
}
''',
'flixel/sound/FlxSound.hx': '''package flixel.sound;class FlxSound {
 public var length:Float;public var time:Float=0;public var pitch:Float=1;public var volume:Float=1;
 public var playing:Bool=false;public var looped:Bool=true;public var pauses:Int=0;public var stops:Int=0;public var plays:Int=0;
 public function new(length:Float=0){this.length=length;}
 public function pause():FlxSound {pauses++;playing=false;return this;}
 public function stop():FlxSound {stops++;playing=false;time=0;return this;}
 public function play(restart:Bool=false,start:Float=0):FlxSound {plays++;playing=true;time=start;return this;}
}'''
}
HARNESS = r'''import backend.SongAudio as Audio;
import backend.SongAudioResolver as Resolver;
import backend.SongAudioPlayback as Playback;
import backend.Mods;
import backend.Paths;
import backend.codename.CodenameCompat as Context;
import backend.codename.CodenameModAssets as CneAssets;
import openfl.utils.Assets;
import haxe.io.Bytes;
import sys.FileSystem;
import sys.io.File;
import flixel.sound.FlxSound;
using StringTools;
class SongAudioTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {checks++;if(!ok)throw message;}
 static function file(path:String,?bytes:Bytes):Void {FileSystem.createDirectory(haxe.io.Path.directory(path));File.saveBytes(path,bytes==null?Bytes.ofString('OggS fixture'):bytes);}
 static function rejects(call:Void->Void,message:String):Void {var failed=false;try call() catch(error:Dynamic)failed=true;check(failed,message);}
 static function main():Void {
  var source:Dynamic = haxe.Json.parse('{"events":[{"time":240,"name":"A","params":[1]}]}');
  var overlay:Dynamic = haxe.Json.parse('{"events":[{"time":240,"name":"A","params":[1]},{"time":240,"name":"B","params":[false]},{"time":240,"name":"A","params":[1]}]}');
  backend.codename.CodenameData.combineEvents(source,overlay);
  backend.codename.CodenameData.combineEvents(source,overlay);
  check(source.events.length==3 && source.events[0].name=='A' && source.events[1].name=='B' && source.events[2].name=='A',
   'Codename simultaneous commands remain stable and overlay merges are idempotent');
  var old:Dynamic = haxe.Json.parse('{"notes":[],"events":[[0,[["First",0,false]],[["Second","arg",3.5]]]]}');
  var converted:Dynamic = backend.codename.CodenameData.legacyChart(old,{bpm:120},'test');
  check(converted.events.length==2 && converted.events[1].params[1]==3.5,'Codename legacy input keeps every block and parameter type');
  file('mods/song/hello-world/Inst.ogg');file('mods/song/hello-world/Vocals.ogg');
  var a=Audio.resolve('Hello World');
  check(a.ready && a.mode=='mixed','singular mods/song plus slug resolves');
  check(a.instrumental=='mods/song/hello-world/Inst.ogg' && a.mixed=='mods/song/hello-world/Vocals.ogg','mixed paths stay in one directory');
  check(a.vocalPaths().length==1 && a.vocalPaths()[0]==a.mixed,'mixed exposes one playable track');
  check(a.player==null && a.girlfriend==null && a.opponent==null,'mixed never becomes role stems');
  file('mods/song/hello-world/bf vocals.OGG');file('mods/song/hello-world/GF_Vocals.ogg');file('mods/song/hello-world/Opponent Vocals.ogg');
  a=Audio.resolve('Hello World');
  check(a.mode=='split' && a.player.endsWith('bf vocals.OGG'),'auto chooses explicit split names including case');
  check(a.girlfriend.endsWith('GF_Vocals.ogg') && a.opponent.endsWith('Opponent Vocals.ogg'),'GF and opponent remain distinct');
  check(!a.vocalPaths().contains(a.mixed) && a.vocalPaths().length==3,'mixed never participates in a split layout');
  check(a.warnings.length>0,'both layouts are disclosed');
  var mixed=Audio.resolve('Hello World',{mode:'MIXED'});
  check(mixed.mode=='mixed' && mixed.vocalPaths().length==1,'explicit mixed wins even with split files');
  var split=Audio.resolve('Hello World',{mode:'split'});
  check(split.mode=='split' && !split.vocalPaths().contains(split.mixed),'explicit split excludes mixed');
  check(Resolver.resolve('Hello World','gf')==a.girlfriend,'tool facade resolves GF from the canonical namespace');
  check(Resolver.resolve('Hello World','shared')==a.mixed,'tool facade exposes the mixed file for an explicit layout choice');
  check(Resolver.resolve('Hello World','player','../escape')==null,'tool suffix cannot escape a song directory');
  var preview=Resolver.vocals('Hello World',null,null,null,true,'mixed');
  check(preview[0]==a.mixed && preview[1]==null && preview[2]==null,'preview respects explicit mixed mode even when split stems exist');
  preview=Resolver.vocals('Hello World');
  check(preview[0]==a.player && preview[1]==a.opponent && preview[2]==a.girlfriend,'preview uses one coherent split selection');
  check(Audio.modeOf({audioMode:' SPLIT '})=='split' && Audio.modeOf({})=='auto','chart mode normalization');

  for (alias in ['Voices-Player','Vocals-BF','BF Vocals','BF Voices','Voices-Boyfriend','Boyfriend Vocals','BF','Player']) {
   var folder='fixtures/player-'+checks;file(folder+'/Inst.ogg');file(folder+'/'+alias+'.ogg');
   check(Audio.resolve('alias',{directory:folder}).player!=null,'BF alias '+alias);
  }
  for (alias in ['Voices-Opponent','Vocals-Dad','Opponent Vocals','Opponent Voices','Dad Vocals','Opponent']) {
   var folder='fixtures/opponent-'+checks;file(folder+'/Inst.ogg');file(folder+'/'+alias+'.ogg');
   check(Audio.resolve('alias',{directory:folder}).opponent!=null,'opponent alias '+alias);
  }
  for (alias in ['Voices-Girlfriend','Vocals-GF','GF Vocals','GF Voices','Girlfriend Vocals','GF']) {
   var folder='fixtures/gf-'+checks;file(folder+'/Inst.ogg');file(folder+'/'+alias+'.ogg');
   var selected=Audio.resolve('alias',{directory:folder});
   check(selected.girlfriend!=null && selected.opponent==null,'GF alias never fills opponent '+alias);
  }
  Mods.currentModDirectory='CasePack';
  file('mods/CasePack/SONG/Case Tune/iNsT.OGG');file('mods/CasePack/SONG/Case Tune/VoCaLs.OGG');
  check(Audio.resolve('case tune').ready,'case-insensitive folder lookup supports Windows mod spelling');
  Mods.currentModDirectory='';
  file('mods/songs/standard/Inst.ogg');file('mods/songs/standard/Voices.ogg');
  check(Audio.resolve('standard').mixed.endsWith('Voices.ogg'),'standard plural FNF layout stays supported');
  file('mods/songs/native/song/Inst.ogg');file('mods/songs/native/song/Voices-Player.ogg');
  check(Audio.resolve('native').player!=null,'nested native song layout');
  file('fixtures/difficulty/Inst.ogg');file('fixtures/difficulty/Inst-hard.ogg');file('fixtures/difficulty/Voices-custom-hard.ogg');
  a=Audio.resolve('any',{directory:'fixtures/difficulty',difficulty:'hard',player:'custom'});
  check(a.instrumental.endsWith('Inst-hard.ogg') && a.player.endsWith('Voices-custom-hard.ogg'),'difficulty and character hints stay in the bundle');
  file('fixtures/duplicate/Inst.ogg');file('fixtures/duplicate/Voices-duet.ogg');
  a=Audio.resolve('any',{directory:'fixtures/duplicate',player:'duet',opponent:'duet',girlfriend:'duet'});
  check(a.player!=null && a.opponent==null && a.girlfriend==null,'same file is never assigned to multiple channels');
  file('fixtures/generic/Inst.ogg');file('fixtures/generic/Voices.ogg');
  a=Audio.resolve('any',{directory:'fixtures/generic',player:'Voices',opponent:'Vocals'});
  check(a.mode=='mixed' && a.player==null && a.opponent==null,'generic hints cannot duplicate mixed onto roles');
  file('fixtures/ambiguous/INST.ogg');file('fixtures/ambiguous/iNsT.ogg');
  check(!Audio.resolve('any',{directory:'fixtures/ambiguous'}).ready,'ambiguous case does not depend on listing order');
  file('fixtures/ambiguous/Inst.ogg');
  check(Audio.resolve('any',{directory:'fixtures/ambiguous'}).instrumental.endsWith('/Inst.ogg'),'exact filename wins over case aliases');
  file('fixtures/only-vocals/Vocals.ogg');
  a=Audio.resolve('any',{directory:'fixtures/only-vocals'});
  check(!a.ready && a.warnings.length>0,'instrumental is mandatory');
  a=Audio.resolve('standard',{mode:'split'});
  check(a.mode=='split' && a.player==null && a.warnings.length>0,'explicit split never falls back to playing mixed');

  file('assets/songs/isolation/Inst.ogg');file('assets/songs/isolation/Voices.ogg');
  file('mods/Selected/song/isolation/Inst.ogg');
  Mods.currentModDirectory='Selected';
  a=Audio.resolve('isolation');
  check(a.namespace=='mod:mods/Selected' && a.mixed==null,'mod instrumental does not borrow builtin vocals');
  file('mods/Selected/song/incomplete/Vocals.ogg');file('assets/songs/incomplete/Inst.ogg');
  check(!Audio.resolve('incomplete').ready,'incomplete selected mod cannot borrow builtin instrumental');
  file('mods/Global/song/incomplete/Inst.ogg');Mods.globals=['Global'];
  check(!Audio.resolve('incomplete').ready,'incomplete current mod cannot borrow a global mod instrumental');
  a=Audio.resolve('isolation',{modsAllowed:false});
  check(a.namespace=='builtin' && a.mixed!=null,'modsAllowed=false deliberately chooses bundled audio');
  file('mods/Global/song/global-only/Inst.ogg');
  check(Audio.resolve('global-only').namespace=='mod:mods/Global','absent current song can use complete global song');
  file('external/song/public-only/Inst.ogg');Paths.roots=['mods/','external/'];
  check(Audio.resolve('public-only').ready,'secondary Android-style writable root is searched');
  Paths.roots=['mods/'];Mods.currentModDirectory='';Mods.globals=[];

  Assets.registry.set('assets/songs/packaged/Inst.ogg',Bytes.ofString('OggS embedded'));
  Assets.registry.set('assets/songs/packaged/Vocals.ogg',Bytes.ofString('OggS voice'));
  a=Audio.resolve('packaged');
  check(a.ready && a.namespace=='builtin' && a.mixed!=null,'packaged asset IDs resolve without physical files');
  check(Audio.readBytes(a.instrumental).toString()=='OggS embedded','packaged bytes remain available to generator');
  Assets.registry.set('assets/Songs/Uppercase/INST.OGG',Bytes.ofString('OggS embedded uppercase'));
  Assets.registry.set('assets/Songs/Uppercase/VoCaLs.OGG',Bytes.ofString('OggS voice uppercase'));
  var uppercase=Audio.resolve('uppercase');
  check(uppercase.ready && uppercase.mixed=='assets/Songs/Uppercase/VoCaLs.OGG','packaged directory case uses the registered asset ID');
  rejects(()->Audio.readBytes('missing.ogg'),'missing binary reports a readable error');

  Context.active=true;Context.difficulty='hard';Context.chart={strumLines:[{type:0,vocalsSuffix:'dad'},{type:1,vocalsSuffix:'bf'},{type:2,vocalsSuffix:'chorus'}]};
  Context.meta={instSuffix:'mix'};CneAssets.roots=['codename_mods/Pack'];
  file('codename_mods/Pack/songs/Native Song/song/Inst-mix-hard.ogg');
  file('codename_mods/Pack/songs/Native Song/song/Voices-dad-hard.ogg');
  file('codename_mods/Pack/songs/Native Song/song/Voices-bf-hard.ogg');
  file('codename_mods/Pack/songs/Native Song/song/Voices-chorus-hard.ogg');
  a=Audio.resolve('Native Song');
  check(a.ready && a.mode=='split','Codename selected pack and metadata resolve');
  check(a.opponent.endsWith('Voices-dad-hard.ogg') && a.girlfriend.endsWith('Voices-chorus-hard.ogg'),'native GF line suffix is independent of opponent');
  backend.ClientPrefs.data.codenameStreamedMusic=true;
  backend.ClientPrefs.data.codenameStreamedVocals=true;
  Audio.load(a.instrumental,'inst');Audio.load(a.girlfriend);
  check(backend.codename.CodenamePaths.CodenameAssets.streamed.contains(a.instrumental)
    && backend.codename.CodenamePaths.CodenameAssets.streamed.contains(a.girlfriend),'selected native audio preserves music and vocal streaming preferences');
  backend.ClientPrefs.data.codenameStreamedMusic=false;backend.ClientPrefs.data.codenameStreamedVocals=false;
  check(!Audio.resolve('standard').ready,'active Codename namespace cannot fall through into Psych song');
  var settings:backend.SongAudioResolver.SongAudioOptions={mode:'mixed'};Audio.resolve('Native Song',settings);
  check(settings.difficulty==null && settings.instrumental==null,'metadata does not mutate caller preferences');
  Context.active=false;

  var binary=Bytes.alloc(12);binary.blit(0,Bytes.ofString('OggS'),0,4);binary.set(4,255);binary.set(5,0);binary.set(6,128);
  for (role in ['inst','mixed','player','opponent','girlfriend']) {
   var path=Audio.importBytes('Imported Song',role,binary,'Created');
   check(path=='mods/Created/song/imported-song/'+Audio.fileName(role),'canonical destination '+role);
   check(Audio.readBytes(path).compare(binary)==0,'binary import preserves non-UTF8 bytes '+role);
  }
  Mods.currentModDirectory='Created';a=Audio.resolve('Imported Song',{mode:'split'});
  check(a.ready && a.girlfriend!=null && a.opponent!=a.girlfriend,'imported project resolves through ordinary runtime path');
  var cached=Audio.load(a.instrumental);check(Audio.load(a.instrumental)==cached,'resolved resource cache preserves identity');
  check(Paths.localTrackedAssets.filter(path->path==a.instrumental).length==1,'cache tracking deduplicates paths');
  binary.set(7,17);Audio.importBytes('Imported Song','inst',binary,'Created');
  check(!Paths.currentTrackedSounds.exists(a.instrumental) && Audio.readBytes(a.instrumental).get(7)==17,'replacement publishes complete bytes and invalidates old cache');
  check(!FileSystem.exists(a.instrumental+'.importing') && !FileSystem.exists(a.instrumental+'.previous-import'),'successful replacement leaves no transaction files');
  rejects(()->Audio.importBytes('Nope','inst',Bytes.ofString('not ogg'),'Created'),'invalid container is rejected');
  rejects(()->Audio.importBytes('../escape','inst',binary,'Created'),'song traversal is rejected');
  rejects(()->Audio.importBytes('safe','inst',binary,'../Other'),'mod traversal is rejected');
  rejects(()->Audio.importBytes('safe','unknown',binary,'Created'),'unknown role is rejected');
  for (bad in ['../song','/absolute','C:/file','a//b','a/./b']) rejects(()->Audio.resolve(bad),'unsafe song '+bad);
  check(Audio.load(null)==null,'optional missing stem remains absent');

  var bf=new FlxSound(1000),opp=new FlxSound(400),gf=new FlxSound(2000),empty=new FlxSound(0);
  var tracks=[bf,opp,gf,null,bf,empty];
  check(Playback.unique(tracks).length==4,'transport ignores null and duplicate handles');
  Playback.sync(tracks,700,true,1.25);
  check(bf.playing && bf.time==700 && gf.playing && gf.time==700,'BF and GF follow the same instrumental time');
  check(!opp.playing && opp.time==400 && !empty.playing,'short/empty stems do not restart or loop');
  check(gf.pitch==1.25 && bf.pitch==1.25 && !gf.looped,'pitch applies to GF and independent loop is disabled');
  check(bf.plays==1 && bf.pauses==1,'duplicate input is operated once');
  check(!Playback.needsSync(tracks,700),'already synchronized stems stay untouched');
  gf.time=620;check(Playback.needsSync(tracks,700),'GF drift participates in resync');
  Playback.sync(tracks,700,false,0.75);
  check(!gf.playing && gf.time==700 && gf.pitch==0.75,'paused seek updates GF clock and rate');
  Playback.sync(tracks,100,true,1);
  check(opp.playing && opp.time==100,'rewinding re-enables an ended shorter stem');
  Playback.pause(tracks);check(!bf.playing && !opp.playing && !gf.playing,'pause includes all roles');
  Playback.sync(tracks,-50,true,1);check(!bf.playing && !gf.playing && gf.time==0,'negative countdown stays paused at zero');
  Playback.sync(tracks,3000,true,1);check(!gf.playing && gf.time==2000,'seek beyond song end respects each own length');
  Playback.setVolume(tracks,0.3);check(gf.volume==0.3 && opp.volume==0.3,'volume lifecycle includes GF');
  Playback.setPitch(tracks,Math.NaN);check(gf.pitch==1,'invalid rate has finite fallback');
  Playback.stop(tracks);check(gf.stops==1 && bf.stops==1 && gf.time==0,'stop covers all roles exactly once');
  var delayed=new backend.SongAudioPlayback.VocalTrack(0,120.5);
  var early=new backend.SongAudioPlayback.VocalTrack(1,-25);
  delayed.length=1000;early.length=1000;
  var aligned:Array<FlxSound>=[delayed,early];
  Playback.sync(aligned,0,true,1.25);
  check(!delayed.playing && delayed.time==0 && early.time==25 && early.playing,'independent signed offsets');
  check(!Playback.needsSync(aligned,0),'delayed voice waits for its start');
  early.time=145.5; Playback.correctDrift(aligned,120.5,1.25);
  check(delayed.playing && delayed.plays==1 && early.plays==1 && early.time==145.5,'launch only delayed track');
  Playback.sync(aligned,1000,true);
  check(delayed.time==879.5 && delayed.playing && !early.playing && early.time==1000,'end per voice');
  Playback.sync(aligned,200,false);
  check(!early.playing && !delayed.playing && early.time==225 && delayed.time==79.5,'paused seek keeps voice offsets');
  delayed.setDelay(Math.NaN);
  check(delayed.delayMs==0,'non-finite delay is neutral');
  split.extraPlayer=['harmony']; split.extraOpponent=['echo'];
  split.applyOffsets({sereinVocalOffsets:{player:120.5,opponent:-25}});
  check(split.offsetForRole(split.vocalRole(3))==120.5 && split.offsetForRole(split.vocalRole(4))== -25 && split.offsetForRole(2)==0,'additional voices preserve ownership');
  split.applyOffsets({sereinVocalOffsets:{player:Math.NaN,opponent:'bad'}});
  check(split.playerOffset==0 && split.opponentOffset==0,'invalid delays reset previous song');
  Sys.println('PASS: '+checks+' production resolver/import/transport checks (recording sound adapter; no device playback claim).');
 }
}'''

def main():
    with tempfile.TemporaryDirectory(prefix='serein-song-audio-') as temporary:
        dest = Path(temporary)
        for relative in PRODUCTION:
            path = dest/relative
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT/'source'/relative, path)
        for relative, text in STUBS.items():
            path = dest/relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text)
        (dest/'SongAudioTests.hx').write_text(HARNESS)
        subprocess.run([os.environ.get('SEREIN_HAXE','haxe'),'-cp',str(dest),'-cp',str(ROOT/'shared'),'-D','MODS_ALLOWED','-D','FLX_PITCH','--run','SongAudioTests'],cwd=dest,check=True,timeout=90)
    with tempfile.TemporaryDirectory(prefix='serein-audio-files-') as temporary:
        dest = Path(temporary)
        for relative in ('backend/AssetFile.hx', 'backend/audio/SongAudioFiles.hx'):
            path = dest/relative
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT/'source'/relative, path)
        shutil.copy2(ROOT/'tests/audio/SongAudioFilesTests.hx', dest)
        subprocess.run([os.environ.get('SEREIN_HAXE','haxe'),'-cp',str(dest),'--run','SongAudioFilesTests'],cwd=dest,check=True,timeout=90)

if __name__ == '__main__':
    main()
