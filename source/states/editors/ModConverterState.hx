package states.editors;

import haxe.io.Path;
import haxe.Json;
import backend.WeekData;
import sys.FileSystem;
import sys.thread.Deque;
import sys.thread.Thread;
import serein.converter.ModConverter;
import serein.converter.ModConverter.ModPlan;
import serein.converter.ModArchive;

/** Offline campaign import and mod export. The selected source is read-only. */
class ModConverterState extends MusicBeatState {
    var status:FlxText;
    var report:FlxText;
    var lines:Array<String>=[];
    var scroll=0;
    var busy=false;
    var plan:ModPlan;
    var work:String;
    var installId:String;
    var results=new Deque<Dynamic>();
    var buttons:Array<{x:Float,y:Float,run:Void->Void}>=[];
    var touchStart:Float=0;
    var picker:lime.ui.FileDialog;
    #if android
    var openZip:Dynamic;
    var takeResult:Dynamic;
    var saveZip:Dynamic;
    var picking=false;
    #end
    override function create():Void {
        FlxG.camera.bgColor=0xFF12121B;FlxG.mouse.visible=true;
        add(new FlxSprite(0,0).makeGraphic(8,FlxG.height,0xFFE9537C));
        label(28,22,FlxG.width-56,'SEREIN / MOD CONVERTER',28);
        label(28,66,FlxG.width-56,'V-Slice installations, mods and chart packages > Serein',17);
        button(28,114,'Open ZIP / FNFC',chooseZip);
        #if desktop button(28,174,'Open folder',chooseFolder); #end
        #if MODS_ALLOWED
        button(28,234,'Install campaign',installCampaign);
        #end
        button(28,294,'Export mod ZIP',exportZip);
        button(28,354,'Chart converter',()->{if(!busy)MusicBeatState.switchState(new ChartConverterState());});
        button(28,414,'Back',leave);
        status=label(260,112,FlxG.width-288,'Choose a mod ZIP, FNFC or extracted asset folder.',19);
        report=label(260,180,FlxG.width-288,'',17);
        label(260,FlxG.height-42,FlxG.width-288,'Report: wheel / up-down / swipe. Full details are included in the exported ZIP.',14);
        show(['Imports charts, matching metadata and song variations.','Copies images, audio, fonts, video and shaders.',
            'Converts Sparrow and Animate characters, stages and levels.','Preserves unsupported scripts outside active script folders.',
            'Reports source file, line and PC/Android port requirements.','','Original input is never changed. No gallery upload or server is used.']);
        #if android
        openZip=lime.system.JNI.createStaticMethod('com/blufffustian/psychmoon106/ChartFileActivity','openZip','()V');
        takeResult=lime.system.JNI.createStaticMethod('com/blufffustian/psychmoon106/ChartFileActivity','takeResult','()Ljava/lang/String;');
        saveZip=lime.system.JNI.createStaticMethod('com/blufffustian/psychmoon106/ChartFileActivity','saveZip','(Ljava/lang/String;)V');
        #end
        super.create();backend.Startup.mark('Mod Converter ready');
    }
    function label(x:Float,y:Float,w:Float,value:String,size:Int):FlxText {
        var t=new FlxText(x,y,w,value,size);t.setFormat(Paths.font('vcr.ttf'),size,FlxColor.WHITE,LEFT);t.scrollFactor.set();add(t);return t;
    }
    function button(x:Float,y:Float,value:String,run:Void->Void):Void {
        add(new FlxSprite(x,y).makeGraphic(206,48,0xFF333343));label(x+10,y+12,186,value,18);buttons.push({x:x,y:y,run:run});
    }
    function show(value:Array<String>):Void {lines=value;scroll=0;drawReport();}
    function drawReport():Void {
        var count=Std.int((FlxG.height-240)/22);scroll=Std.int(Math.max(0,Math.min(scroll,Math.max(0,lines.length-count))));
        report.text=lines.slice(scroll,scroll+count).join('\n');
    }
    function chooseZip():Void {
        if(busy)return;
        #if android
        busy=picking=true;try openZip() catch(e:Dynamic){busy=picking=false;status.text=Std.string(e);}
        #else
        dialog(lime.ui.FileDialogType.OPEN,null,'Open a V-Slice ZIP or FNFC',path->analyze(path,true));
        #end
    }
    #if desktop
    function chooseFolder():Void {if(!busy)dialog(lime.ui.FileDialogType.OPEN_DIRECTORY,null,'Select one V-Slice asset folder',path->analyze(path,false));}
    #end
    function dialog(type:lime.ui.FileDialogType,filter:String,title:String,selected:String->Void):Void {
        busy=true;picker=new lime.ui.FileDialog();
        picker.onSelect.add(path->{busy=false;picker=null;selected(path);});
        picker.onCancel.add(()->{busy=false;picker=null;status.text='File selection cancelled.';});
        try picker.browse(type,filter,null,title) catch(e:Dynamic){busy=false;picker=null;status.text='Error: '+Std.string(e);}
    }
    function analyze(path:String,zip:Bool,?displayName:String,temporary:Bool=false):Void {
        if(busy)return;busy=true;plan=null;status.text='Analyzing mod files...';
        final id = ModArchive.createImportId();
        installId = id;
        var base = #if android lime.system.System.applicationStorageDirectory #else Sys.getEnv('TEMP') #end;
        if (base == null || base == '') base = Sys.getCwd();
        do work=Path.join([base,'serein-converter-'+Std.string(Date.now().getTime())+'-'+Std.random(1000000)]) while(FileSystem.exists(work));
        FileSystem.createDirectory(work);
        Thread.create(()->{
            try {
                var name=displayName==null?path:displayName;
                var chartPackage=zip && Path.extension(name).toLowerCase()=='fnfc';
                var root=path;
                if(zip) {
                    root=Path.join([work,'input']);
                    ModArchive.extract(path,root,!chartPackage);
                }
                results.add({kind:'analysis',plan:ModConverter.scan(root,chartPackage,id)});
            } catch(e:Dynamic)results.add({kind:'error',message:Std.string(e)});
            if (temporary && FileSystem.exists(path)) {
                try FileSystem.deleteFile(path) catch (_:Dynamic) {}
            }
        });
    }
    #if MODS_ALLOWED
    function installCampaign():Void {
        if (busy) return;
        if (plan == null) { status.text = 'Analyze a campaign first.'; return; }
        if (plan.report.storyWeeks == 0) { status.text = 'No playable Story weeks. Use Export mod ZIP for individual charts.'; return; }
        if (plan.report.incompleteStoryWeeks > 0) { status.text = 'Some Story weeks are incomplete. Review the report before installing.'; return; }
        busy = true;
        status.text = 'Installing in assets/campaigns...';
        var root = Paths.getCampaignsRoot();
        var id = installId;
        var files = plan.outputs;
        Thread.create(() -> {
            try {
                ModArchive.install(root, id, files);
                results.add({kind:'installed'});
            } catch (error:Dynamic) results.add({kind:'error', message:Std.string(error)});
        });
    }
    #end
    function exportZip():Void {
        if(busy)return;if(plan==null){status.text='Analyze a mod first.';return;}
        #if android
        writeZip(Path.join([work,'Serein-converted-mod.zip']));
        #else
        dialog(lime.ui.FileDialogType.SAVE,'zip','Save Serein mod ZIP',path->writeZip(path.toLowerCase().endsWith('.zip')?path:path+'.zip'));
        #end
    }
    function writeZip(path:String):Void {
        busy=true;status.text='Writing mod ZIP...';var files=plan.outputs;
        Thread.create(()->{try {ModArchive.writeZip(path,files);results.add({kind:'export',path:path});}
            catch(e:Dynamic)results.add({kind:'error',message:Std.string(e)});});
    }
    function leave():Void {if(!busy)MusicBeatState.switchState(new MasterEditorMenu());}
    override function update(elapsed:Float):Void {
        super.update(elapsed);
        var value:Dynamic=results.pop(false);
        if(value!=null) {
            busy=false;
            switch(value.kind) {
                case 'analysis':
                    plan=value.plan;var r=plan.report;
                    var text=['Mod: '+plan.name,'Chart parser: '+r.chartParser+' / achievements: '+r.achievements,'Songs: '+r.songs+' / charts: '+r.charts+' / notes: '+r.notes,
                        'Characters: '+r.characters+' / stages: '+r.stages+' / Story weeks: '+r.storyWeeks+' / incomplete: '+r.incompleteStoryWeeks,
                        'Freeplay mixes: Pico '+r.picoMixes+' / BF '+r.bfMixes+' / Erect '+r.erectMixes,
                        'Missing audio: '+r.chartOnlySongs+' / cutscenes: '+(r.intros+r.endings)+' / ASTC textures: '+r.compressedTextures,
                        'Resources: '+r.assets+' / scripts needing a port: '+r.manualScripts,
                        'Unmapped events: '+r.unmappedEvents+' / errors: '+r.errors.length,'','Errors and warnings:'];
                    for(e in (cast r.errors:Array<Dynamic>))text.push(('ERROR '+e.file+': '+e.message).substr(0,112));
                    for(w in (cast r.warnings:Array<Dynamic>))text.push((w.file+': '+w.message).substr(0,112));
                    show(text);status.text=r.requiresManualPort?'Review the report before installing or exporting.':'Analysis complete. Install the campaign or export the mod.';
                #if MODS_ALLOWED
                case 'installed':
                    WeekData.clearCache();
                    #if (MODS_ALLOWED && ACHIEVEMENTS_ALLOWED)
                    backend.Achievements.reloadList();
                    #end
                    status.text = 'Installed in assets/campaigns. Open Story Mode or Freeplay.';
                #end
                case 'export':
                    #if android
                    busy=picking=true;try saveZip(value.path)catch(e:Dynamic){busy=picking=false;status.text='Export error: '+Std.string(e);}
                    #else status.text='Saved ZIP: '+value.path; #end
                case 'error':status.text='Error: '+value.message;
            }
        }
        #if android
        if(picking) {
            var raw:String=takeResult();if(raw!=null&&raw!='') {
                busy=picking=false;try {var response:Dynamic=Json.parse(raw);
                    if(response.error!=null)status.text='Error: '+response.error;
                    else if(response.cancelled==true)status.text='File selection cancelled.';
                    else if(response.saved==true)status.text='Converted mod ZIP saved.';
                    else if(response.path!=null)analyze(response.path,true,response.name,response.temporary==true);
                    else status.text='The file picker returned no file.';
                }catch(e:Dynamic)status.text='Error: '+Std.string(e);
            }
        }
        #end
        if(controls.BACK)leave();if(controls.UI_DOWN_P){scroll++;drawReport();}if(controls.UI_UP_P){scroll--;drawReport();}
        #if mobile
        for(t in FlxG.touches.list){var p=t.getScreenPosition(FlxG.camera);if(t.justPressed){touchStart=p.y;activate(p.x,p.y);}
            if(t.justReleased&&p.x>250&&Math.abs(touchStart-p.y)>20){scroll+=Std.int((touchStart-p.y)/22);drawReport();}p.put();}
        #else
        if(FlxG.mouse.justPressed){var p=FlxG.mouse.getScreenPosition(FlxG.camera);activate(p.x,p.y);p.put();}
        if(FlxG.mouse.wheel!=0){scroll-=FlxG.mouse.wheel*3;drawReport();}
        #end
    }
    function activate(x:Float,y:Float):Void {if(busy)return;for(b in buttons)if(x>=b.x&&x<b.x+206&&y>=b.y&&y<b.y+48){b.run();break;}}
    override function destroy():Void {FlxG.mouse.visible=false;super.destroy();}
}
