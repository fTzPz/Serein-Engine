package serein.chart;

import haxe.io.Bytes;
import haxe.io.Path;
import haxe.Json;
import sys.FileSystem;
import sys.io.File;
import sys.thread.Mutex;
import serein.chart.ChartGenerator.GeneratorResult;

typedef SavedGeneratedSong = { var name:String; var chartPath:String; var audioPath:String; var weekPath:String; var difficulty:String; }

/** Creates a uniquely named song, serializing saves within this application.
 * Destination checks also preserve files appearing during source reads. The
 * standard sys API cannot lock out unrelated external filesystem writers. */
class GeneratedSongWriter {
    static var saveMutex=new Mutex();
    public static function save(root:String,result:GeneratorResult,paths:Map<String,String>,readBytes:String->Bytes):SavedGeneratedSong {
        saveMutex.acquire();
        var saved:SavedGeneratedSong;
        try saved=saveUnlocked(root,result,paths,readBytes)
        catch(error:Dynamic) {saveMutex.release();throw error;}
        saveMutex.release();
        return saved;
    }
    static function validNumber(value:Dynamic):Bool {
        return (Std.isOfType(value,Int)||Std.isOfType(value,Float)) && Math.isFinite(cast value) && !Math.isNaN(cast value);
    }
    static function validateResult(result:GeneratorResult):Void {
        if(result==null || result.noteCount<=0)throw 'Generate a non-empty chart before saving.';
        var song:Dynamic=result.song;
        if(song==null || !Std.isOfType(song.song,String) || StringTools.trim(song.song)=='')throw 'The generated chart has no song name.';
        if(song.format!='psych_v1' || !Std.isOfType(song.notes,Array) || !Std.isOfType(song.events,Array)
            || result.counts==null || result.warnings==null || !validNumber(result.durationMs) || result.durationMs<=0)
            throw 'The generated chart is incomplete.';
        if(!validNumber(song.bpm)||song.bpm<30||song.bpm>400 || !validNumber(song.speed)||song.speed<0.25||song.speed>5
            || !validNumber(song.offset)||Math.abs(song.offset)>5000)
            throw 'The generated chart has invalid timing settings.';
        for(field in ['player1','player2','gfVersion','stage']) {
            var value=Reflect.field(song,field);
            if(!Std.isOfType(value,String)||StringTools.trim(value)=='')throw 'The generated chart is missing '+field+'.';
        }
        var actualCount=0;
        for(section in (cast song.notes:Array<Dynamic>)) {
            if(section==null || !Std.isOfType(section.sectionNotes,Array) || !validNumber(section.sectionBeats)
                || section.sectionBeats<=0 || !Std.isOfType(section.mustHitSection,Bool))
                throw 'The generated chart has an invalid section.';
            for(value in (cast section.sectionNotes:Array<Dynamic>)) {
                if(!Std.isOfType(value,Array))throw 'The generated chart has an invalid note.';
                var note:Array<Dynamic>=cast value;
                if(note.length<4 || !validNumber(note[0]) || note[0]<0 || !validNumber(note[1])
                    || note[1]<0 || note[1]>=12 || Math.floor(note[1])!=note[1] || !validNumber(note[2])
                    || note[2]<0 || note[0]+note[2]>result.durationMs+song.offset+0.002 || !Std.isOfType(note[3],String))
                    throw 'The generated chart has invalid note timing or columns.';
                actualCount++;
            }
        }
        if(actualCount!=result.noteCount)throw 'The generated chart note count does not match its contents.';
    }
    static function writeNew(path:String,bytes:Bytes,created:Array<String>):Void {
        // Do not claim ownership of an existing file: rollback must preserve it.
        if(FileSystem.exists(path))throw 'A file appeared at the output path. Save again with a new song name: '+path;
        created.push(path);
        File.saveBytes(path,bytes);
    }
    static function saveUnlocked(root:String,result:GeneratorResult,paths:Map<String,String>,readBytes:String->Bytes):SavedGeneratedSong {
        validateResult(result);
        if(root==null || StringTools.trim(root)=='' || paths==null || readBytes==null)throw 'Choose an output folder and audio files.';
        if(!paths.exists('inst'))throw 'Inst.ogg is required.';
        var split=paths.exists('player') || paths.exists('opponent') || paths.exists('gf');
        if(split && (!paths.exists('player') || !paths.exists('opponent') || paths.exists('shared')))
            throw 'Split mode needs BF and Opponent, with optional GF and no mixed Vocals file.';
        if(!split && !paths.exists('shared'))throw 'Vocals.ogg is required in shared mode.';
        for(role in ['inst','shared','player','opponent','gf'])if(paths.exists(role)) {
            var path=paths.get(role);if(path==null || StringTools.trim(path)=='')throw 'Missing audio file for '+role+'.';
        }
        var base=ChartGenerator.slug(result.song.song),name=base,counter=1;
        while(FileSystem.exists(Path.join([root,'song',name])) || FileSystem.exists(Path.join([root,'songs',name]))
            || FileSystem.exists(Path.join([root,'data',name])) || FileSystem.exists(Path.join([root,'weeks','generated-'+name+'.json']))) {
            name=base+'-generated'+(counter==1?'':'-'+counter);counter++;
            if(counter>10000)throw 'Could not allocate a new song name.';
        }
        var audio=Path.join([root,'song',name]),data=Path.join([root,'data',name]);
        var week=Path.join([root,'weeks','generated-'+name+'.json']);
        var info:Dynamic = Reflect.field(result.song, 'sereinGenerator');
        var difficulty = switch(info == null ? null : Reflect.field(info, 'difficulty')) {
            case 'easy': 'Easy';
            case 'hard': 'Hard';
            case 'normal', null: 'Normal';
            default: throw 'Unknown generated difficulty.';
        };
        var suffix = difficulty == 'Normal' ? '' : '-' + difficulty.toLowerCase();
        var chart=Path.join([data,name+suffix+'.json']);
        var files:Array<String>=[],createdDirs:Array<String>=[];
        var song:Dynamic=Json.parse(Json.stringify(result.song));song.song=name;
        try {
            if(FileSystem.exists(audio)||FileSystem.exists(data))throw 'The output song folder appeared during save. Try saving again.';
            FileSystem.createDirectory(audio);createdDirs.push(audio);
            FileSystem.createDirectory(data);createdDirs.push(data);
            var names:Map<String,String>=['inst'=>'Inst.ogg','shared'=>'Vocals.ogg','player'=>'bf vocals.ogg','opponent'=>'opponent vocals.ogg','gf'=>'gf vocals.ogg'];
            for(role in ['inst','shared','player','opponent','gf'])if(paths.exists(role)) {
                var bytes=readBytes(paths.get(role));OggVorbisInfo.inspect(bytes);
                var target=Path.join([audio,names.get(role)]);writeNew(target,bytes,files);
            }
            writeNew(chart,Bytes.ofString(Json.stringify({song:song},null,'\t')),files);
            var counts:Dynamic={};for(role in result.counts.keys())Reflect.setField(counts,role,result.counts.get(role));
            var report=Path.join([data,'generator-report.txt']);
            writeNew(report,Bytes.ofString(Json.stringify({generator:'Serein Engine',method:'multiband-onsets',noteCount:result.noteCount,
                difficulty:difficulty,bpm:song.bpm,offsetMs:song.offset,counts:counts,durationMs:result.durationMs,warnings:result.warnings,requiresManualReview:true},null,'\t')),files);
            FileSystem.createDirectory(Path.join([root,'weeks']));
            var weekSong:Array<Dynamic>=[name,'face',[146,113,253]];
            writeNew(week,Bytes.ofString(Json.stringify({songs:[weekSong],weekCharacters:['dad','bf','gf'],
                weekBackground:'stage',weekBefore:'',storyName:'Generated songs',weekName:name,startUnlocked:true,
                hiddenUntilUnlocked:false,hideStoryMode:true,hideFreeplay:false,difficulties:difficulty},null,'\t')),files);
        }catch(e:Dynamic) {
            // Only files registered after the last destination check belong to this save.
            files.reverse();for(file in files)try {if(FileSystem.exists(file))FileSystem.deleteFile(file);}catch(_:Dynamic){}
            createdDirs.reverse();for(dir in createdDirs)try {if(FileSystem.exists(dir)&&FileSystem.readDirectory(dir).length==0)FileSystem.deleteDirectory(dir);}catch(_:Dynamic){}
            throw e;
        }
        result.song=song;
        return {name:name,chartPath:chart,audioPath:audio,weekPath:week,difficulty:difficulty};
    }
}
