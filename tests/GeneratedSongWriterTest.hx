import haxe.Json;
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
import serein.chart.AudioAnalysis;
import serein.chart.ChartGenerator;
import serein.chart.GeneratedSongWriter;
import serein.chart.OggVorbisInfo;
import backend.Song;
import backend.audio.SongAudioFiles;
import backend.SongAudio;

/** Real filesystem/OGG/production chart loader checks; display and path roots are adapters. */
class GeneratedSongWriterTest {
    static var checks=0;
    static var failures:Array<String>=[];
    static var fixture:String;
    static var pcm:Bytes;
    static var duration:Float;

    static function check(value:Bool,message:String):Void {
        checks++;
        if(!value) {failures.push(message);Sys.println('FAIL: '+message);}
    }
    static function rejected(action:Void->Void,message:String):Void {
        var failed=false;
        try action() catch(_:Dynamic) failed=true;
        check(failed,message);
    }
    static function write(path:String,text:String):Void {
        FileSystem.createDirectory(Path.directory(path));File.saveContent(path,text);
    }
    static function digest(path:String):String return Sha256.make(File.getBytes(path)).toHex();
    static function inventory(root:String):String {
        var files:Array<String>=[];
        function walk(dir:String):Void {
            if(!FileSystem.exists(dir))return;
            for(name in FileSystem.readDirectory(dir)) {
                var path=Path.join([dir,name]);
                if(FileSystem.isDirectory(path))walk(path);
                else files.push(path.substr(root.length)+':'+digest(path));
            }
        }
        walk(root);files.sort(Reflect.compare);return files.join('\n');
    }
    static function generated(name:String,split:Bool=false):GeneratorResult {
        var config=ChartGenerator.defaults(name);config.bpm=120;config.offsetMs=125;config.sharedMode='opponent';
        var features=AudioAnalysis.fromPcm(pcm,22050,1,16);
        var tracks:Array<GeneratorTrack>=split
            ? [{role:'player',features:features},{role:'opponent',features:features},{role:'gf',features:features}]
            : [{role:'shared',features:features}];
        return ChartGenerator.generate(config,tracks,duration);
    }
    static function paths(split:Bool=false):Map<String,String> {
        var result:Map<String,String>=['inst'=>fixture];
        for(role in (split?['player','opponent','gf']:['shared']))result.set(role,fixture);
        return result;
    }
    static function noteIds(song:Dynamic):String {
        var ids:Array<String>=[];
        for(section in (cast song.notes:Array<Dynamic>))
            for(note in (cast section.sectionNotes:Array<Dynamic>)) ids.push(Json.stringify(note));
        return ids.join('\n');
    }
    static function run():Void {
        fixture=Sys.args()[0];pcm=File.getBytes(Sys.args()[1]);
        duration=OggVorbisInfo.inspect(File.getBytes(fixture)).durationMs;
        var sourceDigest=digest(fixture);
        var root='writer-files/shared';
        var result=generated('My first chart');
        var expectedNotes=noteIds(result.song);
        var saved=GeneratedSongWriter.save(root,result,paths(),File.getBytes);
        check(saved.name=='my-first-chart','Use a safe song directory name');
        check(saved.chartPath==root+'/data/my-first-chart/my-first-chart.json','Save the chart in the standard data folder');
        check(saved.audioPath==root+'/song/my-first-chart','Use the requested mods/song layout');
        check(digest(saved.audioPath+'/Inst.ogg')==sourceDigest,'Copy the complete instrumental without changing bytes');
        check(digest(saved.audioPath+'/Vocals.ogg')==sourceDigest,'Copy the complete shared vocal file');
        check(!FileSystem.exists(saved.audioPath+'/bf vocals.ogg'),'Shared mode does not invent split vocals');
        var parsed=Song.parseJSON(File.getContent(saved.chartPath));
        check(parsed!=null && parsed.song==saved.name && parsed.format=='psych_v1','Production Song.parseJSON accepts the saved wrapper');
        check(noteIds(parsed)==expectedNotes,'Loading keeps exact note times, columns and sustains');
        check(parsed.offset==125 && !parsed.notes[0].mustHitSection,'Chart offset and opponent camera focus survive loading');
        check(parsed.audioMode=='mixed','Saving and loading retain the generator mixed-vocal selection');
        var runtimeAudio=SongAudio.resolve(parsed.song,{directory:saved.audioPath,mode:SongAudio.modeOf(parsed)});
        check(runtimeAudio.ready && runtimeAudio.mode=='mixed' && runtimeAudio.mixed==saved.audioPath+'/Vocals.ogg',
            'The gameplay resolver selects the complete generated mixed song');
        backend.Paths.testRoot=root;
        var loaded=Song.loadFromJson(saved.name);
        check(loaded!=null && noteIds(loaded)==expectedNotes,'Production Song.loadFromJson reads the generated chart');
        check(SongAudioFiles.find(SongAudioFiles.directory(saved.name,[root]),'shared')==saved.audioPath+'/Vocals.ogg','Production audio resolver discovers generated shared vocals');
        var week:Dynamic=Json.parse(File.getContent(saved.weekPath));
        check(week.songs[0][0]==saved.name && !week.hideFreeplay && week.hideStoryMode,'Generated song is discoverable in Freeplay');
        check(week.difficulties=='Normal','Freeplay advertises the difficulty matching the unsuffixed chart');
        for (level in ['Easy','Hard']) {
            var draft = generated('Draft '+level);
            draft.song.sereinGenerator.difficulty = level.toLowerCase();
            var variant = GeneratedSongWriter.save(root,draft,paths(),File.getBytes);
            check(StringTools.endsWith(variant.chartPath, '-'+level.toLowerCase()+'.json'), 'Suffix for '+level);
            check(variant.difficulty == level && haxe.Json.parse(File.getContent(variant.weekPath)).difficulties == level,
                'Reopen generated difficulty in the editor and Freeplay');
        }
        var report:Dynamic=Json.parse(File.getContent(root+'/data/'+saved.name+'/generator-report.txt'));
        check(report.noteCount==result.noteCount && report.requiresManualReview,'Keep generation provenance and the manual-review flag');
        check(report.generator=='Serein Engine','Use the requested Serein Engine name in generated files');

        root='writer-files/split';result=generated('Split track',true);
        var splitSaved=GeneratedSongWriter.save(root,result,paths(true),File.getBytes);
        for(name in ['Inst.ogg','bf vocals.ogg','opponent vocals.ogg','gf vocals.ogg'])
            check(digest(splitSaved.audioPath+'/'+name)==sourceDigest,'Preserve split audio '+name);
        parsed=Song.parseJSON(File.getContent(splitSaved.chartPath));
        check(noteIds(parsed)==noteIds(result.song),'Production loader keeps independent GF columns');
        check(parsed.audioMode=='split','Saving and loading retain the generator split-vocal selection');
        runtimeAudio=SongAudio.resolve(parsed.song,{directory:splitSaved.audioPath,mode:SongAudio.modeOf(parsed)});
        check(runtimeAudio.ready && runtimeAudio.mode=='split' && runtimeAudio.player!=null
            && runtimeAudio.opponent!=null && runtimeAudio.girlfriend!=null && runtimeAudio.mixed==null,
            'The gameplay resolver selects all three generated stems without a mixed track');
        var gfCount=0;for(sec in parsed.notes)for(note in sec.sectionNotes)if(note[1]>=8&&note[1]<12)gfCount++;
        check(gfCount>0,'Saved chart contains independent GF notes');
        var audioDir=SongAudioFiles.directory(splitSaved.name,[root]);
        for(role in ['player','opponent','gf'])check(SongAudioFiles.find(audioDir,role)!=null,'Production resolver finds generated '+role+' stem');

        // Every discovery location participates in unique name allocation.
        for(bucket in ['song','songs','data','weeks']) {
            root='writer-files/unique-'+bucket;
            var sentinel=bucket=='weeks'?root+'/weeks/generated-protected-song.json':root+'/'+bucket+'/protected-song/original.txt';
            write(sentinel,'original '+bucket);
            var before=digest(sentinel);
            saved=GeneratedSongWriter.save(root,generated('Protected song'),paths(),File.getBytes);
            check(saved.name=='protected-song-generated','Respect existing '+bucket+' name when allocating output');
            check(digest(sentinel)==before,'Never overwrite existing '+bucket+' bytes');
        }
        root='writer-files/increment';
        for(name in ['again','again-generated','again-generated-2'])write(root+'/song/'+name+'/existing.txt','keep '+name);
        saved=GeneratedSongWriter.save(root,generated('again'),paths(),File.getBytes);
        check(saved.name=='again-generated-3','Increment colliding generated suffixes');

        // Failure after the first audio write must remove only this save's output.
        root='writer-files/read-failure';write(root+'/keep.txt','unrelated data');
        var before=inventory(root),input=generated('Rollback'),inputJson=Json.stringify(input.song);
        var reads=0;
        rejected(()->GeneratedSongWriter.save(root,input,paths(),function(path) {
            reads++;if(reads==2)throw 'Injected input read failure';return File.getBytes(path);
        }),'Propagate an input read error');
        check(inventory(root)==before,'Roll back partially copied audio after an input failure');
        check(Json.stringify(input.song)==inputJson,'Failed saves do not mutate the preview chart');
        check(!FileSystem.exists(root+'/song/rollback')&&!FileSystem.exists(root+'/data/rollback'),'Remove empty generated song directories after rollback');

        root='writer-files/bad-audio';write(root+'/keep.txt','unrelated data');before=inventory(root);reads=0;
        rejected(()->GeneratedSongWriter.save(root,generated('bad audio'),paths(),function(path) {
            reads++;return reads==2?Bytes.ofString('not an OGG file'):File.getBytes(path);
        }),'Reject corrupt vocal data on save');
        check(inventory(root)==before,'A corrupt second OGG leaves no partial generated files');

        // Exercise a late failure, after both the chart and report have been written.
        root='writer-files/week-failure';write(root+'/weeks','preserve this existing file');before=inventory(root);
        rejected(()->GeneratedSongWriter.save(root,generated('late failure'),paths(),File.getBytes),'Propagate an unwritable week destination');
        check(inventory(root)==before,'Late rollback removes chart/report/audio and preserves the blocking file');

        root='writer-files/invalid-layout';write(root+'/keep.txt','unrelated data');before=inventory(root);
        var invalid=paths(true);invalid.remove('opponent');
        rejected(()->GeneratedSongWriter.save(root,generated('invalid',true),invalid,File.getBytes),'Require both principal stems in split mode');
        invalid=paths(true);invalid.set('shared',fixture);
        rejected(()->GeneratedSongWriter.save(root,generated('invalid',true),invalid,File.getBytes),'Reject mixed shared and split vocal layouts');
        invalid=paths();invalid.remove('inst');
        rejected(()->GeneratedSongWriter.save(root,generated('invalid'),invalid,File.getBytes),'Require the instrumental before making directories');
        check(inventory(root)==before,'Invalid layouts never write files');

        var malformed:Array<{label:String,change:GeneratorResult->Void}>=[
            {label:'missing song',change:function(r){r.song=null;}},
            {label:'missing notes',change:function(r){r.song.notes=null;}},
            {label:'missing section notes',change:function(r){r.song.notes[0].sectionNotes=null;}},
            {label:'NaN note time',change:function(r){r.song.notes[0].sectionNotes[0][0]=Math.NaN;}},
            {label:'unknown note column',change:function(r){r.song.notes[0].sectionNotes[0][1]=12;}},
            {label:'negative hold',change:function(r){r.song.notes[0].sectionNotes[0][2]=-1;}},
            {label:'wrong note count',change:function(r){r.noteCount++;}},
            {label:'negative note count',change:function(r){r.noteCount=-1;}},
            {label:'missing counts',change:function(r){r.counts=null;}},
            {label:'invalid duration',change:function(r){r.durationMs=Math.NaN;}}
        ];
        for(item in malformed) {
            root='writer-files/malformed';write(root+'/keep.txt','unrelated data');before=inventory(root);
            var bad=generated('malformed');item.change(bad);reads=0;
            rejected(()->GeneratedSongWriter.save(root,bad,paths(),function(path){reads++;return File.getBytes(path);}),
                'Reject malformed generated result: '+item.label);
            check(reads==0&&inventory(root)==before,'Malformed result is rejected before IO: '+item.label);
        }

        // A file can appear while a selected source is being read. Recheck the
        // destination immediately before writing and never register it for rollback.
        for(collision in ['audio','chart','week']) {
            root='writer-files/during-save-'+collision;
            var destination=switch(collision) {
                case 'audio':root+'/song/occupied/Inst.ogg';
                case 'chart':root+'/data/occupied/occupied.json';
                default:root+'/weeks/generated-occupied.json';
            };
            var injected=false;
            rejected(()->GeneratedSongWriter.save(root,generated('occupied'),paths(),function(path) {
                if(!injected){injected=true;write(destination,'another writer owns this file');}
                return File.getBytes(path);
            }),'Reject a destination appearing during save: '+collision);
            check(FileSystem.exists(destination)&&File.getContent(destination)=='another writer owns this file','Preserve the other writer file through rollback: '+collision);
        }

        check(ChartGenerator.slug('CON')!='con' && ChartGenerator.slug('LPT1')!='lpt1','Generated folders avoid Windows reserved device names');

        // Two saves in this application must not choose or roll back one another's output.
        root='writer-files/concurrent';
        var done=new sys.thread.Lock(),guard=new sys.thread.Mutex();
        var savedNames:Array<String>=[],errors:Array<String>=[];
        for(i in 0...2)sys.thread.Thread.create(function() {
            try {
                var value=GeneratedSongWriter.save('writer-files/concurrent',generated('pair'),paths(),File.getBytes);
                guard.acquire();savedNames.push(value.name);guard.release();
            }catch(error:Dynamic){guard.acquire();errors.push(Std.string(error));guard.release();}
            done.release();
        });
        var firstDone=done.wait(10),secondDone=done.wait(10);
        check(firstDone&&secondDone&&errors.length==0,'Concurrent application saves finish without errors');
        savedNames.sort(Reflect.compare);
        check(savedNames.join(',')=='pair,pair-generated','Concurrent saves allocate two distinct names');
        for(name in savedNames) {
            parsed=Song.parseJSON(File.getContent(root+'/data/'+name+'/'+name+'.json'));
            check(parsed!=null&&parsed.song==name&&FileSystem.exists(root+'/weeks/generated-'+name+'.json'),
                'Concurrent save remains complete: '+name);
        }
        check(digest(fixture)==sourceDigest,'Saving never changes the selected source audio');
        if(failures.length>0)throw failures.length+' of '+checks+' generated-song checks failed.';
        Sys.println('PASS: '+checks+' generated-song filesystem/audio/loader checks.');
    }
    static function main():Void run();
}
