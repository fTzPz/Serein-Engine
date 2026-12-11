package states.editors;

import haxe.Json;
import haxe.io.Bytes;
import haxe.io.BytesOutput;
import haxe.zip.Writer;
import haxe.zip.Entry;
import lime.system.Clipboard;
import openfl.net.FileReference;
import openfl.net.FileFilter;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.utils.ByteArray;
import serein.converter.ChartConverter;
import serein.converter.ChartConverter.ConversionResult;

/** Explicit load -> analyze -> export flow, shared by mouse and touch. */
class ChartConverterState extends MusicBeatState {
    var chartText:String;
    var metaText:String;
    var result:ConversionResult;
    var targetIndex:Int = 0;
    final targets:Array<String> = ['Serein', 'Psych 0.6.3', 'Psych 0.7.3', 'Psych 1.0.4'];
    var status:FlxText;
    var report:FlxText;
    var target:FlxText;
    var lines:Array<String> = [];
    var scroll:Int = 0;
    var buttons:Array<{x:Float,y:Float,w:Int,h:Int,run:Void->Void}> = [];
    var file:FileReference;
    var busy:Bool = false;
    var pendingKind:String;
    var touchStart:Float = 0;
    #if android
    var openJson:Dynamic;
    var takeResult:Dynamic;
    var saveZip:Dynamic;
    #end

    override function create():Void {
        FlxG.camera.bgColor = 0xFF12121B;
        FlxG.mouse.visible = true;
        add(new FlxSprite(0,0).makeGraphic(8,FlxG.height,0xFFE9537C));
        label(28,22,FlxG.width-56,'SEREIN / CHART CONVERTER',28);
        label(28,66,FlxG.width-56,'Psych + Codename + V-Slice  >  Serein / legacy Psych',17);
        var x:Float = 28, y:Float = 114;
        button(x,y,'Load chart JSON',() -> load(false));
        button(x,y+60,'Load metadata',() -> load(true));
        button(x,y+120,'Paste chart',() -> paste());
        button(x,y+180,'Analyze',() -> analyze());
        button(x,y+240,'Switch target',() -> { targetIndex=(targetIndex+1)%targets.length; refreshTarget(); });
        button(x,y+300,'Export ZIP',() -> exportZip());
        button(x,y+360,'Back',() -> leave());
        target = label(28,y+430,206,'',16); refreshTarget();
        status = label(260,112,FlxG.width-288,'Select a chart. V-Slice also needs matching metadata.',19);
        report = label(260,180,FlxG.width-288,'',17);
        label(260,FlxG.height-42,FlxG.width-288,'Scroll report: wheel / up-down / swipe. Original files are preserved.',14);
        setReport(['1. Load chart and optional metadata.','2. Analyze to check timing, lanes and events.',
            '3. Export all difficulties, source JSON and conversion report in one ZIP.',
            '', 'This converts chart data. Scripts, audio and custom stages require their own port.']);
        #if android
        openJson=lime.system.JNI.createStaticMethod('com/blufffustian/psychmoon106/ChartFileActivity','openJson','()V');
        takeResult=lime.system.JNI.createStaticMethod('com/blufffustian/psychmoon106/ChartFileActivity','takeResult','()Ljava/lang/String;');
        saveZip=lime.system.JNI.createStaticMethod('com/blufffustian/psychmoon106/ChartFileActivity','saveZip','(Ljava/lang/String;)V');
        #end
        super.create();
        backend.Startup.mark('Chart Converter ready');
    }

    function label(x:Float,y:Float,w:Float,text:String,size:Int):FlxText {
        var t=new FlxText(x,y,w,text,size); t.setFormat(Paths.font('vcr.ttf'),size,FlxColor.WHITE,LEFT);
        t.scrollFactor.set(); add(t); return t;
    }
    function button(x:Float,y:Float,text:String,run:Void->Void):Void {
        add(new FlxSprite(x,y).makeGraphic(206,48,0xFF333343));
        label(x+10,y+12,186,text,18); buttons.push({x:x,y:y,w:206,h:48,run:run});
    }
    function refreshTarget():Void { target.text='Target: '+targets[targetIndex]; }
    function setReport(value:Array<String>):Void { lines=value; scroll=0; drawReport(); }
    function drawReport():Void {
        var count=Std.int((FlxG.height-240)/22);
        scroll=Std.int(Math.max(0,Math.min(scroll,Math.max(0,lines.length-count))));
        report.text=lines.slice(scroll,scroll+count).join('\n');
    }
    function acceptText(text:String,isMeta:Bool):Void {
        // Validate before replacing a previously loaded file. Never retain an old conversion result.
        ChartConverter.parse(text);
        if (isMeta) metaText=text; else { chartText=text; metaText=null; }
        result=null;
        status.text=isMeta ? 'Metadata loaded. Analyze again.' : 'Chart loaded. Load metadata if needed, then Analyze.';
        setReport(['Chart: '+(chartText==null?'none':chartText.length+' characters'),
            'Metadata: '+(metaText==null?'none':metaText.length+' characters')]);
    }
    function paste():Void {
        try acceptText(Clipboard.text,false) catch(e:Dynamic) fail(e);
    }
    function load(isMeta:Bool):Void {
        if(busy) return;
        pendingKind=isMeta?'metadata':'chart'; busy=true;
        #if android
        try openJson() catch(e:Dynamic) { busy=false; fail(e); }
        #else
        releaseFile(); file=new FileReference();
        file.addEventListener(Event.SELECT,onSelected);
        file.addEventListener(Event.COMPLETE,onLoaded);
        file.addEventListener(Event.CANCEL,onCancelled);
        file.addEventListener(IOErrorEvent.IO_ERROR,onIOError);
        try { if(!file.browse([new FileFilter('JSON charts','*.json')])) {busy=false;releaseFile();} }
        catch(e:Dynamic) { busy=false;releaseFile();fail(e); }
        #end
    }
    function onSelected(_:Event):Void {
        if(file.size>64*1024*1024) {busy=false;releaseFile();fail('File exceeds 64 MiB.');return;}
        try file.load() catch(e:Dynamic) {busy=false;releaseFile();fail(e);}
    }
    function onLoaded(_:Event):Void {
        busy=false;
        try {var text=file.data.readUTFBytes(file.data.length);acceptText(text,pendingKind=='metadata');}
        catch(e:Dynamic) fail(e);
        releaseFile();
    }
    function onSaved(_:Event):Void {busy=false;status.text='Conversion ZIP saved.';releaseFile();}
    function onCancelled(_:Event):Void {busy=false;status.text='File selection cancelled.';releaseFile();}
    function onIOError(e:IOErrorEvent):Void {busy=false;releaseFile();fail(e.text);}
    function releaseFile():Void {
        if(file==null)return;
        file.removeEventListener(Event.SELECT,onSelected);file.removeEventListener(Event.COMPLETE,onLoaded);
        file.removeEventListener(Event.COMPLETE,onSaved);file.removeEventListener(Event.CANCEL,onCancelled);
        file.removeEventListener(IOErrorEvent.IO_ERROR,onIOError);file=null;
    }
    function analyze():Void {
        result=null;
        try {
            result=ChartConverter.convert(ChartConverter.parse(chartText),metaText==null?null:ChartConverter.parse(metaText));
            var names=[for(k in result.charts.keys()) k];names.sort(Reflect.compare);
            var text=['Detected: '+result.sourceFormat,'Difficulties: '+names.join(', '),'Notes: '+result.noteCount,
                'Unmapped events: '+result.unsupported.length,'','Warnings:'];
            for(w in result.warnings) text.push(w);
            setReport(text);status.text='Analysis complete. Review the report, then export.';
        } catch(e:Dynamic) fail(e);
    }
    function exportZip():Void {
        if(busy)return;
        if(result==null){fail('Analyze the loaded chart first.');return;}
        try {
            var entries=new List<Entry>(); var used=new Map<String,Bool>();
            function put(name:String,value:String):Void {
                if(used.exists(name))throw 'Duplicate output filename: '+name;
                used.set(name,true);var bytes=Bytes.ofString(value);
                entries.add({fileName:name,fileSize:bytes.length,fileTime:Date.now(),compressed:false,
                    dataSize:bytes.length,data:bytes,crc32:haxe.crypto.Crc32.make(bytes)});
            }
            var names=[for(k in result.charts.keys()) k];names.sort(Reflect.compare);
            for(diff in names) {
                var song=result.charts.get(diff);
                var suffix=diff=='normal'?'':'-'+ChartConverter.slug(diff);
                var folder=ChartConverter.slug(song.song);
                put('data/'+folder+'/'+folder+suffix+'.json',Json.stringify(ChartConverter.exportChart(song,targetIndex==1 || targetIndex==2),null,'  '));
            }
            put('source/chart.json',chartText);if(metaText!=null)put('source/metadata.json',metaText);
            put('unsupported-events.json',Json.stringify(result.unsupported,null,'  '));
            put('conversion-report.json',Json.stringify({sourceFormat:result.sourceFormat,target:targets[targetIndex],
                difficulties:names,noteCount:result.noteCount,warnings:result.warnings,unmappedEvents:result.unsupported.length,
                gameplayTested:false},null,'  '));
            var output=new BytesOutput();new Writer(output).write(entries);var bytes=output.getBytes();
            busy=true;
            #if android
            var path=haxe.io.Path.join([Sys.getCwd(),'.serein-converter-export.zip']);
            sys.io.File.saveBytes(path,bytes);pendingKind='save';saveZip(path);
            #else
            releaseFile();file=new FileReference();file.addEventListener(Event.COMPLETE,onSaved);
            file.addEventListener(Event.CANCEL,onCancelled);file.addEventListener(IOErrorEvent.IO_ERROR,onIOError);
            file.save(ByteArray.fromBytes(bytes),'Serein-converted-charts.zip');
            #end
        } catch(e:Dynamic) {busy=false;releaseFile();fail(e);}
    }
    function fail(e:Dynamic):Void {status.text='Error: '+Std.string(e);}
    function leave():Void {if(!busy)MusicBeatState.switchState(new MasterEditorMenu());}
    override function update(elapsed:Float):Void {
        super.update(elapsed);
        if(controls.BACK)leave();
        if(controls.UI_DOWN_P) {scroll++;drawReport();} if(controls.UI_UP_P){scroll--;drawReport();}
        #if mobile
        for(t in FlxG.touches.list) {
            var p=t.getScreenPosition(FlxG.camera);
            if(t.justPressed) {touchStart=p.y;activate(p.x,p.y);}
            if(t.justReleased && p.x>250 && Math.abs(p.y-touchStart)>20){scroll+=Std.int((touchStart-p.y)/22);drawReport();}
            p.put();
        }
        #else
        if(FlxG.mouse.justPressed) {var p=FlxG.mouse.getScreenPosition(FlxG.camera);activate(p.x,p.y);p.put();}
        if(FlxG.mouse.wheel!=0){scroll-=FlxG.mouse.wheel*3;drawReport();}
        #end
        #if android
        if(busy) {
            var response:String=takeResult();
            if(response!=null && response!='') {
                busy=false;
                try {
                    var value:Dynamic=Json.parse(response);
                    if(value.cancelled==true)status.text='File selection cancelled.';
                    else if(value.error!=null)fail(value.error);
                    else if(pendingKind=='save')status.text='Conversion ZIP saved.';
                    else acceptText(value.text,pendingKind=='metadata');
                } catch(e:Dynamic)fail(e);
            }
        }
        #end
    }
    function activate(x:Float,y:Float):Void {if(busy)return;for(b in buttons)if(x>=b.x&&x<b.x+b.w&&y>=b.y&&y<b.y+b.h){b.run();break;}}
    override function destroy():Void {releaseFile();FlxG.mouse.visible=false;super.destroy();}
}
