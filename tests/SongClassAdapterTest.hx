import serein.scripting.SongClassAdapter;
import serein.scripting.VSliceScriptEvent;
import serein.scripting.VSliceEventBus;

/** Manual Haxe fixture. Run with the same vendored hscript and defines as Serein. */
class SongClassAdapterTest {
    static function check(ok:Bool, reason:String) {
        if (!ok) throw reason;
    }

    static function main() {
        var seen:Array<String> = [];
        var bindings:Map<String,Dynamic> = [];
        bindings.set('record',function(name:String) seen.push(name));
        var bus = new VSliceEventBus();
        var sample = '
            import funkin.play.song.Song;
            import funkin.modding.events.ScriptEvent;
            class Pulse extends Song {
                public var count:Int = 0;
                public function new() { super("pulse"); }
                override public function onCreate(e:ScriptEvent) { super.onCreate(e); record("ready"); }
                override public function onBeatHit(e:ScriptEvent) { count++; record("beat"+e.beat+"/"+count); }
                override public function onUpdate(e:ScriptEvent) { throw "test error"; }
                override public function onDestroy(e:ScriptEvent) { record("destroy"); }
            }';
        var script = SongClassAdapter.bind(bus,'pulse.hxc',sample,'pulse',bindings);
        bus.onError = function(_,_) {};
        bus.dispatch(new VSliceScriptEvent('CREATE'));
        for (i in 1...3) {
            bus.dispatch(new VSliceScriptEvent('UPDATE',false,{elapsed:0.1}));
            bus.dispatch(new VSliceScriptEvent('SONG_BEAT_HIT',false,{beat:i}));
        }
        check(bus.diagnostics.errors.length == 1 && bus.diagnostics.errors[0].file == 'pulse.hxc','report once per broken hook');
        check(!bus.listening('UPDATE') && bus.listening('SONG_BEAT_HIT'),'healthy hooks survive');
        bus.dispatch(new VSliceScriptEvent('DESTROY'));
        script.destroy();
        script.destroy();
        check(!bus.listening('SONG_BEAT_HIT'),'no handlers after release');
        check(seen.join(',') == 'ready,beat1/1,beat2/2,destroy','script lifecycle');
        for (bad in ['class Bad extends Unsupported { public var x:Int; }',
            'record("unsafe"); class Bad extends Song { public var x:Int; }',
            'import missing.API; class Bad extends Song { public var x:Int; }']) {
            var refused = false;
            try SongClassAdapter.bind(bus,'bad.hxc',bad,'pulse',bindings) catch (_:Dynamic) refused = true;
            check(refused && seen.length == 4,'reject unsupported code before dispatch');
        }
        bus.destroy();
        Sys.println('Song class adapter checks passed');
    }
}
