package states.editors;

import backend.Song;
import backend.SongAudio;
import backend.SongGeneratorJob;
import haxe.Json;
import haxe.io.Bytes;
import haxe.io.Path;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.FileFilter;
import openfl.net.FileReference;
import serein.chart.ChartGenerator;
import serein.chart.GeneratedSongWriter;
import serein.chart.GeneratedSongWriter.SavedGeneratedSong;
import serein.chart.OggVorbisInfo;
import options.OptionsMenuTheme;
import states.editors.content.Prompt;

private typedef GeneratorButton = {
    var bg:FlxSprite;
    var label:FlxText;
    var run:Void->Void;
    var enabled:Void->Bool;
    var shown:Void->Bool;
}

/** Native editor workflow: choose stems -> generate -> listen/review -> save a new song -> edit. */
class ChartGeneratorState extends MusicBeatState {
    @:keep public var directMenuTouch:Bool = true;
    var paths:Map<String,String> = new Map();
    var displayNames:Map<String,String> = new Map();
    var buttons:Array<GeneratorButton> = [];
    var audioLabels:Map<String,FlxText> = new Map();
    var mode:String = 'shared';
    var difficulty:Int = 1;
    var grid:Int = 16;
    var autoBpm:Bool = false;
    var sensitivity:Float = 1;
    var sustains:Bool = true;
    var sharedMode:String = 'alternate';
    var nameInput:PsychUIInputText;
    var bpmInput:PsychUIInputText;
    var offsetInput:PsychUIInputText;
    var speedInput:PsychUIInputText;
    var status:FlxText;
    var summary:FlxText;
    var hint:FlxText;
    var layoutText:FlxText;
    var settingsText:FlxText;
    var progressFill:FlxSprite;
    var timeline:FlxSprite;
    var playhead:FlxSprite;
    var job:SongGeneratorJob;
    var result:GeneratorResult;
    var generatedPaths:Map<String,String>;
    var saved:SavedGeneratedSong;
    var file:FileReference;
    var importBusy:Bool = false;
    var pending:String;
    var tempFiles:Array<String> = [];
    var preview:Array<FlxSound> = [];
    var keyboardFocus:Int = -1;
    var returnSong:SwagSong;
    var returnChartPath:String;
    var returnPosition:Float;
    var leaving:Bool = false;
    #if android
    var pickAudio:Dynamic;
    var takeResult:Dynamic;
    var editText:Dynamic;
    var cancelRequest:Dynamic;
    var requestId:String;
    static var requestSequence:Int = 0;
    #end

    public function new(?returnSong:SwagSong, ?returnChartPath:String, returnPosition:Float = 0) {
        super();this.returnSong=returnSong;this.returnChartPath=returnChartPath;this.returnPosition=returnPosition;
    }
    override function create():Void {
        FlxG.camera.bgColor=OptionsMenuTheme.panelSurfaceColor();
        FlxG.mouse.visible=true;
        if(FlxG.sound.music!=null)FlxG.sound.music.pause();
        states.FreeplayState.destroyFreeplayVocals();
        add(new FlxSprite(0,0).makeGraphic(6,FlxG.height,OptionsMenuTheme.current().accent));
        label(28,18,1100,'SEREIN / CHART GENERATOR',28,OptionsMenuTheme.titleColor());
        label(28,57,1190,'1  Choose OGG audio     2  Set rhythm     3  Generate, listen and edit',17);
        panel(28,148,596,294);panel(640,148,612,294);
        label(28,104,72,'Song',18);
        nameInput=input(96,100,258,PlayState.SONG!=null?PlayState.SONG.song:'generated-song');
        button(370,94,196,40,'Use song folder',loadSongFolder,idle);
        button(590,94,238,40,'Inst + shared vocals',()->setMode('shared'),idle);
        button(840,94,250,40,'Inst + BF / Opp / GF',()->setMode('split'),idle);
        button(1104,94,148,40,'Back',leave,()->!importBusy);

        label(46,162,540,'AUDIO FILES',16,OptionsMenuTheme.current().accent);
        audioRow('inst','Inst.ogg',192,()->true);
        audioRow('shared','Vocals.ogg',248,()->mode=='shared');
        audioRow('player','BF vocals',248,()->mode=='split');
        audioRow('opponent','Opponent vocals',304,()->mode=='split');
        audioRow('gf','GF vocals (optional)',360,()->mode=='split');
        layoutText=label(46,313,554,'',16);

        label(658,162,540,'RHYTHM & DIFFICULTY',16,OptionsMenuTheme.current().accent);
        label(658,201,60,'BPM',16);
        bpmInput=input(716,196,82,PlayState.SONG!=null?Std.string(PlayState.SONG.bpm):'120');
        button(806,194,38,34,'-',()->changeValue(bpmInput,-1,30,400),idle);
        button(850,194,38,34,'+',()->changeValue(bpmInput,1,30,400),idle);
        button(1146,194,88,34,'Auto BPM',()->{autoBpm=!autoBpm;invalidate();},idle);
        label(914,201,64,'Speed',16);
        speedInput=input(980,196,70,'1');
        button(1058,194,38,34,'-',()->changeValue(speedInput,-0.1,0.25,5),idle);
        button(1102,194,38,34,'+',()->changeValue(speedInput,0.1,0.25,5),idle);
        label(658,246,68,'Offset',16);
        offsetInput=input(728,241,96,'0');
        button(832,239,46,34,'-10',()->changeValue(offsetInput,-10,-5000,5000),idle);
        button(884,239,46,34,'+10',()->changeValue(offsetInput,10,-5000,5000),idle);
        label(944,247,280,'ms; positive = later notes',14);
        for(i in 0...3) {
            var choice=i;
            button(658+i*142,288,132,38,['Easy','Normal','Hard'][i],()->{difficulty=choice;invalidate();},idle);
        }
        button(1090,288,144,38,'Change snap',()->{var values=[4,8,16,32];grid=values[(values.indexOf(grid)+1)%values.length];invalidate();},idle);
        button(658,342,184,38,'Toggle sustains',()->{sustains=!sustains;invalidate();},idle);
        button(854,342,182,38,'Sensitivity -',()->{sensitivity=Math.max(0.5,Math.round((sensitivity-0.1)*10)/10);invalidate();},idle);
        button(1048,342,186,38,'Sensitivity +',()->{sensitivity=Math.min(2,Math.round((sensitivity+0.1)*10)/10);invalidate();},idle);
        settingsText=label(658,391,576,'',15);
        button(46,380,548,42,'Shared singer: alternate / BF / opponent',()->{
            var choices=['alternate','player','opponent'];sharedMode=choices[(choices.indexOf(sharedMode)+1)%choices.length];invalidate();
        },idle,()->mode=='shared');

        label(28,453,1180,'NOTE OVERVIEW  /  Opponent  |  GF  |  BF     -     Tap the timeline to seek while listening',14);
        timeline=new FlxSprite(28,478).makeGraphic(1224,82,0xFF202027,true);add(timeline);
        playhead=new FlxSprite(28,478).makeGraphic(2,82,OptionsMenuTheme.current().accent);playhead.visible=false;add(playhead);
        status=label(28,571,1224,'Choose Inst.ogg and the vocal track(s), or load the current song folder.',17);
        summary=label(28,599,1224,'The generator creates an editable draft. Review timing, patterns and sustains.',15);
        add(new FlxSprite(28,626).makeGraphic(1224,3,OptionsMenuTheme.neutralOutlineColor()));
        progressFill=new FlxSprite(28,626).makeGraphic(1,3,OptionsMenuTheme.current().accent);add(progressFill);
        button(28,645,232,40,'Generate chart',generate,idle);
        button(272,645,176,40,'Cancel',cancelGeneration,()->job!=null);
        button(460,645,188,40,'Listen / Pause',togglePreview,()->idle()&&result!=null);
        button(660,645,264,40,'Save new song',saveSong,()->idle()&&result!=null&&result.noteCount>0);
        button(936,645,316,40,'Save & open in Chart Editor',openInEditor,()->idle()&&result!=null&&result.noteCount>0);
        hint=label(28,695,1224,'Mouse / touch: choose actions. Tab + Enter: keyboard actions. Esc: back. Saved songs also appear in Freeplay.',12);
        #if android
        pickAudio=lime.system.JNI.createStaticMethod('org/serein/engine/ChartFileActivity','openAudioFile','(Ljava/lang/String;)V');
        takeResult=lime.system.JNI.createStaticMethod('org/serein/engine/ChartFileActivity','takeRequestResult','(Ljava/lang/String;)Ljava/lang/String;');
        editText=lime.system.JNI.createStaticMethod('org/serein/engine/ChartFileActivity','editTextRequest','(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)V');
        cancelRequest=lime.system.JNI.createStaticMethod('org/serein/engine/ChartFileActivity','cancelRequest','(Ljava/lang/String;)V');
        for(field in [nameInput,bpmInput,offsetInput,speedInput])field.active=false;
        #end
        super.create();
        refresh();
    }
    function label(x:Float,y:Float,w:Float,text:String,size:Int,color:Null<Int>=null):FlxText {
        var value=new FlxText(x,y,w,text,size);value.setFormat(Paths.font('vcr.ttf'),size,color==null?OptionsMenuTheme.bodyTextColor():color,LEFT);
        value.scrollFactor.set();add(value);return value;
    }
    function panel(x:Int,y:Int,w:Int,h:Int):Void {
        add(new FlxSprite(x,y).makeGraphic(w,h,OptionsMenuTheme.cardFill(false)));
        add(new FlxSprite(x,y).makeGraphic(w,2,OptionsMenuTheme.panelOutlineColor()));
    }
    function input(x:Float,y:Float,w:Int,value:String):PsychUIInputText {
        var field=new PsychUIInputText(x,y,w,value,18);field.maxLength=80;
        field.onChange=function(_,_)invalidate();add(field);return field;
    }
    function button(x:Int,y:Int,w:Int,h:Int,text:String,run:Void->Void,?enabled:Void->Bool,?shown:Void->Bool):Void {
        var bg=new FlxSprite(x,y).makeGraphic(w,h,OptionsMenuTheme.cardFill(true));add(bg);
        var caption=label(x+8,y+(h-22)/2,w-16,text,16);caption.alignment=CENTER;
        buttons.push({bg:bg,label:caption,run:run,enabled:enabled==null?()->true:enabled,shown:shown==null?()->true:shown});
    }
    function audioRow(role:String,title:String,y:Int,shown:Void->Bool):Void {
        button(46,y,210,42,title,()->chooseAudio(role),idle,shown);
        audioLabels.set(role,label(268,y+12,276,'Not selected',14));
        button(552,y,42,42,'X',()->{paths.remove(role);displayNames.remove(role);invalidate();},idle,shown);
    }
    function idle():Bool return job==null&&!importBusy&&!leaving;
    function setMode(value:String):Void {if(mode!=value){mode=value;invalidate();}}
    function changeValue(field:PsychUIInputText,delta:Float,min:Float,max:Float):Void {
        var value=Std.parseFloat(field.text);if(!Math.isFinite(value))value=min;
        field.text=Std.string(Math.round(FlxMath.bound(value+delta,min,max)*100)/100);invalidate();
    }
    function invalidate():Void {
        if(job!=null)return;
        result=null;saved=null;generatedPaths=null;stopPreview();
        if(timeline!=null){timeline.pixels.fillRect(timeline.pixels.rect,0xFF202027);timeline.dirty=true;}
        if(status!=null)status.text='Audio/settings changed. Generate a new draft when ready.';
        if(summary!=null)summary.text='BPM should match your song. Separate stems must start at the same audio time.';
    }
    function refresh():Void {
        for(role in audioLabels.keys()) {
            var t=audioLabels.get(role);t.visible=role=='inst'||(mode=='shared'?role=='shared':role!='shared');
            var value=displayNames.get(role);t.text=value==null?'Not selected':(value.length>30?value.substr(0,27)+'...':value);
            t.color=paths.exists(role)?OptionsMenuTheme.titleColor():OptionsMenuTheme.footerTextColor();
        }
        layoutText.visible=mode=='shared';
        layoutText.text='Mode: shared Vocals.ogg\nSinger assignment: '+(sharedMode=='alternate'?'alternate 4-beat sections':sharedMode=='player'?'all BF':'all opponent');
        settingsText.text=(autoBpm?'Auto BPM | ':'Manual BPM | ')+['Easy','Normal','Hard'][difficulty]+'  |  Snap 1/'+grid+'  |  Sustains '+(sustains?'ON':'OFF')+'  |  Sensitivity '+sensitivity;
        for(i in 0...buttons.length) {
            var b=buttons[i];b.bg.visible=b.label.visible=b.shown();
            var active=b.enabled();b.bg.alpha=b.label.alpha=active?1:0.4;
            b.bg.color=i==keyboardFocus?OptionsMenuTheme.current().accent:OptionsMenuTheme.cardFill(true);
            b.label.color=i==keyboardFocus?OptionsMenuTheme.readableTextOn(b.bg.color):OptionsMenuTheme.titleColor();
        }
        if(job==null){progressFill.scale.x=result!=null?1224:0;progressFill.updateHitbox();}
    }
    function loadSongFolder():Void {
        try {
            var song=nameInput.text.trim();if(song.length==0)throw 'Enter the song folder name first.';
            var found:Map<String,String>=new Map();
            var selectedMode = PlayState.SONG != null && Paths.formatToSongPath(PlayState.SONG.song) == Paths.formatToSongPath(song)
                ? SongAudio.modeOf(PlayState.SONG) : 'auto';
            var selected = backend.NativeSong.active(PlayState.SONG) && Paths.formatToSongPath(PlayState.SONG.song) == Paths.formatToSongPath(song)
                ? backend.NativeSong.audio() : SongAudio.resolve(song, {mode: selectedMode});
            if (selected.extraPlayer.length > 0 || selected.extraOpponent.length > 0)
                throw 'Multiple vocals per singer. Import one combined track per role to avoid losing a stem.';
            if (selected.instrumental != null) found.set('inst', selected.instrumental);
            if (selected.mode == 'mixed') {
                if (selected.mixed != null) found.set('shared', selected.mixed);
            } else {
                if (selected.player != null) found.set('player', selected.player);
                if (selected.opponent != null) found.set('opponent', selected.opponent);
                if (selected.girlfriend != null) found.set('gf', selected.girlfriend);
            }
            if(!found.exists('inst'))throw 'Inst.ogg not found in this song folder. Import it with the Inst.ogg button.';
            paths=found;displayNames=new Map();for(role in paths.keys())displayNames.set(role,Path.withoutDirectory(paths.get(role)));
            mode=paths.exists('player')||paths.exists('opponent')||paths.exists('gf')?'split':'shared';
            invalidate();status.text='Loaded audio from the selected song folder. Check BPM and vocal mode.';
        }catch(e:Dynamic)fail(e);
    }
    function chooseAudio(role:String):Void {
        if(!idle())return;
        pending=role;importBusy=true;
        #if android
        requestId='generator-'+Std.string(Date.now().getTime())+'-'+Std.string(++requestSequence);
        try pickAudio(requestId) catch(e:Dynamic){cancelNativeRequest();importBusy=false;fail(e);}
        #else
        releaseFile();file=new FileReference();
        file.addEventListener(Event.SELECT,onSelected);file.addEventListener(Event.COMPLETE,onLoaded);
        file.addEventListener(Event.CANCEL,onCancelled);file.addEventListener(IOErrorEvent.IO_ERROR,onFileError);
        try {if(!file.browse([new FileFilter('Ogg Vorbis audio','*.ogg')])){importBusy=false;releaseFile();}}
        catch(e:Dynamic){importBusy=false;releaseFile();fail(e);}
        #end
    }
    function onSelected(_:Event):Void {
        if(file.size>64*1024*1024){importBusy=false;releaseFile();fail('Each compressed OGG file must be at most 64 MiB.');return;}
        try file.load() catch(e:Dynamic){importBusy=false;releaseFile();fail(e);}
    }
    function onLoaded(_:Event):Void {
        importBusy=false;
        try {
            var bytes:Bytes=file.data;OggVorbisInfo.inspect(bytes);
            var directory=Path.join([Paths.mods(),'.serein-generator-imports']);sys.FileSystem.createDirectory(directory);
            var path=Path.join([directory,Std.string(Date.now().getTime())+'-'+tempFiles.length+'-'+pending+'.ogg']);
            sys.io.File.saveBytes(path,bytes);tempFiles.push(path);acceptAudio(pending,path,file.name);
        }catch(e:Dynamic)fail(e);
        releaseFile();
    }
    function acceptAudio(role:String,path:String,name:String):Void {
        paths.set(role,path);displayNames.set(role,name);invalidate();status.text='Loaded '+role+'. Choose the remaining audio, then Generate chart.';
    }
    function onCancelled(_:Event):Void {importBusy=false;releaseFile();status.text='File selection cancelled.';}
    function onFileError(e:IOErrorEvent):Void {importBusy=false;releaseFile();fail(e.text);}
    function releaseFile():Void {
        if(file==null)return;
        file.removeEventListener(Event.SELECT,onSelected);file.removeEventListener(Event.COMPLETE,onLoaded);
        file.removeEventListener(Event.CANCEL,onCancelled);file.removeEventListener(IOErrorEvent.IO_ERROR,onFileError);file=null;
    }
    function currentConfig():GeneratorConfig {
        return {songName:nameInput.text,autoBpm:autoBpm,bpm:Std.parseFloat(bpmInput.text),speed:Std.parseFloat(speedInput.text),
            offsetMs:Std.parseFloat(offsetInput.text),grid:grid,difficulty:difficulty,sensitivity:sensitivity,sustains:sustains,sharedMode:sharedMode};
    }
    function generate():Void {
        if(!idle())return;
        try {
            var config=currentConfig();ChartGenerator.validate(config);
            if(!paths.exists('inst'))throw 'Load Inst.ogg first.';
            if(mode=='shared'&&!paths.exists('shared'))throw 'Shared mode needs Vocals.ogg.';
            if(mode=='split'&&(!paths.exists('player')||!paths.exists('opponent')))throw 'Split mode needs BF and Opponent vocals; GF is optional.';
            stopPreview();result=null;saved=null;
            generatedPaths=['inst'=>paths.get('inst')];
            for(role in (mode=='shared'?['shared']:['player','opponent','gf']))if(paths.exists(role))generatedPaths.set(role,paths.get(role));
            job=new SongGeneratorJob(config,generatedPaths.copy());
            for(field in [nameInput,bpmInput,offsetInput,speedInput])field.active=false;
            PsychUIInputText.focusOn=null;
            status.text='Analyzing the complete audio. You can cancel.';summary.text='BPM '+config.bpm+' | '+['Easy','Normal','Hard'][difficulty]+' | snap 1/'+grid;
        }catch(e:Dynamic)fail(e);
    }
    function cancelGeneration():Void {if(job!=null){job.cancel();status.text='Cancelling after the current audio operation...';}}
    function completeGeneration():Void {
        var snapshot=job.snapshot();
        progressFill.scale.x=Math.max(1,1224*snapshot.progress);progressFill.updateHitbox();status.text=snapshot.message;
        if(!snapshot.done)return;
        job=null;
        #if !android
        for(field in [nameInput,bpmInput,offsetInput,speedInput])field.active=true;
        #end
        if(snapshot.error!=null){fail(snapshot.error);return;}
        result=snapshot.result;
        status.text='Generated '+result.noteCount+' notes at '+result.song.bpm+' BPM. Review the draft before saving.';
        var count=function(role:String):Int return result.counts.exists(role)?result.counts.get(role):0;
        summary.text='BF '+count('player')+'  |  Opponent '+count('opponent')+'  |  GF '+count('gf')+'  |  '+Math.round(result.durationMs/1000)+' seconds';
        if(result.warnings.length>0)summary.text+='  |  '+result.warnings[0];
        drawTimeline();
    }
    function drawTimeline():Void {
        timeline.pixels.fillRect(timeline.pixels.rect,0xFF202027);
        if(result!=null)for(section in (cast result.song.notes:Array<Dynamic>))for(note in (cast section.sectionNotes:Array<Dynamic>)) {
            var role=note[1]<4?2:note[1]<8?0:1;
            var x=Std.int(FlxMath.bound((note[0]-result.song.offset)/result.durationMs*1223,0,1223));
            var width=Std.int(Math.max(2,Math.min(1224-x,note[2]/result.durationMs*1224)));
            timeline.pixels.fillRect(new openfl.geom.Rectangle(x,role*27+7,width,13),[0xFFFF687F,0xFFFFC46B,0xFF68C7FF][role]);
        }
        timeline.dirty=true;
    }
    function togglePreview():Void {
        try {
            if(preview.length==0) {
                for(role in ['inst','shared','player','opponent','gf'])if(generatedPaths.exists(role)) {
                    var sound=Paths.songAudioFromPath(generatedPaths.get(role));if(sound==null)throw 'Audio unavailable for preview: '+role;
                    var channel=new FlxSound().loadEmbedded(sound);channel.autoDestroy=false;channel.volume=0.8;
                    FlxG.sound.list.add(channel);preview.push(channel);
                }
            }
            if(preview.length==0)return;
            if(preview[0].playing)for(channel in preview)channel.pause();
            else {
                var position=preview[0].time>=preview[0].length-1?0:preview[0].time;
                for(channel in preview)if(position<channel.length)channel.play(true,position);
            }
        }catch(e:Dynamic){stopPreview();fail(e);}
    }
    function stopPreview():Void {
        for(channel in preview){channel.stop();FlxG.sound.list.remove(channel,true);channel.destroy();}preview=[];
        if(playhead!=null)playhead.visible=false;
    }
    function saveSong():Void {
        if(!idle()||result==null)return;
        try {
            if(saved==null) {
                var mod=Mods.currentModDirectory;
                if(mod!=null&&(mod.indexOf('/')>=0||mod.indexOf('\\')>=0||mod=='..'))throw 'Invalid selected mod directory.';
                var root=mod==null||mod.length==0?Paths.mods():Path.join([Paths.mods(),mod]);
                saved=GeneratedSongWriter.save(root,result,generatedPaths,SongGeneratorJob.readBytes);
            }
            status.text='Saved new song: '+saved.name+' ('+saved.difficulty+').';
            summary.text=saved.chartPath;
        }catch(e:Dynamic)fail(e);
    }
    function openInEditor():Void {
        saveSong();if(saved==null)return;
        stopPreview();PlayState.SONG=cast result.song;Song.chartPath=saved.chartPath;
        backend.NativeSong.clear();PlayState.customAudioPath=null;Song.loadedSongName=saved.name;
        Difficulty.list=[saved.difficulty];PlayState.storyDifficulty=0;PlayState.isStoryMode=false;
        Conductor.songPosition=0;leaving=true;
        LoadingState.loadAndSwitchState(new ChartingState(),false);
    }
    function leave():Void {
        if(leaving||importBusy)return;
        if(job!=null){cancelGeneration();return;}
        if(result!=null&&saved==null&&result.noteCount>0) {
            openSubState(new Prompt('Discard this generated draft?\nChoose Cancel to save or edit it first.',finishLeave));return;
        }
        finishLeave();
    }
    function finishLeave():Void {
        leaving=true;stopPreview();
        if(returnSong!=null) {
            PlayState.SONG=returnSong;Song.chartPath=returnChartPath;
            Conductor.songPosition=Math.isFinite(returnPosition)?returnPosition:0;
            MusicBeatState.switchState(new ChartingState(false));
        }else MusicBeatState.switchState(new MasterEditorMenu());
    }
    function fail(error:Dynamic):Void {status.text='Error: '+Std.string(error);}
    override function update(elapsed:Float):Void {
        super.update(elapsed);
        if(subState!=null||leaving)return;
        if(job!=null)completeGeneration();
        #if android
        if(importBusy) {
            var response:String=requestId==null?null:takeResult(requestId);
            if(response!=null&&response.length>0) {
                importBusy=false;requestId=null;
                try {
                    var value:Dynamic=Json.parse(response);
                    if(value.cancelled==true)status.text='Selection cancelled.';
                    else if(value.error!=null)fail(value.error);
                    else if(pending.startsWith('edit-')) {
                        var field=switch(pending){case 'edit-name':nameInput;case 'edit-bpm':bpmInput;case 'edit-offset':offsetInput;default:speedInput;};
                        field.text=Std.string(value.text);invalidate();
                    }else {
                        var path:String=value.path;tempFiles.push(path);OggVorbisInfo.inspect(SongGeneratorJob.readBytes(path));
                        acceptAudio(pending,path,value.name!=null?Std.string(value.name):pending+'.ogg');
                    }
                }catch(e:Dynamic)fail(e);
            }
        }
        #end
        if(controls.BACK) {
            if(PsychUIInputText.focusOn!=null)PsychUIInputText.focusOn=null;else leave();
            return;
        }
        if(FlxG.keys.justPressed.TAB&&PsychUIInputText.focusOn==null) {
            for(_ in 0...buttons.length) {keyboardFocus=(keyboardFocus+1)%buttons.length;if(buttons[keyboardFocus].shown()&&buttons[keyboardFocus].enabled())break;}
        }
        if(controls.ACCEPT&&PsychUIInputText.focusOn==null&&keyboardFocus>=0) {
            var b=buttons[keyboardFocus];if(b.shown()&&b.enabled())b.run();
        }
        #if mobile
        for(touch in FlxG.touches.list)if(touch.justPressed&&!mobile.backend.MobileControls.ownsMenuTouch(touch)) {
            var p=touch.getScreenPosition(FlxG.camera);activate(p.x,p.y);p.put();break;
        }
        #else
        if(FlxG.mouse.justPressed){var p=FlxG.mouse.getScreenPosition(FlxG.camera);activate(p.x,p.y);p.put();}
        #end
        if(preview.length>0&&result!=null) {
            playhead.visible=true;playhead.x=28+FlxMath.bound(preview[0].time/result.durationMs,0,1)*1223;
            if(preview[0].time>=preview[0].length-1)for(channel in preview)channel.pause();
        }
        refresh();
    }
    function activate(x:Float,y:Float):Void {
        if(importBusy)return;
        for(i in 0...buttons.length) {
            var b=buttons[i];if(b.shown()&&b.enabled()&&x>=b.bg.x&&x<b.bg.x+b.bg.width&&y>=b.bg.y&&y<b.bg.y+b.bg.height) {
                PsychUIInputText.focusOn=null;keyboardFocus=i;b.run();return;
            }
        }
        #if android
        if(idle()) {
            var fields=[nameInput,bpmInput,offsetInput,speedInput],names=['name','bpm','offset','speed'];
            for(i in 0...fields.length) {
                var field=fields[i];if(x>=field.x&&x<field.x+field.width&&y>=field.y&&y<field.y+field.height) {
                    pending='edit-'+names[i];importBusy=true;
                    requestId='generator-'+Std.string(Date.now().getTime())+'-'+Std.string(++requestSequence);
                    try editText('Song '+names[i],field.text,requestId) catch(e:Dynamic){cancelNativeRequest();importBusy=false;fail(e);}return;
                }
            }
        }
        #end
        if(preview.length>0&&result!=null&&x>=28&&x<1252&&y>=478&&y<560) {
            var time=(x-28)/1224*result.durationMs,playing=preview[0].playing;
            backend.SongAudioPlayback.sync(preview,time,playing);
        }
    }
    #if android
    function cancelNativeRequest():Void {
        if(requestId!=null&&cancelRequest!=null)try cancelRequest(requestId) catch(_:Dynamic){}
        requestId=null;
    }
    #end
    override function destroy():Void {
        #if android
        cancelNativeRequest();
        #end
        if(job!=null)job.cancel();releaseFile();stopPreview();
        for(path in tempFiles)try {if(sys.FileSystem.exists(path))sys.FileSystem.deleteFile(path);}catch(_:Dynamic){}
        PsychUIInputText.focusOn=null;FlxG.mouse.visible=false;ClientPrefs.toggleVolumeKeys(true);super.destroy();
    }
}
