package backend.codename;

import haxe.Json;
using StringTools;

/** Format adapter written for this fork; no Codename runtime code is embedded. */
class CodenameData
{
 public static function safePath(value:String):String
 {
  if (value == null) throw 'Missing path';
  value = value.replace('\\', '/');
  if (value.length == 0 || value.startsWith('/') || value.indexOf(':') >= 0 || value.indexOf('\x00') >= 0) throw 'Invalid path: $value';
  for (part in value.split('/')) if (part == '..' || part == '.' || part.length == 0) throw 'Invalid path: $value';
  return value;
 }

 public static function number(value:Dynamic, fallback:Float = 0):Float
 {
  if (value == null) return fallback;
  var n = Std.parseFloat(Std.string(value));
  return Math.isFinite(n) ? n : fallback;
 }

 public static function list(value:Dynamic):Array<Dynamic>
  return Std.isOfType(value, Array) ? cast value : [];

 public static function strumStart(width:Float,ratio:Float,scale:Float,spacing:Float):Float
  return width*ratio-112*scale*(1.5*spacing+0.5);

 public static function nativeChart(chart:Dynamic):Bool
  return chart != null && Std.isOfType(Reflect.field(chart, 'strumLines'), Array);

 public static function mergeMeta(chart:Dynamic, external:Dynamic):Dynamic
 {
  var meta:Dynamic = {};
  if (external != null) for (key in Reflect.fields(external)) Reflect.setField(meta, key, Reflect.field(external, key));
  if (chart.meta != null) for (key in Reflect.fields(chart.meta)) Reflect.setField(meta, key, Reflect.field(chart.meta, key));
  if (meta.bpm == null && chart.song != null && !Std.isOfType(chart.song, String)) meta.bpm = chart.song.bpm;
  return meta;
 }

 /** Older Codename releases also ship vanilla section charts beside native charts. */
 public static function legacyChart(raw:Dynamic,meta:Dynamic,songFolder:String):Dynamic
 {
  if(nativeChart(raw)) return raw;
  var song:Dynamic=raw.song!=null && !Std.isOfType(raw.song,String) ? raw.song : raw;
  if(!Std.isOfType(song.notes,Array)) throw 'Unrecognized chart format';
  var stage:String=song.stage;
  if(stage==null || stage=='') stage=switch(songFolder.toLowerCase().replace(' ','-')) {
   case 'spookeez','south','monster':'spooky';case 'pico','blammed','philly','philly-nice':'philly';
   case 'milf','satin-panties','high':'limo';case 'cocoa','eggnog':'mall';case 'winter-horrorland':'mall-evil';
   case 'senpai','roses':'school';case 'thorns':'school-evil';case 'ugh','guns','stress':'tank';default:'stage';
  };
  stage=switch(stage) {case 'schoolEvil':'school-evil';case 'mallEvil':'mall-evil';default:stage;};
  var gf:String=song.gfVersion==null ? song.gf==null ? song.player3 : song.gf : song.gfVersion;
  if(gf==null || gf=='') gf=stage=='school' || stage=='school-evil' ? 'gf-pixel' : 'gf';
  var result:Dynamic={codenameChart:true,stage:safePath(stage),scrollSpeed:number(song.speed,1),noteTypes:[],events:[],meta:meta,
   strumLines:[{type:0,position:'dad',characters:[song.player2==null ? 'dad' : song.player2],notes:[]},
    {type:1,position:'boyfriend',characters:[song.player1==null ? 'bf' : song.player1],notes:[]},
    {type:2,position:'girlfriend',characters:[gf],notes:[]}]};
  if(meta.bpm==null) meta.bpm=song.bpm;
  meta.needsVoices=song.needsVoices!=false;
  var types:Array<String>=result.noteTypes, events:Array<Dynamic>=result.events;
  var at:Float=0,bpm=number(meta.bpm,100);
  var absolute=Std.isOfType(song.format,String) && Std.string(song.format).startsWith('psych_v1');
  for(section in list(song.notes)) {
   if(section.changeBPM==true && number(section.bpm)>0 && number(section.bpm)!=bpm) {
    bpm=number(section.bpm);events.push({time:at,name:'BPM Change',params:[bpm]});
   }
   events.push({time:at,name:'Camera Movement',params:[section.mustHitSection==true ? 1 : 0]});
   for(note in list(section.sectionNotes)) {
    var n=list(note),lane=Std.int(number(n[1]));
    if(lane<0) {events.push({time:number(n[0]),name:Std.string(n[2]),params:n.slice(3)});continue;}
    var player=absolute ? lane<4 : (lane<4)==(section.mustHitSection==true);
    var role=(lane>=8 && lane<12) || (section.gfSection==true && player==(section.mustHitSection==true)) ? 2 : player ? 1 : 0;
    var type:String;
    if(Std.isOfType(n[3],String)) type=n[3];
    else if(n[3]==true) type='Alt Anim Note';
    else {
     var nativeTypes=['','Alt Anim Note','Hey!','Hurt Note','GF Sing','No Anim Note'];
     var id=Std.int(number(n[3]));
     if(id<0 || id>=nativeTypes.length) throw 'Unsupported legacy numeric note type: '+id;
     type=nativeTypes[id];
    }
    if(section.altAnim==true && !player && type=='') type='Alt Anim Note';
    if(type=='Alt Animation') type='Alt Anim Note';else if(type=='No Animation') type='No Anim Note';
    if(type!='' && !types.contains(type)) types.push(type);
    result.strumLines[role].notes.push({time:number(n[0]),id:lane%4,sLen:number(n[2]),type:type=='' ? 0 : types.indexOf(type)+1});
   }
   at+=number(section.sectionBeats,number(section.lengthInSteps,16)/4)*60000/bpm;
  }
  for(event in serein.chart.ChartEvents.normalize(song.events)) for(detail in list(event[1]))
   events.push({time:number(event[0]),name:Std.string(detail[0]),params:list(detail).slice(1)});
  return result;
 }

 public static function issues(chart:Dynamic, meta:Dynamic):Array<String>
 {
  var errors:Array<String> = [];
  if (!nativeChart(chart)) return errors;
  var bpm = number(meta.bpm, -1);
  if (bpm <= 0) errors.push('The chart needs a positive BPM in meta.json or chart.meta.');
  if (number(meta.stepsPerBeat, 4) != 4 || number(meta.beatsPerMeasure, 4) != 4)
   errors.push('Time signatures other than 4/4 require a port.');
  var players = 0;
  for (line in list(chart.strumLines))
  {
   var type = Std.int(number(line.type, -1));
   if (type == 1) players++;
   if (type < 0 || type > 2) errors.push('Unknown strumline type.');
   if (number(line.keyCount, 4) != 4) errors.push('This section currently supports four keys per strumline.');
   for (note in list(line.notes))
   {
    var time = number(note.time, -1), id = number(note.id, -1), len = number(note.sLen, 0);
    if (time < 0 || id < 0 || id > 3 || id != Std.int(id) || len < 0 || time + len > 86400000)
    { errors.push('Invalid note time, lane, or sustain length.'); break; }
    var nt = Std.int(number(note.type));
    if (nt < 0 || nt > list(chart.noteTypes).length) { errors.push('A note references an unknown note type.'); break; }
   }
  }
  if (players < 1) errors.push('The chart needs at least one player strumline.');
  for (event in list(chart.events))
  {
   if (number(event.time, -1) < 0) errors.push('An event has an invalid time.');
   if (event.name == 'Continuous BPM Change') errors.push('Continuous BPM changes require a port.');
   if (event.name == 'Time Signature Change') errors.push('Time signature changes require a port.');
   if (event.name == 'BPM Change' && number(list(event.params)[0], -1) <= 0) errors.push('A BPM Change has an invalid BPM.');
  }
  return unique(errors);
 }

 public static function unique(items:Array<String>):Array<String>
 {
  var result:Array<String> = [];
  for (item in items) if (!result.contains(item)) result.push(item);
  return result;
 }

 public static function combineEvents(chart:Dynamic, external:Dynamic):Void
 {
  var all = list(chart.events).copy();
  // Exclude copies already supplied by an earlier file, but preserve repeated
  // commands inside a single overlay and their order at the same millisecond.
  var remaining = new Map<String, Int>();
  for (e in all)
  {
   var key = Json.stringify([e.time, e.name, e.params]);
   remaining.set(key, (remaining.get(key) ?? 0) + 1);
  }
  var extra = Std.isOfType(external, Array) ? list(external) : external == null ? [] : list(external.events);
  for (e in extra)
  {
   var key = Json.stringify([e.time, e.name, e.params]);
   var count = remaining.get(key) ?? 0;
   if (count > 0) remaining.set(key, count - 1);
   else all.push(e);
  }
  haxe.ds.ArraySort.sort(all, (a, b) -> compare(number(a.time), number(b.time)));
  chart.events = all;
 }

 static inline function compare(a:Float, b:Float):Int return a < b ? -1 : a > b ? 1 : 0;

 public static function roleIndex(chart:Dynamic, role:Int):Int
 {
  var lines = list(chart.strumLines);
  for (i in 0...lines.length) if (Std.int(number(lines[i].type, -1)) == role) return i;
  return -1;
 }

 public static function characterFor(chart:Dynamic, role:Int, fallback:String):String
 {
  var i = roleIndex(chart, role);
  if (i < 0) return fallback;
  var chars = list(list(chart.strumLines)[i].characters);
  return chars.length > 0 && chars[0] != null && Std.string(chars[0]).length > 0 ? safePath(Std.string(chars[0])) : fallback;
 }

 /** Preserves absolute note milliseconds and splits sections at exact BPM boundaries. */
 public static function convert(chart:Dynamic, meta:Dynamic, songFolder:String):Dynamic
 {
  var errors = issues(chart, meta);
  if (errors.length > 0) throw errors.join('\n');
  var bpm = number(meta.bpm, 100), initialBpm = bpm;
  var timeline = list(chart.events).copy();
  haxe.ds.ArraySort.sort(timeline, (a, b) -> compare(number(a.time), number(b.time)));
  var changes:Array<Dynamic> = [];
  var end:Float = 2000;
  for (e in timeline)
  {
   end = Math.max(end, number(e.time) + 1000);
   if (e.name == 'BPM Change')
   {
    if (number(e.time) <= 0) initialBpm = number(list(e.params)[0], bpm);
    else changes.push({time: number(e.time), bpm: number(list(e.params)[0], bpm)});
   }
  }
  bpm = initialBpm;
  var flattened:Array<Dynamic> = [], events:Array<Dynamic> = [];
  var types = list(chart.noteTypes);
  var lines = list(chart.strumLines);
  for (lineIndex in 0...lines.length)
  {
   var line = lines[lineIndex];
   for (n in list(line.notes))
   {
    var type = Std.int(number(n.type));
    flattened.push([number(n.time), Std.int(number(n.id)) + (number(line.type) == 1 ? 0 : number(line.type) == 2 ? 8 : 4), number(n.sLen), type == 0 ? '' : Std.string(types[type - 1]), lineIndex]);
    end = Math.max(end, number(n.time) + number(n.sLen) + 1000);
   }
  }
  haxe.ds.ArraySort.sort(flattened, (a, b) -> compare(a[0], b[0]));
  // Each event keeps all parameters. Native handling happens in CodenameCompat.
  for (e in timeline) events.push([number(e.time), [['Codename Event', Json.stringify(e), '']]]);
  var sections:Array<Dynamic> = [], starts:Array<Float> = [];
  var time:Float = 0, nextChange = 0, previousBpm:Float = initialBpm;
  while (time <= end)
  {
   while (nextChange < changes.length && changes[nextChange].time <= time + 0.00001) bpm = changes[nextChange++].bpm;
   var finish = time + 240000 / bpm;
   if (nextChange < changes.length) finish = Math.min(finish, changes[nextChange].time);
   if (finish <= time) throw 'Invalid BPM timeline';
   var camera:Int = 0;
   for (e in timeline) if (number(e.time) <= time && e.name == 'Camera Movement') camera = Std.int(number(list(e.params)[0]));
   starts.push(time);
   sections.push({sectionNotes: [], sectionBeats: (finish - time) * bpm / 60000, mustHitSection: camera == roleIndex(chart, 1), changeBPM: bpm != previousBpm, bpm: bpm});
   previousBpm = bpm; time = finish;
  }
  var si = 0;
  for (n in flattened)
  {
   while (si + 1 < starts.length && n[0] >= starts[si + 1] - 0.00001) si++;
   sections[si].sectionNotes.push(n);
  }
  return {song: songFolder, notes: sections, events: events, bpm: initialBpm, needsVoices: meta.needsVoices != false,
   speed: number(chart.scrollSpeed, 1), offset: 0, player1: characterFor(chart, 1, 'bf'), player2: characterFor(chart, 0, 'dad'),
   gfVersion: characterFor(chart, 2, 'gf'), stage: chart.stage == null ? 'stage' : safePath(Std.string(chart.stage)), format: 'psych_v1_codename', disableNoteRGB: true,
   meta:meta,codenameTiming: timing(chart, initialBpm)};
 }

 public static function timing(chart:Dynamic, startingBpm:Float):Array<Dynamic>
 {
  var result:Array<Dynamic> = [{stepTime:0, songTime:0.0, bpm:startingBpm, stepCrochet:15000/startingBpm}];
  var changes = list(chart.events).filter(e -> e.name == 'BPM Change' && number(e.time) > 0);
  haxe.ds.ArraySort.sort(changes, (a,b) -> compare(number(a.time),number(b.time)));
  var step:Float=0, time:Float=0, bpm=startingBpm;
  for(e in changes)
  {
   var at=number(e.time); step+=(at-time)*bpm/15000;
   bpm=number(list(e.params)[0],bpm); time=at;
   result.push({stepTime:Math.round(step),songTime:at,bpm:bpm,stepCrochet:15000/bpm});
  }
  return result;
 }

 public static function attr(xml:Xml, key:String, fallback:String):String return xml.exists(key) ? xml.get(key) : fallback;
 public static function attrNum(xml:Xml, key:String, fallback:Float = 0):Float return number(xml.get(key), fallback);
 public static function attrBool(xml:Xml, key:String, fallback:Bool = false):Bool return xml.exists(key) ? xml.get(key) == 'true' : fallback;

 public static function animations(xml:Xml, loopDefault:Bool=false):Array<Dynamic>
 {
  var result:Array<Dynamic> = [];
  for (node in xml.elementsNamed('anim'))
  {
   var indices:Array<Int> = [];
   if (node.exists('indices')) for (s in node.get('indices').split(','))
   {
    if (s.indexOf('..') >= 0)
    {
     var range = s.split('..'), a = Std.parseInt(range[0]), b = Std.parseInt(range[1]);
     if (a == null || b == null || a < 0 || b < 0 || Math.abs(b - a) > 10000) throw 'Invalid animation indices';
     if(a<=b) for (i in a...b + 1) indices.push(i);
     else for(i in b...a + 1) indices.push(a+b-i);
    }
    else { var i = Std.parseInt(s.trim()); if (i == null || i < 0) throw 'Invalid animation index'; indices.push(i); }
   }
   result.push({anim: attr(node, 'name', 'idle'), name: attr(node, 'anim', attr(node, 'name', 'idle')), fps: Std.int(attrNum(node, 'fps', attrNum(xml, 'defFps', 24))),
    loop: attrBool(node, 'loop', attr(node, 'type', '') == 'loop' || loopDefault), indices: indices, offsets: [attrNum(node, 'x'), attrNum(node, 'y')]});
  }
  return result;
 }

 public static function character(text:String, id:String):Dynamic
 {
  var xml = Xml.parse(text).firstElement();
  if (xml == null || xml.nodeName != 'character') throw 'Missing <character> in $id.xml';
  var hex = attr(xml, 'color', '#A1A1A1').replace('#', '');
  var color = Std.parseInt(hex.startsWith('0x') ? hex : '0x' + hex);
  if (color == null) color = 0xA1A1A1;
  return {image: 'characters/' + safePath(attr(xml, 'sprite', id)), scale: attrNum(xml, 'scale', 1), sing_duration: attrNum(xml, 'holdTime', 4),
   healthicon: attr(xml, 'icon', id), position: [attrNum(xml, 'x'), attrNum(xml, 'y')], camera_position: [attrNum(xml, 'camx'), attrNum(xml, 'camy')],
   flip_x: attrBool(xml, 'flipX'), no_antialiasing: !attrBool(xml, 'antialiasing', true), healthbar_colors: [(color >> 16) & 255, (color >> 8) & 255, color & 255],
   vocals_file: '', animations: animations(xml), _editor_isPlayer: attrBool(xml, 'isPlayer'), codenameExtras: attributes(xml),
   codenameInterval: Std.int(attrNum(xml, 'interval', 1)), codenameGameOver: attr(xml, 'gameOverChar', 'bf-dead')};
 }

 public static function attributes(xml:Xml):Dynamic
 {
  var result:Dynamic = {};
  for (key in xml.attributes()) Reflect.setField(result, key, xml.get(key));
  for (node in xml.elementsNamed('property')) if (node.exists('name')) Reflect.setField(result, node.get('name'), attr(node, 'value', ''));
  return result;
 }

 public static function properties(xml:Xml):Array<Dynamic>
 {
  var result:Array<Dynamic>=[];
  for(node in xml.elementsNamed('property')) if(node.exists('name'))
  {
   var value:Dynamic=attr(node,'value','');
   switch(attr(node,'type','string').toLowerCase())
   {
    case 'float','number': value=number(value);
    case 'int','integer': value=Std.int(number(value));
    case 'bool','boolean': value=value=='true';
    case 'json': value=haxe.Json.parse(value);
    default:
   }
   result.push({name:node.get('name'),value:value});
  }
  return result;
 }

 public static function stage(text:String, ?chart:Dynamic):Dynamic
 {
  var xml = Xml.parse(text).firstElement();
  if (xml == null || xml.nodeName != 'stage') throw 'Missing <stage> in XML';
  var positions:Dynamic = {boyfriend: [770, 100], girlfriend: [400, 130], opponent: [100, 100]};
  var objects:Array<Dynamic> = [], added:Array<String> = [];
  var nativePositions:Dynamic = {boyfriend:[770,100],girlfriend:[400,130],dad:[100,100]};
  var cameras:Dynamic = {boyfriend:[0,0],girlfriend:[0,0],opponent:[0,0]};
  var poses:Map<String,Dynamic>=[];
  for(role in ['dad','boyfriend','girlfriend']) {var p:Array<Dynamic>=Reflect.field(nativePositions,role);poses.set(role,{x:p[0],y:p[1],camxoffset:0.0,camyoffset:0.0});}
  var extensions:Array<Dynamic>=[], unknown:Array<String>=[];
  var folder = attr(xml, 'folder', '');
  // A Codename stage can select the root of its own image library.
  if (folder == '/') folder = '';
  if (folder.length > 0 && !folder.endsWith('/')) folder += '/';
  function visit(parent:Xml, filters:Int):Void for (node in parent.elements())
  {
   if(node.nodeName=='high-memory' || node.nodeName=='low-memory')
   {
    visit(node,filters & (node.nodeName=='high-memory' ? 2 : 1));continue;
   }
   if(['use-extension','extension','ext'].contains(node.nodeName))
   {
    if(!node.exists('script')) throw 'Stage extension is missing its script attribute';
    var scriptFolder=attr(node,'folder','data/scripts');
    if(!scriptFolder.endsWith('/')) scriptFolder+='/';
    extensions.push({path:safePath(scriptFolder+node.get('script')),loadBefore:attrBool(node,'loadBefore',true),
     shortLived:attrBool(node,'shortLived') || attrBool(node,'isShortLived'),importStageSprites:attrBool(node,'importStageSprites'),filters:filters});
    continue;
   }
   var role = switch(node.nodeName) {case 'boyfriend', 'bf', 'player': 'boyfriend'; case 'dad', 'opponent': 'opponent'; case 'girlfriend', 'gf': 'girlfriend'; default: '';};
   if (node.nodeName == 'character' || node.nodeName == 'char') {
    var name=attr(node,'name','character');
    var scale=attrNum(node,'scale',1), scroll=attrNum(node,'scroll',1);
    var pose:Dynamic={x:attrNum(node,'x'),y:attrNum(node,'y'),
     camxoffset:attrNum(node,'camxoffset'),camyoffset:attrNum(node,'camyoffset'),
     scaleX:attrNum(node,'scalex',scale),scaleY:attrNum(node,'scaley',scale),
     scrollX:attrNum(node,'scrollx',scroll),scrollY:attrNum(node,'scrolly',scroll),
     spacingX:attrNum(node,'spacingx'),spacingY:attrNum(node,'spacingy'),
     alpha:attrNum(node,'alpha',1),angle:attrNum(node,'angle'),
     flip:node.exists('flip') ? attrBool(node,'flip') : node.exists('flipX') ? attrBool(node,'flipX') : node.exists('flipx') ? attrBool(node,'flipx') : null};
    poses.set(name,pose);
    Reflect.setField(nativePositions,name,[pose.x,pose.y]);
    if (chart != null) for (line in list(chart.strumLines)) if (line.position == name) {
     role = number(line.type) == 1 ? 'boyfriend' : number(line.type) == 0 ? 'opponent' : 'girlfriend';
     break;
    }
    if (role == '') continue;
   }
   if (role != '')
   {
    var previous:Array<Dynamic> = Reflect.field(positions, role);
    Reflect.setField(positions, role, [attrNum(node, 'x', previous[0]), attrNum(node, 'y', previous[1])]);
    Reflect.setField(nativePositions,role=='opponent' ? 'dad' : role,Reflect.field(positions,role));
    Reflect.setField(cameras,role,[attrNum(node,'camxoffset'),attrNum(node,'camyoffset')]);
    if(node.nodeName!='character' && node.nodeName!='char') poses.set(role=='opponent' ? 'dad' : role,{x:attrNum(node,'x',previous[0]),y:attrNum(node,'y',previous[1]),camxoffset:attrNum(node,'camxoffset'),camyoffset:attrNum(node,'camyoffset')});
    var type = role == 'opponent' ? 'dadGroup' : role == 'girlfriend' ? 'gfGroup' : 'boyfriendGroup';
    if (!added.contains(type)) { objects.push({type: type}); added.push(type); }
    continue;
   }
   if (['sprite','spr','sparrow','solid','box'].contains(node.nodeName))
   {
    var solid = node.nodeName == 'solid' || node.nodeName == 'box';
    var mode=attr(node,'type','loop');
    var anims = animations(node,mode=='loop');
    var scale = attrNum(node, 'scale', 1), scroll = attrNum(node, 'scroll', 1);
    objects.push({type: solid ? 'square' : anims.length > 0 ? 'animatedSprite' : 'sprite', name: attr(node, 'name', 'sprite' + objects.length),
     image: solid ? '' : safePath(folder + attr(node, 'sprite', '')), x: attrNum(node, 'x'), y: attrNum(node, 'y'),
     scale: solid ? [attrNum(node, 'width', 1), attrNum(node, 'height', 1)] : [attrNum(node, 'scalex', scale), attrNum(node, 'scaley', scale)],
     scroll: [attrNum(node, 'scrollx', scroll), attrNum(node, 'scrolly', scroll)], color: attr(node, 'color', '#FFFFFF'), alpha: attrNum(node, 'alpha', 1),
     angle: attrNum(node, 'angle'), antialiasing: attrBool(node, 'antialiasing', true), flipX: attrBool(node, 'flipX'), flipY: attrBool(node, 'flipY'),
     animations: anims, firstAnimation: attr(node, 'anim', anims.length > 0 ? anims[0].anim : ''), filters: filters,
     codename:true,codenameMode:mode,codenameBeatInterval:Std.int(attrNum(node,'beatInterval',attrNum(node,'interval',2))),
     codenameBeatOffset:Std.int(attrNum(node,'beatOffset')),codenameZoomFactor:attrNum(node,'zoomfactor',1),
     codenameUpdateHitbox:attrBool(node,'updateHitbox'),codenameProperties:properties(node),codenameExtras:attributes(node)});
   }
   else if (node.nodeName != 'property') unknown.push(node.toString());
  }
  visit(xml,3);
  for (type in ['gfGroup','dadGroup','boyfriendGroup']) if (!added.contains(type)) objects.push({type: type});
  var pixel=false;for(ext in extensions) if(ext.path=='data/scripts/pixel') pixel=true;
  return {directory: '', defaultZoom: attrNum(xml, 'zoom', 1.05), stageUI: pixel ? 'pixel' : 'normal', boyfriend: positions.boyfriend, girlfriend: positions.girlfriend, opponent: positions.opponent,
   hide_girlfriend: false, camera_boyfriend: cameras.boyfriend, camera_opponent: cameras.opponent, camera_girlfriend: cameras.girlfriend, camera_speed: 1, objects: objects,
   codenameStartCam: [attrNum(xml, 'startCamPosX', Math.NaN), attrNum(xml, 'startCamPosY', Math.NaN)], codenamePositions: nativePositions,
   codenameExtensions:extensions,codenameUnknownNodes:unknown,codenameExtras:attributes(xml),codenameCharacterPoses:poses};
 }
}
