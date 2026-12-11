package states.editors;

import haxe.Json;
import haxe.io.Path;
import sys.FileSystem;
import sys.thread.Deque;
import sys.thread.Thread;
import serein.converter.CodenamePsychConverter;
import serein.converter.CodenamePsychConverter.CodenamePsychPlan;
import serein.converter.ModArchive;

/**
 * PC folder/ZIP and Android ZIP importer. Uses the same picker as the
 * existing Serein mod converter. Conversion is deliberately offline.
 */
class CodenamePsychConverterState extends MusicBeatState
{
    public var returnToOptions:Bool = false;
    public var returnToCodename:Bool = false;
    var status:FlxText;
    var report:FlxText;
    var version:FlxText;
    var scroll:Int=0;
    var lines:Array<String>=[];
    var busy:Bool=false;
    var choosing:Bool=false;
    var index:Int=0;
    var plan:CodenamePsychPlan;
    var work:String;
    var response=new Deque<Dynamic>();
    var buttons:Array<{x:Float,y:Float,run:Void->Void}>=[];
    var touchStart:Float=0;
    var picker:lime.ui.FileDialog;
    #if android
    var openZip:Dynamic;
    var takeResult:Dynamic;
    var saveZip:Dynamic;
    #end

    override function create():Void
    {
        FlxG.camera.bgColor=0xFF0A1529;
        FlxG.mouse.visible=true;
        add(new FlxSprite(0,0).makeGraphic(8,FlxG.height,0xFF68C5FF));
        label(28,21,FlxG.width-55,'SEREIN / CODENAME -> PSYCH',27,0xFFE5F4FF);
        label(28,67,FlxG.width-55,'MODPACK / CHARTS / AUDIO / SCRIPTS    •    PC + ANDROID',17,0xFF83D4FF);
        button(28,115,'Load ZIP',chooseZip);
        #if desktop
        button(28,177,'Load folder',chooseFolder);
        #end
        button(28,239,'Target version',()->{
            if(!busy) {index=(index+1)%CodenamePsychConverter.TARGETS.length;plan=null;refreshVersion();}
        });
        button(28,301,'Export ZIP',exportZip);
        button(28,363,'Chart converter',()->{if(!busy)MusicBeatState.switchState(new ChartConverterState());});
        button(28,425,'Back',leave);
        version=label(28,499,225,'',19,0xFF94D9FF);
        status=label(267,113,FlxG.width-293,'Select a Codename mod ZIP or folder.',19,0xFFF1F6FF);
        report=label(267,175,FlxG.width-293,'',17,0xFFC1D8F2);
        label(267,FlxG.height-41,FlxG.width-293,
            'Read report before installing. Unsafe scripts are kept inactive.',14,0xFF7FA4C6);
        drawLines(['Codename Engine  >  Psych Engine','',
            'Converts recognized 4-key strumLines charts and difficulty files.',
            'Copies OGG, sprites, sounds, music, fonts and videos.',
            'Only a tiny verified HScript subset is emitted as Lua.',
            'Unsupported scripts, stages, weeks, XML, shader code and events',
            'are preserved under _serein/ for manual porting.',
            'No output replaces your original mod.']);
        #if android
        openZip=lime.system.JNI.createStaticMethod('com/blufffustian/psychmoon106/ChartFileActivity','openZip','()V');
        takeResult=lime.system.JNI.createStaticMethod('com/blufffustian/psychmoon106/ChartFileActivity','takeResult','()Ljava/lang/String;');
        saveZip=lime.system.JNI.createStaticMethod('com/blufffustian/psychmoon106/ChartFileActivity','saveZip','(Ljava/lang/String;)V');
        #end
        refreshVersion();
        super.create();
    }

    function label(x:Float,y:Float,w:Float,value:String,size:Int,color:Int):FlxText
    {
        var t=new FlxText(x,y,w,value,size);
        t.setFormat(Paths.font('vcr.ttf'),size,color,LEFT);
        t.scrollFactor.set();add(t);return t;
    }
    function button(x:Float,y:Float,text:String,action:Void->Void):Void
    {
        add(new FlxSprite(x,y).makeGraphic(216,49,0xFF244A77));
        label(x+10,y+12,203,text,18,0xFFE5F4FF);
        buttons.push({x:x,y:y,run:action});
    }
    function refreshVersion():Void
    {
        version.text='Psych '+CodenamePsychConverter.TARGETS[index];
        if(status!=null && plan==null)status.text='Target: '+version.text+'  /  select ZIP or folder.';
    }
    function drawLines(items:Array<String>):Void {lines=items;scroll=0;drawReport();}
    function drawReport():Void
    {
        var count=Std.int((FlxG.height-252)/22);
        scroll=Std.int(Math.max(0,Math.min(scroll,Math.max(0,lines.length-count))));
        report.text=lines.slice(scroll,scroll+count).join('\n');
    }
    function chooseZip():Void
    {
        if(busy)return;
        #if android
        busy=choosing=true;
        try openZip() catch(e:Dynamic){busy=choosing=false;status.text='Picker error: '+Std.string(e);}
        #else
        dialog(lime.ui.FileDialogType.OPEN,'zip','Open Codename mod ZIP',p->analyze(p,true));
        #end
    }
    #if desktop
    function chooseFolder():Void
    {
        if(!busy)dialog(lime.ui.FileDialogType.OPEN_DIRECTORY,null,'Open Codename mod directory',p->analyze(p,false));
    }
    #end
    function dialog(type:lime.ui.FileDialogType,filter:String,title:String,selected:String->Void):Void
    {
        busy=true;
        picker=new lime.ui.FileDialog();
        picker.onSelect.add(path->{busy=false;picker=null;selected(path);});
        picker.onCancel.add(()->{busy=false;picker=null;status.text='Cancelled.';});
        try picker.browse(type,filter,null,title)
        catch(e:Dynamic){busy=false;picker=null;status.text='Picker error: '+Std.string(e);}
    }
    function analyze(path:String,isZip:Bool):Void
    {
        if(busy)return;
        busy=true;plan=null;status.text='Reading chart and mod files...';
        var base=Sys.getEnv('TEMP');
        if(base==null||base=='')base=Sys.getCwd();
        do work=Path.join([base,'serein-codename-psych-'+Std.string(Date.now().getTime())+'-'+Std.random(1000000)])
            while(FileSystem.exists(work));
        FileSystem.createDirectory(work);
        var selectedVersion=CodenamePsychConverter.TARGETS[index];
        Thread.create(()->{
            try {
                var folder=path;
                if(isZip) {folder=Path.join([work,'input']);ModArchive.extract(path,folder);}
                response.add({kind:'scan',plan:CodenamePsychConverter.scan(folder,selectedVersion)});
            } catch(e:Dynamic)response.add({kind:'error',message:Std.string(e)});
        });
    }
    function exportZip():Void
    {
        if(busy)return;
        if(plan==null){status.text='Analyze a Codename mod first.';return;}
        #if android
        writeZip(Path.join([work,'Codename-to-Psych-'+CodenamePsychConverter.TARGETS[index]+'.zip']));
        #else
        dialog(lime.ui.FileDialogType.SAVE,'zip','Save converted Psych mod',p->
            writeZip(StringTools.endsWith(p.toLowerCase(),'.zip')?p:p+'.zip'));
        #end
    }
    function writeZip(path:String):Void
    {
        busy=true;status.text='Writing converted ZIP...';
        var files=plan.outputs;
        Thread.create(()->{
            try {ModArchive.writeZip(path,files);response.add({kind:'saved',path:path});}
            catch(e:Dynamic)response.add({kind:'error',message:Std.string(e)});
        });
    }
    function leave():Void
    {
        if (busy) return;
        if (returnToOptions) MusicBeatState.switchState(new states.SereinOptionsState());
        else if (returnToCodename) MusicBeatState.switchState(new states.SereinCodenameState());
        else MusicBeatState.switchState(new MasterEditorMenu());
    }
    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        var item:Dynamic=response.pop(false);
        if(item!=null)
        {
            busy=false;
            switch(item.kind)
            {
                case 'scan':
                    plan=item.plan;
                    var r=plan.report;
                    var details=['Target: Psych '+r.psychVersion,
                        'Charts: '+r.charts+' / notes: '+r.notes+' / copied assets: '+r.assets,
                        'Lua safe subset: '+r.scriptsAutoPorted+' / manual scripts: '+r.scriptsNeedingReview,
                        'Unsupported events: '+r.unmappedEvents+' / chart errors: '+r.errors.length,'','Warnings:'];
                    for(e in (cast r.errors:Array<Dynamic>))details.push(('ERROR '+e.file+': '+e.message).substr(0,110));
                    for(w in (cast r.warnings:Array<Dynamic>))details.push((w.file+': '+w.message).substr(0,110));
                    drawLines(details);
                    status.text='Analysis complete. Review warnings, then export ZIP.';
                case 'saved':
                    #if android
                    busy=choosing=true;
                    try saveZip(item.path)catch(e:Dynamic){busy=choosing=false;status.text='Export error: '+Std.string(e);}
                    #else
                    status.text='Saved: '+item.path;
                    #end
                case 'error':status.text='Error: '+item.message;
            }
        }
        #if android
        if(choosing)
        {
            var raw:String=takeResult();
            if(raw!=null&&raw!='')
            {
                busy=choosing=false;
                try {
                    var data:Dynamic=Json.parse(raw);
                    if(data.error!=null)status.text='Error: '+data.error;
                    else if(data.cancelled==true)status.text='Cancelled.';
                    else if(data.path!=null)analyze(data.path,true);
                    else status.text='Psych conversion ZIP saved.';
                } catch(e:Dynamic) status.text='Error: '+Std.string(e);
            }
        }
        #end
        if(controls.BACK)leave();
        if(controls.UI_DOWN_P){scroll++;drawReport();}
        if(controls.UI_UP_P){scroll--;drawReport();}
        #if mobile
        for(touch in FlxG.touches.list)
        {
            var point=touch.getScreenPosition(FlxG.camera);
            if(touch.justPressed){touchStart=point.y;activate(point.x,point.y);}
            if(touch.justReleased&&point.x>250&&Math.abs(touchStart-point.y)>20){
                scroll+=Std.int((touchStart-point.y)/22);drawReport();
            }
            point.put();
        }
        #else
        if(FlxG.mouse.justPressed){
            var point=FlxG.mouse.getScreenPosition(FlxG.camera);
            activate(point.x,point.y);point.put();
        }
        if(FlxG.mouse.wheel!=0){scroll-=FlxG.mouse.wheel*3;drawReport();}
        #end
    }
    function activate(x:Float,y:Float):Void
    {
        if(busy)return;
        for(b in buttons)if(x>=b.x&&x<b.x+216&&y>=b.y&&y<b.y+49){b.run();break;}
    }
    override function destroy():Void {FlxG.mouse.visible=false;super.destroy();}
}
