#!/usr/bin/env python3
"""Exercise generator timing using the actual gameplay offset assignment.

Audio analysis/generation runs unchanged on synthetic PCM. The isolated clock
adapter executes the real assignment from PlayState's playback-rate setter;
it does not reproduce its formula. This catches accidental rate scaling of
authored offsets without requiring a window or an audio device.
"""
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    source = (ROOT / 'source/states/PlayState.hx').read_text()
    setter = source.split('function set_playbackRate(value:Float):Float', 1)[1].split('return playbackRate;', 1)[0]
    assignments = re.findall(r'Conductor\.offset\s*=\s*[^;]+;', setter)
    if len(assignments) != 1:
        raise RuntimeError('Expected the gameplay playback-rate setter to assign one audio offset')
    with tempfile.TemporaryDirectory(prefix='serein-generator-timing-') as temporary:
        folder = Path(temporary)
        adapter = '''class RuntimeOffset {
 public static function fromPlaybackRate(song:Dynamic,value:Float):Float {
  PlayState.SONG=song;
  %s
  return Conductor.offset;
 }
}
private class PlayState {public static var SONG:Dynamic;}
private class Conductor {public static var offset:Float=0;}
''' % assignments[0]
        (folder / 'RuntimeOffset.hx').write_text(adapter)
        subprocess.run([os.environ.get('SEREIN_HAXE', 'haxe'),
                        '-cp', str(ROOT / 'shared'), '-cp', str(ROOT / 'tests'), '-cp', str(folder),
                        '-D', 'serein_runtime_offset', '--run', 'ChartGeneratorTest'],
                       cwd=folder, check=True, timeout=90)


if __name__ == '__main__':
    main()
