import haxe.Json;
import haxe.io.Path;
import haxe.io.Bytes;
import sys.FileSystem;
import sys.io.File;
import serein.converter.ModConverter;
import serein.converter.ModArchive;
import serein.converter.ChartConverter;
using StringTools;

class ModConverterTests {
    static var count=0;
    static function check(v:Bool,message:String):Void {count++;if(!v)throw message;}
    static function rejects(fn:Void->Void,message:String):Void {var failed=false;try fn()catch(e:Dynamic)failed=true;check(failed,message);}
    static function remove(root:String):Void {if(FileSystem.isDirectory(root)){for(p in FileSystem.readDirectory(root))remove(Path.join([root,p]));FileSystem.deleteDirectory(root);}else FileSystem.deleteFile(root);}
    static function main():Void Sys.println('PASS: '+run()+' mod conversion checks');
    public static function run():Int {
        var base=Path.join([Sys.getCwd(),'.converter-test-'+Std.string(Date.now().getTime())+'-'+Std.random(100000)]);
        FileSystem.createDirectory(base);var selected=base+'/input',root=selected+'/CoolMod';FileSystem.createDirectory(root);
        function write(path:String,text:String):Void {path=root+'/'+path;FileSystem.createDirectory(Path.directory(path));File.saveContent(path,text);}
        function json(path:String,value:Dynamic):Void write(path,Json.stringify(value));
        var chart:Dynamic={version:'2.0.0',scrollSpeed:{normal:1,hard:2},notes:{normal:[{t:0,d:0},{t:500,d:4,l:750}],hard:[{t:250,d:1}]},events:[]};
        var meta:Dynamic={songName:'Display title is not the folder id',timeFormat:'ms',timeChanges:[{t:0,bpm:120}],offsets:{instrumental:73},
            playData:{stage:'mainStage',characters:{player:'hero',opponent:'dad',girlfriend:'gf'},difficulties:['normal','hard']}};
        json('data/songs/demo/demo-chart.json',chart);json('data/songs/demo/demo-metadata.json',meta);
        json('data/songs/demo/demo-chart-erect.json',chart);json('data/songs/demo/demo-metadata-erect.json',meta);
        write('songs/demo/Inst.ogg','instrumental-bytes');write('songs/demo/Voices-hero.ogg','player-bytes');
        write('songs/demo/Voices-dad.ogg','opponent-bytes');write('songs/demo/Voices-hero-erect.ogg','variant-bytes');
        write('songs/demo/unused.ogg','unused-audio');write('images/hero.png','image-bytes');write('images/bg.png','background');write('images/é.png','unicode');
        write('images/hero.xml','<TextureAtlas><SubTexture name="idle0000" width="200" height="400"/><SubTexture name="left0000" width="180" height="360"/></TextureAtlas>');
        json('data/characters/hero.json',{renderType:'sparrow',danceEvery:3,assetPath:'hero',scale:1,offsets:[2,3],cameraOffsets:[0,0],healthIcon:{id:'hero'},animations:[
            {name:'idle',prefix:'idle',offsets:[0,0]},{name:'singLEFT',prefix:'left',offsets:[4,8]}]});
        json('images/sign/Animation.json',{});
        json('images/sign/spritemap1.json',{meta:{image:'spritemap1.png'}});
        write('images/sign/spritemap1.png','atlas-page-bytes');
        var signAnimations:Array<Dynamic>=[{name:'idle',prefix:'Idle Label',looped:true},
            {name:'blink',prefix:'Blink Label',frameIndices:[1,3],offsets:[4,6]}];
        var props:Array<Dynamic>=[
            {name:'back',assetPath:'bg',zIndex:0,position:[-100,20]}, {name:'front',assetPath:'bg',zIndex:400,position:[0,0]},
            {name:'sign',assetPath:'sign',danceEvery:2,animType:'animateatlas',zIndex:50,startingAnimation:'idle',animations:signAnimations}];
        json('data/stages/mainStage.json',{cameraZoom:0.8,characters:{bf:{position:[1000,900]},dad:{},gf:{}},props:props});
        json('data/levels/week1.json',{name:'Week fixture',songs:['demo'],visible:true});
        json('_polymod_meta.json',{title:'Fixture mod',description:'offline test'});
        write('scripts/song.hxc','// source\nimport funkin.backend.utils.NativeAPI;\nVideoCutscene.play("intro");');
        var before=new Map<String,String>();for(p in ModArchive.files(selected))before.set(p,haxe.crypto.Sha256.make(File.getBytes(selected+'/'+p)).toHex());
        try {
            var plan=ModConverter.scan(selected),r=plan.report;
            function output(path:String):String {for(f in plan.outputs)if(f.path==path)return f.text==null?File.getContent(f.source):f.text;throw 'Missing output '+path;}
            check(plan.name=='Fixture mod'&&r.sourceRoot=='CoolMod/','Wrapper root detection and mod metadata');
            check(r.songs==2&&r.charts==4&&r.notes==6,'Variation/difficulty batch counts');
            var converted:Dynamic=Json.parse(output('data/demo/demo.json'));
            check(converted.song=='demo','Song uses stable folder id rather than display title');
            check(converted.offset==73,'Instrumental offset mapped');
            check(converted.stage=='mainStage','Custom stage overrides a base-game alias');
            check(output('songs/demo/Voices-Player.ogg')=='player-bytes','Player vocal mapping');
            check(output('songs/demo/Voices-Opponent.ogg')=='opponent-bytes','Opponent vocal mapping');
            check(output('songs/demo-erect/Voices-Player.ogg')=='variant-bytes','Variation vocals remain separate');
            check(output('songs/demo-erect/Inst.ogg')=='instrumental-bytes','Instrumental fallback for a variation');
            check(output('songs/demo-erect/Voices-Opponent.ogg')=='opponent-bytes','Shared vocal stem fills missing remix role');
            check(r.tracks.length==2,'Report identifies both playable versions');
            #if moonchart
            check(r.chartParser=='Moonchart FNFVSlice','Pinned Moonchart is active');
            #end
            var character:Dynamic=Json.parse(output('characters/hero.json'));
            check(character.position[0]==121.5&&character.position[1]==388,'Sparrow character placement from atlas dimensions');
            check(character.animations[1].offsets[0]==4&&character.animations[1].offsets[1]==8,'Animation offsets');
            var stage:Dynamic=Json.parse(output('stages/mainStage.json'));
            check(stage.objects[0].type=='sprite'&&stage.objects[5].type=='sprite','Stage prop and character z ordering');
            var sign=stage.objects[1];
            check(character.sereinDanceEvery==3 && sign.sereinDanceEvery==2,'Character and Animate prop retain independent beat intervals');
            check(serein.timing.DanceBeat.clip(1,2,false,'idle')==null,'Do not restart props between scheduled beats');
            check(serein.timing.DanceBeat.clip(2,2,false,'idle')=='idle','Restart the authored prop animation on beat');
            check(serein.timing.DanceBeat.clip(4,2,true,'idle')=='danceLeft' && serein.timing.DanceBeat.clip(6,2,true,'idle')=='danceRight','Alternating dance survives skipped beats');
            check(serein.timing.DanceBeat.interval(-1)==0 && serein.timing.DanceBeat.interval(0.5)==0,'Malformed intervals cannot trigger modulo by zero');
            check(serein.scripting.ScriptPaths.supported('song.SSCRIPT') && serein.scripting.ScriptPaths.supported('stage.hscript'),'Discover legacy Tea and Iris scripts');
            check(!serein.scripting.ScriptPaths.supported('module.hxc') && !serein.scripting.ScriptPaths.supported('module.hx.bak'),'Unsupported scripts are not activated');
            check(serein.scripting.ScriptPaths.candidates('a.hx').join(',')=='a.hx,a.hscript,a.sscript','Stable Psych precedence');
            check(sign.atlasType=='animate'&&sign.image=='sign'&&sign.firstAnimation=='idle','Stage Animate asset and idle animation retained');
            check(sign.animations[1].name=='Blink Label'&&sign.animations[1].indices[1]==3
                &&sign.animations[1].offsets[0]==4,'Stage Animate frame labels, indices and offsets retained');
            check(output('images/sign/spritemap1.png')=='atlas-page-bytes','Stage Animate texture page retained');
            check(stage.boyfriend[0]==780.5&&stage.boyfriend[1]==115,'Stage character anchor mapping');
            var week:Dynamic=Json.parse(output('weeks/week1.json'));
            check(week.songs[0][0]=='demo','WeekData song path remains resolvable');
            check(output('weeks/weekList.txt').indexOf('serein-imported')>=0,'Variation freeplay list generated');
            check(r.manualScripts==1&&r.scripts[0].issues[0].line==2,'HScript line numbers retained');
            check(Std.string(r.scripts[0].issues[0].reason).indexOf('NativeAPI')>=0,'NativeAPI PC/Android port report');
            check(output('_serein/manual/scripts/song.hxc').indexOf('VideoCutscene.play')>=0,'Original HScript preserved');
            check(!Lambda.exists(plan.outputs,f->f.path.startsWith('scripts/')),'Unverified scripts not activated');
            check(r.files.length==ModArchive.files(root).length,'Every input file has a disposition');
            check(!Lambda.exists(plan.outputs,f->f.path=='_serein/source/songs/demo/Inst.ogg'),'Mapped audio is not copied twice');
            check(output('_serein/unused-audio/songs/demo/unused.ogg')=='unused-audio','Unused source audio retained');
            check(output('licenses/V-Converter-MIT.txt').indexOf('BrenninhoTools')>=0,'Attribution shipped with converted mod');
            var isolated=ModConverter.scan(selected,false,'serein-import-123456abcdef');
            var badges=isolated.outputs.filter(f->f.path=='data/achievements.json');
            check(badges.length==1 && isolated.report.achievements==1,'One no-miss badge for the Hard story week');
            var badge:Dynamic=Json.parse(badges[0].text);
            check(badge[0].save=='serein-import-123456abcdef-story-week1_nomiss','Achievement uses the installed Story week ID');
            check(r.achievements==0,'Unscoped exports cannot replace a built-in achievement');
            var zip=base+'/output.zip';ModArchive.writeZip(zip,plan.outputs);ModArchive.extract(zip,base+'/unpacked');
            check(File.getContent(base+'/unpacked/images/é.png')=='unicode','UTF-8 ZIP names and independent local-header reader');
            check(File.getContent(base+'/unpacked/songs/demo/Inst.ogg')=='instrumental-bytes','Resource bytes survive ZIP round trip');
            var standardInput=File.read(zip,true),entryList:List<haxe.zip.Entry>;
            try entryList=haxe.zip.Reader.readZip(standardInput) catch(e:Dynamic){standardInput.close();throw e;}
            standardInput.close();check(entryList.length==plan.outputs.length,'Output ZIP is readable by standard Haxe reader');
            rejects(()->ModArchive.writeZip(zip,plan.outputs),'Refuse overwriting a prior export');
            var damaged=File.getBytes(zip),at=30+damaged.getUInt16(26)+damaged.getUInt16(28);damaged.set(at,damaged.get(at)^1);File.saveBytes(base+'/damaged.zip',damaged);
            rejects(()->ModArchive.extract(base+'/damaged.zip',base+'/bad'),'Corrupt file CRC rejected');
            var unsafe=base+'/unsafe.zip';ModArchive.writeZip(unsafe,[{path:'aa',source:null,text:'payload'}]);var data=File.getBytes(unsafe);
            for(i in 0...data.length-1)if(data.get(i)==97&&data.get(i+1)==97){data.set(i,46);data.set(i+1,46);}File.saveBytes(unsafe,data);
            rejects(()->ModArchive.extract(unsafe,base+'/unsafe'),'ZIP traversal rejected before extraction');
            rejects(()->ModArchive.safe('C:/outside'),'Absolute path rejected');
            rejects(()->ModArchive.safe('images/../outside'),'Parent traversal rejected');
            for(p in before.keys())check(haxe.crypto.Sha256.make(File.getBytes(selected+'/'+p)).toHex()==before.get(p),'Original bytes changed: '+p);
            json('data/songs/broken/broken-chart.json',chart);
            var partial=ModConverter.scan(selected);check(partial.report.errors.length>0&&partial.report.charts==4,'Per-file failure does not discard other songs');
            var events:Array<Dynamic>=[{t:0,e:'PlayAnimation',v:{anim:'hey',target:'bf'}},{t:100,e:'ScrollSpeed',v:{scroll:3,absolute:true,ease:'INSTANT'}},
                {t:200,e:'ZoomCamera',v:{zoom:1.2,mode:'direct',duration:0}},{t:300,e:'FocusCamera',v:{char:-1,x:12,y:34,duration:0}},
                {t:400,e:'PlayAnimation',v:{anim:'idle',target:'unknown'}},{t:500,e:'ScrollSpeed',v:{scroll:2,duration:4,ease:'QUADIN'}}];
            chart.events=events;var ev=ChartConverter.convert(chart,meta),normal=ev.charts.get('normal'),hard=ev.charts.get('hard');
            check(normal.events.length==4&&ev.unsupported.length==2,'Known events mapped, unsupported target/easing retained');
            check(normal.events[0][1][0][0]=='V-Slice Play Animation'&&normal.events[0][1][0][2]=='BF,false','Animation target mapping');
            check(serein.converter.VSliceEventPayload.parse(normal.events[1][1][0][1],'scroll').absolute==true&&normal.events[1][1][0][1]==hard.events[1][1][0][1],'Absolute scroll is retained for each difficulty');
            check(normal.events[3][1][0][0]=='V-Slice Focus Camera'&&serein.converter.VSliceEventPayload.parse(normal.events[3][1][0][1],'focus').x==12,'Absolute camera payload preserved');
            check(normal.offset==73&&hard.offset==73,'Audio offset applied to every difficulty');
            var mix:Dynamic=Json.parse(Json.stringify(meta));
            mix.playData.characters.instrumental = 'alt';
            mix.offsets.altInstrumentals = {alt:-18};
            var input:Dynamic = {notes:{easy:[{t:0,d:2,k:'normal'}],hard:[{t:0,d:7,k:'mom'}]},
                scrollSpeed:{hard:2.5},events:[]};
            Reflect.setField(input.scrollSpeed,'default',1.25);
            var variants=ChartConverter.convert(input,mix).charts;
            check(variants.get('easy').offset==-18 && variants.get('hard').offset==-18,'Selected instrumental overrides base offset');
            check(variants.get('easy').speed==1.25 && variants.get('hard').speed==2.5,'Default speed respects authored difficulty overrides');
            check(variants.get('easy').notes[0].sectionNotes[0][3]=='','Default notes use the built-in type');
            check(variants.get('hard').notes[0].sectionNotes[0][3]=='Alt Animation','Alternate notes select the supported animation');
            check(input.notes.hard[0].k=='mom','Source note kind is unchanged');
            testInstallationZip(base,chart,meta);
            testFnfc(base, chart, meta);
        } catch(e:Dynamic){Sys.println(haxe.CallStack.toString(haxe.CallStack.exceptionStack()));remove(base);throw e;}
        remove(base);return count;
    }

    static function testInstallationZip(base:String,chart:Dynamic,metadata:Dynamic):Void {
        var archive = base + '/installation.zip';
        ModArchive.writeZip(archive,[
            {path:'game.exe',source:null,text:'placeholder executable'},
            {path:'assets/gameplay/songs/demo/demo-chart.json',source:null,text:Json.stringify(chart)},
            {path:'assets/gameplay/songs/demo/demo-metadata.json',source:null,text:Json.stringify(metadata)},
            {path:'assets/gameplay/songs/demo/Inst.ogg',source:null,text:'fixture audio'},
            {path:'assets/ui/story-mode/levels/week.json',source:null,text:'{"name":"Fixture","songs":["demo"]}'}
        ]);
        var bytes = File.getBytes(archive);
        var directory = bytes.getInt32(bytes.length - 6);
        // Use the advertised ZIP size to exercise the limit without allocating a large test file.
        bytes.setInt32(directory + 24, 129 * 1024 * 1024);
        File.saveBytes(archive,bytes);
        rejects(() -> ModArchive.extract(archive,base+'/ordinary-extraction'),'Ordinary extraction still rejects oversized entries');
        var destination = base+'/installation';
        ModArchive.extract(archive,destination,true);
        check(!FileSystem.exists(destination+'/game.exe'),'Installation import skips the bundled executable');
        var plan = ModConverter.scan(destination);
        check(plan.report.sourceFormat=='V-Slice Preview #4' && plan.report.charts==2 && plan.report.songs==1,
            'Selected installation assets reach the normal mod converter');
    }

    static function testFnfc(base:String, chart:Dynamic, metadata:Dynamic):Void {
        var root=base+'/fnfc', archive=base+'/preview.fnfc';
        var meta:Dynamic=Json.parse(Json.stringify(metadata));
        meta.playData.songVariations=['default','pico'];
        meta.playData.characters.playerVocals=['lead'];
        meta.playData.characters.opponentVocals=[];
        var variant:Dynamic=Json.parse(Json.stringify(meta));
        variant.playData.characters.instrumental='remix';
        var preview:Dynamic=Json.parse(Json.stringify(chart));
        preview.version='2.2.8';
        preview._editor={comments:[{t:500,text:'Check this phrase'}]};
        var alternateChart:Dynamic=Json.parse(Json.stringify(preview));
        alternateChart.notes={easy:[{t:250,d:1}]};
        alternateChart.scrollSpeed={easy:1};
        var entries:Map<String,String>=[
            'manifest.json'=>Json.stringify({version:'1.0.0',songId:'preview'}),
            'preview-chart.json'=>Json.stringify(preview), 'preview-metadata.json'=>Json.stringify(meta),
            'preview-chart-pico.json'=>Json.stringify(alternateChart), 'preview-metadata-pico.json'=>Json.stringify(variant),
            'Inst.ogg'=>'original instrumental', 'Inst-remix.ogg'=>'alternate instrumental',
            'Voices-lead.ogg'=>'original lead', 'Voices-lead-pico.ogg'=>'alternate lead',
            'Voices-dad.ogg'=>'explicitly unused voice',
        ];
        ModArchive.writeZip(archive,[for (name=>content in entries) {path:name,source:null,text:content}]);
        var before=File.getBytes(archive).toHex();
        ModArchive.extract(archive,root);
        var plan=ModConverter.scan(root,true);
        function output(path:String):String {
            for (file in plan.outputs) if (file.path==path) return file.text==null?File.getContent(file.source):file.text;
            throw 'Missing output '+path;
        }
        check(plan.report.sourceFormat=='V-Slice (.fnfc)' && plan.report.songs==2 && plan.report.charts==3,'FNFC exports every difficulty and variation');
        check(plan.report.errors.length==0 && plan.name==metadata.songName,'FNFC uses the package song title');
        check(output('songs/preview/Inst.ogg')=='original instrumental' && output('songs/preview-pico/Inst.ogg')=='alternate instrumental','FNFC keeps each variation instrumental');
        check(output('songs/preview/Voices-Player.ogg')=='original lead' && output('songs/preview-pico/Voices-Player.ogg')=='alternate lead','FNFC maps authored vocal IDs per variation');
        check(!Lambda.exists(plan.outputs,file->file.path=='songs/preview/Voices-Opponent.ogg'),'An explicit empty vocal list never falls back to a character stem');
        var baseWeek=Json.parse(output('weeks/serein-imported-preview.json'));
        var picoWeek=Json.parse(output('weeks/serein-imported-preview-pico.json'));
        check(baseWeek.difficulties=='hard,normal' && picoWeek.difficulties=='easy','Freeplay only advertises difficulties present in each FNFC variation');
        var original=Json.parse(output('_serein/source/data/songs/preview/preview-chart.json'));
        check(original._editor.comments[0].text=='Check this phrase','Original 2.2.8 editor comments survive export');
        check(File.getBytes(archive).toHex()==before,'FNFC source archive stays byte-for-byte identical');
        FileSystem.deleteFile(root+'/Inst-remix.ogg');
        var missing=ModConverter.scan(root,true);
        check(missing.report.errors.length==1 && !Lambda.exists(missing.outputs,file->file.path=='songs/preview-pico/Inst.ogg'),'Missing selected instrumental is reported without borrowing the default');
        FileSystem.deleteFile(root+'/preview-chart-pico.json');
        rejects(()->ModConverter.scan(root,true),'An incomplete declared chart variation is rejected');
        File.saveContent(root+'/manifest.json',Json.stringify({version:'1.0.0',songId:'../other'}));
        rejects(()->ModConverter.scan(root,true),'FNFC manifest cannot reference files outside the package');
    }
}
