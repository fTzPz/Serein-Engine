"""Check production chart resync in both directions, including non-unit rates."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='serein-song-clock-') as temporary:
    path = Path(temporary)
    (path/'ClockTests.hx').write_text('''import serein.timing.SongClock;
class ClockTests {
 static function main() {
  var count=0;
  for(rate in [0.5,1.0,1.5,2.0]) {
   if(SongClock.correctDiscontinuity(10000,2000,rate)!=2000)throw "chart ahead must rewind to audio";count++;
   if(SongClock.correctDiscontinuity(2000,10000,rate)!=10000)throw "chart behind must follow audio";count++;
   if(SongClock.correctDiscontinuity(2000,2001.25,rate)!=2000)throw "small jitter must preserve smooth clock";count++;
  }
  if(SongClock.correctDiscontinuity(2000,Math.NaN,1)!=2000)throw "bad audio must not corrupt chart";count++;
  if(SongClock.correctDiscontinuity(Math.NaN,2000.5,1)!=2000.5)throw "restore a bad chart from valid audio";count++;
  Sys.println("PASS: "+count+" production audio discontinuity checks");
 }
}''')
    subprocess.run(['haxe','-cp',str(ROOT/'shared'),'-cp',str(path),'--run','ClockTests'],check=True)
