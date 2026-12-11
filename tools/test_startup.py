#!/usr/bin/env python3
"""Run production startup manifest checks and script-error formatting without a window."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
TEST=r'''import backend.Startup;import backend.ScriptDiagnostics;import sys.io.File;import sys.FileSystem;import haxe.Json;import haxe.Serializer;
class StartupTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;checks++;}
 static function main():Void {
  var folder=Sys.args()[0];
  var report=Startup.checkFiles(folder);
  check(report.missing==["manifest/default.json"] || report.missing.length==1,"missing manifest is detected");
  FileSystem.createDirectory(folder+"/manifest");FileSystem.createDirectory(folder+"/assets");
  File.saveContent(folder+"/assets/data.txt","data");
  var assets:Array<Dynamic>=[{path:"assets/data.txt",id:"data",type:"TEXT"},
   {path:"assets/missing.png",id:"image",type:"IMAGE"},{id:"font",className:"__ASSET__font",type:"FONT"}];
  File.saveContent(folder+"/manifest/default.json",Json.stringify({assets:Serializer.run(assets)}));
  report=Startup.checkFiles(folder);
  check(report.external==2 && report.embedded==1,"embedded assets are not mistaken for external files");
  check(report.missing.length==1 && report.missing[0]=="assets/missing.png","missing image path is reported");
  File.saveContent(folder+"/assets/missing.png","fixture");report=Startup.checkFiles(folder);
  check(report.missing.length==0,"complete manifest passes");
  File.saveContent(folder+"/manifest/libvlc.json",Json.stringify({assets:Serializer.run([{path:"plugins/codec.dll"}])}));
  report=Startup.checkFiles(folder);check(report.missing.length==1 && report.missing[0]=="plugins/codec.dll","video library files are checked too");
  var old=Sys.getCwd();Sys.setCwd(folder);Startup.prepare();Startup.mark("test ready");
  check(File.getContent(Startup.logPath).indexOf("test ready")>=0,"startup progress is saved without a display");
  var failed=false;try Startup.verify() catch(error:Dynamic) failed=Std.string(error).indexOf("codec.dll")>=0;
  check(failed,"incomplete package fails with the missing file name");Sys.setCwd(old);
  var pos=ScriptDiagnostics.position(null);
  check(pos.fileName=="<script>" && pos.showLine==false,"missing error position is safe");
  check(ScriptDiagnostics.message("failure",pos)=="<script>: failure","message without source info is readable");
  var input:Dynamic={fileName:"song.hx",lineNumber:15,funcName:"update"};
  pos=ScriptDiagnostics.position(input);
  check(pos.lineNumber==15 && pos.showLine==true,"real source line is retained");
  check(ScriptDiagnostics.message("failure",pos)=="(update) - song.hx:15: failure","callback and line are included");
  check(!Reflect.hasField(input,"showLine"),"normalization does not mutate the caller's position object");
  pos=ScriptDiagnostics.position({fileName:"legacy.lua",isLua:true,funcName:"onCreate",lineNumber:8,showLine:true});
  check(!pos.showLine && ScriptDiagnostics.message("failure",pos)=="(onCreate) - legacy.lua:HScript: failure","Lua HScript origin stays readable");
  pos=ScriptDiagnostics.position({fileName:null,lineNumber:null});
  check(pos.fileName=="<script>" && pos.lineNumber==0,"partial null source info is safe");
  Sys.println("PASS: "+checks+" production startup/script-diagnostics checks");
 }
}'''
if __name__=='__main__':
    with tempfile.TemporaryDirectory(prefix='psych-startup-') as temporary:
        folder=Path(temporary);(folder/'backend').mkdir();(folder/'fixture').mkdir()
        for name in ['Startup','ScriptDiagnostics','EngineInfo']:
            shutil.copy2(ROOT/('source/backend/'+name+'.hx'),folder/('backend/'+name+'.hx'))
        (folder/'StartupTests.hx').write_text(TEST)
        subprocess.run(['haxe','-cp',str(folder),'--run','StartupTests',str(folder/'fixture')],check=True)
