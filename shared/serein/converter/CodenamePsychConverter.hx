package serein.converter;

import haxe.Json;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
import serein.converter.ChartConverter;
import serein.converter.ModArchive;
import serein.converter.ModArchive.ModOutput;
using StringTools;

typedef CodenamePsychPlan = {
    var root:String;
    var outputs:Array<ModOutput>;
    var report:Dynamic;
}

/** Offline modpack conversion with per-file disposition and explicit target Psych profile. */
class CodenamePsychConverter
{
    public static var TARGETS(default,null):Array<String> = ['0.6.3', '0.7.3', '1.0.4'];

    public static function scan(selected:String, target:String):CodenamePsychPlan
    {
        if (!TARGETS.contains(target)) throw 'Unsupported Psych version: '+target;
        selected=Path.normalize(FileSystem.fullPath(selected));
        var all=ModArchive.files(selected);
        var chartPattern=~/^((?:.*\/)?)songs\/([^\/]+)\/charts\/([^\/]+)\.json$/;
        var roots=new Map<String,Bool>();
        for(p in all) if(chartPattern.match(p)) roots.set(chartPattern.matched(1),true);
        var candidates=[for(k in roots.keys())k];
        if(candidates.length!=1)
            throw candidates.length==0?'No Codename songs/<song>/charts/*.json found.':'Several mod roots found. Select one.';
        var prefix=candidates[0],root=Path.normalize(Path.join([selected,prefix]));
        var paths=[for(p in all) if(p.startsWith(prefix))p.substr(prefix.length)];
        var index=new Map<String,String>();
        for(p in paths) {
            var key=p.toLowerCase();
            if(index.exists(key))throw 'Duplicate path ignoring case: '+p;
            index.set(key,p);
        }
        var outputs:Array<ModOutput>=[], used=new Map<String,Bool>();
        var dispositions=new Map<String,Dynamic>();
        var warnings:Array<Dynamic>=[],errors:Array<Dynamic>=[],manualScripts:Array<Dynamic>=[];
        var unsupportedEvents:Array<Dynamic>=[],fileReports:Array<Dynamic>=[];
        var songs=new Map<String,Bool>(),charts=0,notes=0,assets=0,scriptCount=0;
        function full(p:String):String return Path.join([root,p]);
        function lookup(p:String):String return index.get(p.toLowerCase());
        function put(path:String,source:Null<String>,value:Null<String>):Void {
            path=ModArchive.safe(path);
            var key=path.toLowerCase();
            if(used.exists(key))throw 'Output collision: '+path;
            used.set(key,true);outputs.push({path:path,source:source,text:value});
        }
        function json(path:String,obj:Dynamic):Void put(path,null,Json.stringify(obj,null,'  '));
        function preserved(p:String,kind:String):Void {
            var output='_serein/'+kind+'/'+p;
            put(output,full(p),null);
            dispositions.set(p,{source:p,status:'preserved',output:output});
        }
        function warning(p:String,value:String):Void warnings.push({file:p,message:value});
        function metadata(song:String,diff:String):Dynamic {
            var common=lookup('songs/'+song+'/meta.json');
            var variant=lookup('songs/'+song+'/meta-'+diff+'.json');
            var value:Dynamic=common==null?{}:ChartConverter.parse(File.getContent(full(common)));
            if(variant!=null) {
                var specific=ChartConverter.parse(File.getContent(full(variant)));
                for(key in Reflect.fields(specific))Reflect.setField(value,key,Reflect.field(specific,key));
            }
            return value;
        }

        for(p in paths) if(chartPattern.match(p) && chartPattern.matched(1)=='') {
            var sourceSong=chartPattern.matched(2),sourceDiff=chartPattern.matched(3);
            var song=ChartConverter.slug(sourceSong),diff=ChartConverter.slug(sourceDiff);
            try {
                var raw=ChartConverter.parse(File.getContent(full(p)));
                if(ChartConverter.detect(raw)!='Codename')throw 'Expected Codename strumLines JSON.';
                var result=ChartConverter.convert(raw,metadata(sourceSong,sourceDiff));
                var chart:Dynamic=result.charts.get('normal');
                if(chart==null)throw 'Converted chart is missing.';
                chart.song=song;
                // Map the documented Codename Change Character event only where
                // a single main character is replaced. Keep all custom HScript inactive.
                var unmapped:Array<Dynamic>=[];
                for(event in result.unsupported) {
                    var parameters:Array<Dynamic>=Std.isOfType(event.params,Array)?cast event.params:[];
                    if(event.name=='Change Character' && parameters.length>=3) {
                        var role=Std.parseInt(Std.string(parameters[0]));
                        var slot=Std.parseInt(Std.string(parameters[1]));
                        var character=Std.string(parameters[2]);
                        if(role!=null && role>=0 && role<=2 && slot==0 &&
                            character!='null' && character!='') {
                            var actor=role==0?'dad':role==1?'bf':'gf';
                            var events:Array<Dynamic>=cast chart.events;
                            events.push([event.time,[['Change Character',actor,character]]]);
                            warning(p,'Change Character mapped to Psych builtin; stage poses, bar color and custom callbacks need playtesting.');
                            continue;
                        }
                    }
                    unmapped.push(event);
                }
                chart.events.sort((a:Dynamic,b:Dynamic)->Reflect.compare(a[0],b[0]));
                var exportData=ChartConverter.exportChart(chart,target!='1.0.4');
                var output='data/'+song+'/'+song+(diff=='normal'?'':'-'+diff)+'.json';
                json(output,exportData);
                charts++;notes+=result.noteCount;songs.set(song,true);
                dispositions.set(p,{source:p,status:'converted',output:output});
                for(w in result.warnings)warning(p,w);
                if(unmapped.length>0) {
                    var eventPath='_serein/events/'+song+'-'+diff+'.json';
                    json(eventPath,unmapped);
                    for(e in unmapped)unsupportedEvents.push({file:p,event:e});
                    warning(p,'Unsupported events are saved to '+eventPath+' and not executed.');
                }
            } catch(e:Dynamic) {
                errors.push({file:p,message:Std.string(e)});
                preserved(p,'unconverted-charts');
            }
        }
        if(charts==0)throw 'No charts could be converted to Psych '+target+'.';

        for(p in paths) {
            if(dispositions.exists(p))continue;
            var lower=p.toLowerCase(),components=p.split('/');
            var ext=Path.extension(p).toLowerCase();
            if(['hx','hxs','hscript','hxc','lua'].contains(ext)) {
                var value=File.getContent(full(p));
                var port=ext=='hx'?CodenameScriptPort.convert(value):
                    {safe:false,lua:'',reason:'Executable script language requires manual migration.',notes:[]};
                if(port.safe) {
                    var base=ChartConverter.slug(Path.withoutExtension(components[components.length-1]));
                    var targetFolder='scripts';
                    if(components.length>=4&&components[0]=='songs'&&components[2]=='scripts')
                        targetFolder='data/'+ChartConverter.slug(components[1]);
                    var output=targetFolder+'/'+base+'.lua';
                    put(output,null,port.lua);scriptCount++;
                    dispositions.set(p,{source:p,status:'limited_script_port',output:output});
                    manualScripts.push({file:p,status:'safe_subset',output:output,notes:port.notes});
                } else {
                    preserved(p,'manual-scripts');
                    manualScripts.push({file:p,status:'manual',reason:port.reason});
                    warning(p,'HScript/Lua needs manual port: '+port.reason);
                }
            } else if(components.length==4 && components[0]=='songs' &&
                components[2]=='song' && ext=='ogg') {
                var track=components[3],folder=ChartConverter.slug(components[1]);
                if(track.startsWith('Inst')||track.startsWith('Voices')) {
                    var output='songs/'+folder+'/'+track;
                    put(output,full(p),null);assets++;
                    dispositions.set(p,{source:p,status:'copied_audio',output:output});
                    if(target!='1.0.4'&&track.startsWith('Voices-'))
                        warning(p,'Psych '+target+' may require a merged Voices.ogg; no audio is mixed automatically.');
                } else preserved(p,'other-audio');
            } else if(['images','sounds','music','fonts','videos'].contains(components[0])) {
                put(p,full(p),null);assets++;
                dispositions.set(p,{source:p,status:'copied_asset',output:p});
                if(components[0]=='videos')warning(p,'Video/cutscene APIs need manual porting.');
            } else if(components[0]=='shaders'||ext=='frag'||ext=='vert') {
                // Psych HaxeFlixel can ingest compatible GLSL. A shader file alone
                // does not reproduce Codename uniform updates or attachment code.
                var shaderName=components[components.length-1];
                var shaderOutput='shaders/'+shaderName;
                put(shaderOutput,full(p),null);assets++;
                put('_serein/shader-source/'+p,full(p),null);
                dispositions.set(p,{source:p,status:'shader_copied_unverified',output:shaderOutput});
                warning(p,'Shader GLSL copied, but compilation, uniforms and attachment APIs require GPU/runtime tests.');
            } else if(ext=='xml' && p.startsWith('data/stages/')) {
                try {
                    var stageId=ChartConverter.slug(Path.withoutExtension(components[components.length-1]));
                    var converted=CodenameXmlPort.stage(File.getContent(full(p)),stageId);
                    var output='stages/'+stageId+'.json';
                    json(output,converted.data);
                    put('stages/'+stageId+'.lua',null,converted.script);
                    put('_serein/source-xml/'+p,full(p),null);
                    dispositions.set(p,{source:p,status:'static_stage_port',output:output});
                    for(w in converted.warnings)warning(p,w);
                    assets++;
                } catch(e:Dynamic) {
                    errors.push({file:p,message:Std.string(e)});
                    preserved(p,'manual-xml');
                }
            } else if(ext=='xml' && p.startsWith('data/characters/')) {
                try {
                    var charId=ChartConverter.slug(Path.withoutExtension(components[components.length-1]));
                    var converted=CodenameXmlPort.character(File.getContent(full(p)),charId);
                    var output='characters/'+charId+'.json';
                    json(output,converted.data);
                    put('_serein/source-xml/'+p,full(p),null);
                    dispositions.set(p,{source:p,status:'character_json_port',output:output});
                    for(w in converted.warnings)warning(p,w);
                    assets++;
                } catch(e:Dynamic) {
                    errors.push({file:p,message:Std.string(e)});
                    preserved(p,'manual-xml');
                }
            } else if(ext=='xml' && p.startsWith('data/weeks/')) {
                preserved(p,'manual-xml');
                warning(p,'Codename week XML needs story/menu layout and ordering adapter.');
            } else preserved(p,'original');
        }
        for(p in paths)fileReports.push(dispositions.get(p));
        var stagePorts=0,characterPorts=0,shadersCopied=0;
        for(d in fileReports) {
            switch(d.status) {
                case 'static_stage_port':stagePorts++;
                case 'character_json_port':characterPorts++;
                case 'shader_copied_unverified':shadersCopied++;
                default:
            }
        }
        var report:Dynamic={sourceEngine:'Codename Engine',targetEngine:'Psych Engine',
            staticStages:stagePorts,characters:characterPorts,shadersCopied:shadersCopied,
            psychVersion:target,charts:charts,notes:notes,assets:assets,scriptsAutoPorted:scriptCount,
            scriptsNeedingReview:manualScripts.length-scriptCount,unmappedEvents:unsupportedEvents.length,
            songs:[for(name in songs.keys())name],warnings:warnings,errors:errors,
            scripts:manualScripts,events:unsupportedEvents,files:fileReports,
            runtimeTested:false,androidTested:false,
            readme:'Do not execute scripts from _serein/. Review warnings, XML and audio before playing.'};
        json('conversion-report.json',report);
        json('pack.json',{name:Path.withoutDirectory(root),
            description:'Codename to Psych '+target+' - see conversion-report.json',runsGlobally:false});
        put('CONVERSION_README.txt',null,'Codename -> Psych Engine '+target+
            '\nCharts and passive assets are converted/copied. Untranslated scripts and XML are isolated in _serein/.\n'+
            'Install into a new Psych mods folder. Inspect conversion-report.json and playtest every chart.\n');
        return {root:root,outputs:outputs,report:report};
    }
}
