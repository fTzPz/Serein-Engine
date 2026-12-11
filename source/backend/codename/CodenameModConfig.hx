package backend.codename;

import sys.io.File;
using StringTools;

/** Native modpack.ini metadata and state redirects, in asset-library order. */
class CodenameModConfig
{
 public static var current:CodenameModConfig = new CodenameModConfig();
 public var name:String;
 public var apiVersion:Int = 1;
 public var redirects:Map<String,String> = [];
 public var flags:Map<String,String> = [];
 public function new() {}

 public static function parse(text:String):Map<String,Map<String,String>> {
  var result:Map<String,Map<String,String>> = [], section = '';
  for(raw in text.replace('\uFEFF','').split('\n')) {
   // Comment markers inside quotes belong to the value.
   var quote = '', escaped = false, end = raw.length;
   for(i in 0...raw.length) {
    var c = raw.charAt(i);
    if(escaped) {escaped=false;continue;}
    if(c=='\\' && quote!='') {escaped=true;continue;}
    if(quote!='') {if(c==quote) quote='';}
    else if(c=='"' || c=="'") quote=c;
    else if(c=='#' || c==';') {end=i;break;}
   }
   var line=raw.substr(0,end).trim();
   if(line=='') continue;
   if(line.startsWith('[') && line.endsWith(']')) {
    section=line.substring(1,line.length-1).trim();
    if(!result.exists(section)) result.set(section,[]);
    continue;
   }
   var equals=line.indexOf('=');if(equals<=0) continue;
   var key=line.substr(0,equals).trim(), value=line.substr(equals+1).trim();
   if(value.length>=2 && ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'"))))
    value=value.substring(1,value.length-1);
   if(!result.exists(section)) result.set(section,[]);
   result[section].set(key,value);
  }
  return result;
 }

 public static function read(libraries:Array<String>):CodenameModConfig {
  var config=new CodenameModConfig();
  var apiRead=false;
  for(root in libraries) for(file in ['data/config/modpack.ini','data/config/flags.ini']) {
   var path=CodenameModAssets.find(file,[root]);if(path==null) continue;
   var sections=parse(File.getContent(path));
   var common=sections.get('Common');
   if(common!=null) {
    if(config.name==null && common.exists('NAME')) config.name=common.get('NAME');
    if(!apiRead && common.exists('API_VERSION')) {var api=Std.parseInt(common.get('API_VERSION'));if(api!=null) {config.apiVersion=api;apiRead=true;}}
   }
   var values=sections.get('Flags');
   if(values!=null) for(key=>value in values) if(!config.flags.exists(key)) config.flags.set(key,value);
   values=sections.get('StateRedirects');
   if(values!=null) for(key=>value in values) if(!config.redirects.exists(key)) config.redirects.set(key,value);
   values=sections.get('StateRedirects.force');
   if(values!=null) for(key=>value in values) config.redirects.set(key,value);
  }
  return config;
 }
}
