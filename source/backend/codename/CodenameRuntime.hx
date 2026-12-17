package backend.codename;

import objects.Character;
import objects.Note;
import backend.Controls;
import objects.StrumNote;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.sound.FlxSound;

/** Physical lanes are shared by every script, camera event and generated note. */
@:access(states.PlayState)
class CodenameRuntime
{
 public static var lines:Array<CodenameGameplayLine> = [];
 public static var extraVocals:Array<FlxSound> = [];
 static var extraActors:Array<Character> = [];

 public static function setup(game:PlayState, stage:Dynamic):Void
 {
  clear();
  var native=CodenameCompat.active && CodenameData.nativeChart(CodenameCompat.chart);
  var raw=native ? CodenameData.list(CodenameCompat.chart.strumLines) : backend.ChartStrumlines.list(PlayState.SONG);
  if(raw.length==0) return;
  CodenameCompat.resetCamera(game.defaultCamZoom);
  for (i in 0...raw.length)
  {
   var data=raw[i], role=Std.int(CodenameData.number(data.type));
   var line=new CodenameGameplayLine(i,role,data); lines.push(line);
   var first=true;
   for(j in 0...i) if(Std.int(CodenameData.number(raw[j].type))==role) first=false;
   if(first && role==1) line.strums=game.playerStrums;
   else if(first && role==0) line.strums=game.opponentStrums;
   else if(first && role==2) line.strums=game.gfStrums;
   var group=role==1 ? game.boyfriendGroup : role==0 ? game.dadGroup : game.gfGroup;
   var primary=role==1 ? game.boyfriend : role==0 ? game.dad : game.gf;
   var positions:Dynamic=Reflect.field(stage,'codenamePositions');
   var poses:Map<String,Dynamic>=native ? Reflect.field(stage,'codenameCharacterPoses') : null;
   var position=data.position==null ? (role==1 ? 'boyfriend' : role==0 ? 'dad' : 'girlfriend') : Std.string(data.position);
   var pos:Array<Dynamic>=positions==null ? null : Reflect.field(positions,position);
   var x=pos==null ? group.x : CodenameData.number(pos[0]);
   var y=pos==null ? group.y : CodenameData.number(pos[1]);
   var chars=CodenameData.list(data.characters);
   if(first && chars.length==0 && primary!=null) primary.visible=false;
   for (j in 0...chars.length)
   {
    var actor:Character;
    if(first && j==0 && primary!=null) actor=primary;
    else
    {
     actor=new Character(0,0,Std.string(chars[j]),role==1);
     group.add(actor); extraActors.push(actor);
    }
    // A named actor can have its own placement even when several share one line.
    var pose = poses == null ? null : poses.get(Std.string(chars[j]));
    if (pose == null && poses != null) pose = poses.get(position);
    if (pose != null && pose.scaleX != null) {
     actor.setPosition(pose.x + j*pose.spacingX + actor.positionArray[0] + CodenameData.number(data.actorX),
      pose.y + j*pose.spacingY + actor.positionArray[1] + CodenameData.number(data.actorY));
     actor.scale.set(actor.scale.x * pose.scaleX,actor.scale.y * pose.scaleY);
     actor.scrollFactor.set(pose.scrollX,pose.scrollY);
     actor.alpha *= pose.alpha;
     actor.angle += pose.angle;
     actor.cameraOffset.set(actor.cameraOffset.x + pose.camxoffset,actor.cameraOffset.y + pose.camyoffset);
     if (pose.flip != null) actor.flipX = pose.flip;
    } else actor.setPosition(x+actor.positionArray[0]+CodenameData.number(data.actorX)+j*CodenameData.number(data.actorSpacing,native ? 0 : 160),y+actor.positionArray[1]+CodenameData.number(data.actorY));
    line.characters.push(actor);
   }
  }
  Controls.splitPlayerInputs=lines.filter(line->inputPlayer(line.ID)==2).length>0;
 }

 public static function getLine(id:Int):CodenameGameplayLine return id<0 || id>=lines.length ? null : lines[id];
 public static function inputPlayer(id:Int):Int {
  var line=getLine(id);return line==null ? 1 : backend.ChartStrumlines.player(line.data,PlayState.opponentMode,PlayState.coopMode);
 }
 public static function isPlayerLine(id:Int,fallback:Bool):Bool return getLine(id)==null ? fallback : inputPlayer(id)>0;
 public static function lineFor(note:Note):CodenameGameplayLine return getLine(note.codenameLine);
 public static function actors():Array<Character>
 {
  var result:Array<Character>=[];
  for(line in lines) for(actor in line.characters) if(!result.contains(actor)) result.push(actor);
  return result;
 }

 public static function applyStrums(game:PlayState):Void
 {
  for(line in lines)
  {
   if(line.strums.length==0) for(i in 0...4)
   {
    var arrow=new StrumNote(0,ClientPrefs.data.downScroll ? FlxG.height-150 : 50,i,0);
    arrow.downScroll=ClientPrefs.data.downScroll;
    line.strums.add(arrow); game.strumLineNotes.add(arrow);
   }
   var d=line.data, scale=CodenameData.number(d.strumScale,1), spacing=CodenameData.number(d.strumSpacing,1);
   var ratio=CodenameData.number(d.strumLinePos,line.role==1 ? 0.75 : line.role==2 ? 0.5 : 0.25);
   var start=CodenameData.strumStart(FlxG.width,ratio,scale,spacing);
   var pos=CodenameData.list(d.strumPos);
   if(pos.length>0 && CodenameData.number(pos[0])!=0) start=CodenameData.number(pos[0]);
   for(i in 0...line.strums.length)
   {
    var arrow=line.strums.members[i];
    arrow.scale.x*=scale; arrow.scale.y*=scale; arrow.updateHitbox();
    arrow.x=start+i*Note.swagWidth*scale*spacing;
    if(pos.length>1) arrow.y=CodenameData.number(pos[1]);
    arrow.visible=line.visible; arrow.alpha=1;
    #if HSCRIPT_ALLOWED CodenameScripting.strumCreated(arrow,line.ID,i); #end
   }
  }
 }

 public static function receptor(game:PlayState,note:Note):StrumNote
 {
  var line=lineFor(note);
  var group=line==null ? (note.mustPress ? game.playerStrums : game.opponentStrums) : line.strums;
  return group.members[note.noteData];
 }

 public static function scrollRatio(game:PlayState,note:Note):Float
 {
  var line=lineFor(note);
  return line==null || line.scrollSpeed<=0 ? 1 : line.scrollSpeed/PlayState.SONG.speed;
 }

 public static function hit(game:PlayState,note:Note):Bool
 {
  var line=lineFor(note); if(line==null) return false;
  if(!note.noAnimation) for(actor in line.characters)
  {
   #if HSCRIPT_ALLOWED
   var sing=new backend.codename.CodenameScript.CodenameEvent();sing.note=note;sing.direction=note.noteData;sing.animSuffix=note.animSuffix;
   CodenameScripting.characterEvent(actor,'onPlaySingAnim',sing);if(sing.cancelled) continue;
   #end
   var anim=game.singAnimations[note.noteData]+note.animSuffix;
   if(note.noteType=='Hey!' && actor.hasAnimation(line.role==2 ? 'cheer' : 'hey'))
   {
    anim=line.role==2 ? 'cheer' : 'hey'; actor.specialAnim=true; actor.heyTimer=0.6;
   }
   if(note.isSustainNote && actor.hasAnimation(anim+'-hold')) anim+='-hold';
   if(!note.isSustainNote || actor.getAnimationName()!=anim) actor.playAnim(anim,true);
   actor.holdTimer=0;
  }
  var arrow=receptor(game,note);
  if(arrow!=null) { arrow.playAnim('confirm',true); arrow.resetAnim=Conductor.stepCrochet*1.25/1000/game.playbackRate; }
  return true;
 }

 public static function updateInputs(game:PlayState):Void
 {
  if(game.cpuControlled || game.paused || game.inCutscene || !game.generatedMusic || game.endingSong) return;
  var controls=new CodenameControls(2);
  for(key in 0...4) if(controls.getJustPressed(Controls.GAMEPLAY_KEY_NAMES[key])) {
   var best:Note=null;
   for(note in game.notes.members) if(note!=null && note.mustPress && inputPlayer(note.codenameLine)==2 && !note.isSustainNote && note.canBeHit && !note.tooLate && !note.wasGoodHit && !note.blockHit && note.noteData==key)
    if(best==null || PlayState.sortHitNotes(note,best)<0) best=note;
   if(best!=null) {
    var time=best.strumTime;
    for(note in game.notes.members.copy()) if(note!=null && note.mustPress && inputPlayer(note.codenameLine)==2 && !note.isSustainNote && !note.wasGoodHit && !note.blockHit && note.canBeHit && note.noteData==key && Math.abs(note.strumTime-time)<1) game.goodNoteHit(note);
   }
  }
 }
 public static function held(note:Note,fallback:Bool):Bool
  return inputPlayer(note.codenameLine)==2 ? new CodenameControls(2).getPressed(Controls.GAMEPLAY_KEY_NAMES[note.noteData]) : fallback;

 public static function beat(beat:Int):Void
 {
  for(actor in extraActors)
   if(!actor.stunned && (!actor.getAnimationName().startsWith('sing') || actor.holdTimer>=Conductor.stepCrochet*0.0011*actor.singDuration) && beat%actor.danceEveryNumBeats==0) actor.dance();
 }

 public static function loadAudio(game:PlayState):Void
 {
  for(sound in extraVocals) {FlxG.sound.list.remove(sound);sound.destroy();}
  extraVocals=[];
  if(!CodenameCompat.active || lines.length==0 || PlayState.SONG.needsVoices==false
    || game.songAudio==null || game.songAudio.mode!='split') return;
  var used:Array<String>=game.songAudio.vocalPaths().filter(path->path!=null);
  for(line in lines)
  {
   if(line.data.vocalsSuffix==null) continue;
   var path=CodenameCompat.lineAudioPath(line.ID);
   if(path==null || used.contains(path)) continue;
   // Additional native strumlines share the selected song namespace too.
   if(haxe.io.Path.directory(path)!=game.songAudio.directory) continue;
   used.push(path);
   var resource=backend.SongAudio.load(path);if(resource==null) continue;
   var sound=new FlxSound().loadEmbedded(resource);
   extraVocals.push(sound); FlxG.sound.list.add(sound);
  }
 }
 public static function syncAudio(game:PlayState,time:Float,playing:Bool):Void
 {
  backend.SongAudioPlayback.sync(extraVocals,time,playing,game.playbackRate);
 }
 public static function pauseAudio():Void for(sound in extraVocals) sound.pause();
 public static function clear():Void
 {
  for(sound in extraVocals) {FlxG.sound.list.remove(sound);sound.destroy();}
  extraVocals=[]; lines=[]; extraActors=[];Controls.splitPlayerInputs=false;
 }
}

@:keep class CodenameGameplayLine
{
 public var ID:Int;
 public var role:Int;
 public var data:Dynamic;
 public var characters:Array<Character>=[];
 public var strums:FlxTypedGroup<StrumNote>=new FlxTypedGroup<StrumNote>();
 public var scrollSpeed:Float;
 public var visible(default,set):Bool;
 function set_visible(value:Bool):Bool { visible=value; for(arrow in strums.members) if(arrow!=null) arrow.visible=value; return value; }
 public function new(id:Int,role:Int,data:Dynamic)
 {
  ID=id; this.role=role; this.data=data; visible=data.visible!=false;
  scrollSpeed=CodenameData.number(data.scrollSpeed,-1);
 }
}
