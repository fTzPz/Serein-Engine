#!/usr/bin/env python3
"""Run production generator/writer/loaders with real Vorbis files and filesystem IO.

ffmpeg makes a two-second 22050 Hz mono Vorbis fixture, then decodes its actual
PCM for generation. Only display, asset-provider and path-root dependencies of
Song are adapters. No writer, chart parser, audio resolver or filesystem is
stubbed. This is not a GPU, native audio decoder or device test.
"""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

from test_serein_runtime_regressions import STUBS
from test_song_audio import STUBS as AUDIO_STUBS

ROOT = Path(__file__).resolve().parents[1]


def main():
    haxe = os.environ.get('SEREIN_HAXE', 'haxe')
    ffmpeg = os.environ.get('SEREIN_FFMPEG', 'ffmpeg')
    with tempfile.TemporaryDirectory(prefix='serein-writer-') as temporary:
        directory = Path(temporary)
        fixture = directory / 'vocals.ogg'
        pcm = directory / 'vocals.pcm'
        subprocess.run([ffmpeg, '-hide_banner', '-loglevel', 'error', '-y', '-f', 'lavfi',
                        '-i', 'sine=frequency=440:duration=2:sample_rate=22050', '-ac', '1',
                        '-c:a', 'libvorbis', str(fixture)], check=True)
        subprocess.run([ffmpeg, '-hide_banner', '-loglevel', 'error', '-y', '-i', str(fixture),
                        '-f', 's16le', '-acodec', 'pcm_s16le', '-ar', '22050', '-ac', '1', str(pcm)], check=True)
        for name, content in STUBS.items():
            if name == 'backend/AssetFile.hx':
                continue
            if name == 'backend/Paths.hx':
                content = content.replace("public static var currentLevel:String='week';",
                                          "public static var currentLevel:String='week'; public static var testRoot:String='mods';")
                content = content.replace("return getSharedPath('data/'+p+'.json');", "return testRoot+'/data/'+p+'.json';")
                content = content.rsplit('}', 1)[0] + '''
 public static var currentTrackedSounds:Map<String,openfl.media.Sound>=[];
 public static var localTrackedAssets:Array<String>=[];
 public static function getModsRootDirectories():Array<String> return [testRoot+'/'];
 public static function getModsSearchRoots(?key:String):Array<String> return getModsRootDirectories();
 public static function getPrimaryModsRoot():String return testRoot+'/';
}'''
            if name == 'backend/AssetLoader.hx':
                content = content.rsplit('}', 1)[0] + '''
 public static function loadSound(path:String):openfl.media.Sound return new openfl.media.Sound(path);
}'''
            if name == 'backend/codename/CodenameCompat.hx':
                content = content.replace('public static var active:Bool=false;',
                    "public static var active:Bool=false;public static var difficulty:String='normal';public static var chart:Dynamic=null;public static var meta:Dynamic=null;")
            target = directory / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(content)
        for name in ['backend/codename/CodenameModAssets.hx', 'backend/codename/CodenamePaths.hx',
                     'openfl/media/Sound.hx', 'openfl/utils/Assets.hx']:
            target = directory / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(AUDIO_STUBS[name])
        for name in ['backend/Song.hx', 'backend/PSliceSongPaths.hx', 'backend/ChartNoteLane.hx',
                     'backend/SongTiming.hx', 'backend/ChartCameraFocus.hx', 'backend/AssetFile.hx',
                     'backend/audio/SongAudioFiles.hx', 'backend/SongAudio.hx',
                     'backend/SongAudioResolver.hx', 'backend/codename/CodenameData.hx']:
            target = directory / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / 'source' / name, target)
        shutil.copy2(ROOT / 'tests/GeneratedSongWriterTest.hx', directory)
        subprocess.run([haxe, '-cp', str(ROOT / 'shared'), '-cp', str(directory),
                        '-D', 'MODS_ALLOWED', '--run', 'GeneratedSongWriterTest', str(fixture), str(pcm)],
                       cwd=directory, check=True)


if __name__ == '__main__':
    main()
