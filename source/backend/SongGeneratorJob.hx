package backend;

import haxe.io.Bytes;
import lime.media.AudioBuffer;
import serein.chart.AudioAnalysis;
import serein.chart.ChartGenerator;
import serein.chart.OggVorbisInfo;
import sys.thread.Mutex;
import sys.thread.Thread;

typedef GeneratorJobState = {
    var progress:Float;
    var message:String;
    var done:Bool;
    var error:String;
    var result:GeneratorResult;
}

/** Only data/decoding runs on the worker. All Flixel/UI work stays on the main thread. */
class SongGeneratorJob {
    var mutex:Mutex = new Mutex();
    var stopped:Bool = false;
    var state:GeneratorJobState = {progress:0,message:'Preparing audio...',done:false,error:null,result:null};

    public function new(config:GeneratorConfig, paths:Map<String,String>) {
        Thread.create(function() {
            var buffer:AudioBuffer = null;
            var tempoMessage:String = null;
            try {
                ChartGenerator.validate(config);
                var keys=['inst'];
                for(role in ['shared','player','opponent','gf'])if(paths.exists(role))keys.push(role);
                var tracks:Array<GeneratorTrack>=[];
                var duration=0.0;
                for(index in 0...keys.length) {
                    if(cancelled())throw 'Generation cancelled.';
                    var role=keys[index];
                    publish(index/keys.length*0.9,'Decoding '+role+'...');
                    var bytes=readBytes(paths.get(role));
                    OggVorbisInfo.inspect(bytes);
                    buffer=AudioBuffer.fromBytes(bytes);
                    bytes=null;
                    var pcm = backend.audio.SongPcm.bytes(buffer);
                    if(pcm==null || pcm.length==0)throw 'Could not decode '+role+' as Ogg Vorbis.';
                    if(buffer.sampleRate<=0 || buffer.channels<=0 || buffer.bitsPerSample<=0)throw 'The decoder returned invalid audio metadata.';
                    if(role=='inst')duration=pcm.length*8000.0/(buffer.bitsPerSample*buffer.channels*buffer.sampleRate);
                    if(role!='inst' || config.autoBpm==true) {
                        var features=AudioAnalysis.fromPcm(pcm,buffer.sampleRate,buffer.channels,buffer.bitsPerSample,
                            cancelled,function(p)publish((index+p)/keys.length*0.9,'Analyzing '+role+'...'));
                        if(role=='inst') {
                            var report = ChartGenerator.tempoReport(features,config.bpm);
                            config.bpm = report.bpm;
                            tempoMessage = report.detected ? 'Estimated '+report.bpm+' BPM. Check the grid.'
                                : 'No stable tempo. Kept '+report.bpm+' BPM.';
                        }
                        else tracks.push({role:role,features:features});
                    }
                    pcm=null;buffer.dispose();buffer=null;
                    #if cpp
                    cpp.vm.Gc.run(false);
                    #end
                }
                publish(0.94,'Placing notes on the beat grid...');
                var result=ChartGenerator.generate(config,tracks,duration,cancelled);
                if(tempoMessage!=null) result.warnings.unshift(tempoMessage);
                mutex.acquire();
                if(stopped)state={progress:0,message:'Cancelled.',done:true,error:'Generation cancelled.',result:null};
                else state={progress:1,message:'Chart generated.',done:true,error:null,result:result};
                mutex.release();
            } catch(e:Dynamic) {
                if (buffer != null) try buffer.dispose() catch (_:Dynamic) {}
                mutex.acquire();state={progress:0,message:'Generation stopped.',done:true,error:Std.string(e),result:null};mutex.release();
            }
        });
    }
    public static function readBytes(path:String):Bytes {
        if(path==null || path.length==0)throw 'Missing audio file.';
        if(sys.FileSystem.exists(path)) {
            if(sys.FileSystem.isDirectory(path))throw 'Choose an audio file, not a folder.';
            if(sys.FileSystem.stat(path).size>64*1024*1024)throw 'Each compressed OGG file must be at most 64 MiB.';
            return sys.io.File.getBytes(path);
        }
        var bytes=lime.utils.Assets.getBytes(path);
        if(bytes==null)throw 'Audio file is unavailable: '+path;
        if(bytes.length>64*1024*1024)throw 'Each compressed OGG file must be at most 64 MiB.';
        return bytes;
    }
    public function cancel():Void {mutex.acquire();stopped=true;mutex.release();}
    function cancelled():Bool {mutex.acquire();var value=stopped;mutex.release();return value;}
    function publish(progress:Float,message:String):Void {mutex.acquire();state.progress=progress;state.message=message;mutex.release();}
    public function snapshot():GeneratorJobState {
        mutex.acquire();var value:GeneratorJobState={progress:state.progress,message:state.message,done:state.done,error:state.error,result:state.result};mutex.release();return value;
    }
}
