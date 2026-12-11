import serein.converter.CodenameScriptPort;
import serein.converter.CodenamePsychConverter;
import sys.FileSystem;
import sys.io.File;
import haxe.io.Path;
import haxe.Json;
using StringTools;

class CodenamePsychTests
{
    static function check(ok:Bool,why:String):Void if(!ok)throw why;

    static function main():Void
    {
        var simple=CodenameScriptPort.convert('function create() {\n trace("ok");\n}\n');
        check(simple.safe&&simple.lua.indexOf('onCreate')>=0,'simple callback');
        var unsafe=CodenameScriptPort.convert('function create() {\n doSomethingUnsafe();\n}\n');
        check(!unsafe.safe,'non-portable HScript must not become active Lua');
        var injection=CodenameScriptPort.convert('function create() {\n trace("hello\" ); os.execute(\"bad");\n}\n');
        check(!injection.safe,'malformed HScript literal must not be activated');


        var root=Path.join([Sys.getCwd(),'serein-codename-test-'+Std.random(1000000)]);
        FileSystem.createDirectory(root);
        var song=Path.join([root,'songs/demo']);
        FileSystem.createDirectory(song+'/charts');
        FileSystem.createDirectory(song+'/song');
        FileSystem.createDirectory(song+'/scripts');
        File.saveContent(song+'/meta.json',Json.stringify({bpm:120,name:'demo'}));
        var chart:Dynamic={scrollSpeed:1,stage:'stage',strumLines:[
            {type:1,keyCount:4,characters:['bf'],notes:[{time:0,id:0,sLen:0,type:0}]},
            {type:0,keyCount:4,characters:['dad'],notes:[{time:500,id:1,sLen:0,type:0}]}
        ],events:[],noteTypes:[]};
        File.saveContent(song+'/charts/normal.json',Json.stringify(chart));
        File.saveContent(song+'/scripts/show.hx','function create() {\n trace("hi");\n}\n');

        // Reduced fixtures derived from supplied Shucks stage/character/GLSL samples.
        FileSystem.createDirectory(root+'/data/stages');
        FileSystem.createDirectory(root+'/data/characters');
        FileSystem.createDirectory(root+'/shaders');
        File.saveContent(root+'/data/stages/shucks.xml',
            '<stage zoom="1.25" folder="stages/shucks/">' +
            '<sprite name="chair_intro" sprite="chairintro/bottom" x="472" y="542" scale="1.52">' +
            '<anim name="intro" anim="intro" /></sprite>' +
            '<sprite name="p1_bg" sprite="bg_" x="-1800" y="-1585" scroll="0.8" />' +
            '<character name="marvin-shucks" x="1450" alpha="0" />' +
            '<combo x="1675" y="825" /></stage>');
        File.saveContent(root+'/data/characters/marvin-shucks.xml',
            '<!DOCTYPE codename-engine-character><character x="250" color="#AE201A" holdTime="10">' +
            '<anim name="idle" anim="POSES/Marvin_Chained Idle" loop="true"/>' +
            '<anim name="singUPmiss" anim="POSES/miss/UpMiss" indices="1..8" x="400"/>' +
            '</character>');
        File.saveContent(root+'/shaders/altbloom.frag',
            '#pragma header\nvoid main() { gl_FragColor = flixel_texture2D(bitmap, openfl_TextureCoordv); }\n');
        var changeParams:Array<Dynamic> = [0,0,'dad-new',true];
        chart.events=[{time:250,name:'Change Character',params:changeParams}];
        File.saveContent(song+'/charts/normal.json',Json.stringify(chart));

        for(version in CodenamePsychConverter.TARGETS)
        {
            var plan=CodenamePsychConverter.scan(root,version);
            check(plan.report.charts==1,'chart not exported '+version);
            check(plan.report.staticStages==1,'Codename stage XML not ported '+version);
            check(plan.report.characters==1,'Codename character XML not ported '+version);
            check(plan.report.shadersCopied==1,'GLSL not copied '+version);
            check(plan.outputs.filter(x->x.path=='stages/shucks.lua').length==1,'stage script missing');
            check(plan.outputs.filter(x->x.path=='characters/marvin-shucks.json').length==1,'character JSON missing');
            check(plan.outputs.filter(x->x.path=='_serein/source-xml/data/stages/shucks.xml').length==1,'original stage XML missing');
            check(plan.report.unmappedEvents==0,'supported Character event must be mapped');
            check(plan.report.scriptsAutoPorted==1,'simple script not exported '+version);
            var result=plan.outputs.filter(x->x.path=='data/demo/demo.json');
            check(result.length==1,'missing chart '+version);
            var value:Dynamic=Json.parse(result[0].text);
            var songValue:Dynamic=value.song!=null && !Std.isOfType(value.song,String)?value.song:value;
            check(Json.stringify(songValue.events).indexOf('Change Character')>=0,
                'Change Character not mapped '+version);
            check((version=='1.0.4')==(Reflect.field(value,'format')=='psych_v1'),
                'target format mismatch '+version);
        }
        File.saveContent(song+'/scripts/show.hx','function create() {\n game.addMagic();\n}\n');
        var quarantined=CodenamePsychConverter.scan(root,'0.7.3');
        check(quarantined.report.scriptsNeedingReview==1,'manual script not reported');
        check(quarantined.outputs.filter(x->x.path.startsWith('_serein/manual-scripts/')).length>0,
            'manual script not preserved');

        function remove(p:String):Void {
            if(FileSystem.isDirectory(p)){
                for(name in FileSystem.readDirectory(p))remove(Path.join([p,name]));
                FileSystem.deleteDirectory(p);
            } else FileSystem.deleteFile(p);
        }
        remove(root);
        trace('Codename to Psych target profiles and script quarantine tests passed.');
    }
}
