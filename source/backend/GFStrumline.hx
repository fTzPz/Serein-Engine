package backend;
import objects.Note;
import objects.StrumNote;
import states.PlayState;
/** Native third line derived from the supplied Lua layout. */
@:access(states.PlayState)
class GFStrumline {
 public static function create(game:PlayState):Void {
  if(backend.codename.CodenameRuntime.lines.length>0) return;
  if(!game.hasIndependentGFNotes || backend.codename.CodenameCompat.active || game.gfStrums.length>0) return;
  var y=game.playerStrums.length>0 ? game.playerStrums.members[0].y : (ClientPrefs.data.downScroll ? FlxG.height-150 : 50);
  for(i in 0...4) {
   var arrow=new StrumNote(0,y,i,2);arrow.downScroll=ClientPrefs.data.downScroll;arrow.playAnim('static');
   game.gfStrums.add(arrow);game.strumLineNotes.add(arrow);
  }
  var ratio=game.getGameplaySafeWidth()/1280;
  var groups=ClientPrefs.data.middleScroll ? [game.opponentStrums,game.playerStrums,game.gfStrums] : [game.opponentStrums,game.gfStrums,game.playerStrums];
  var starts=[10.0,435.0,860.0];
  for(side in 0...groups.length) for(i in 0...groups[side].length)
   groups[side].members[i].x=game.getGameplaySafeX()+(starts[side]+100.75*i)*ratio;
  game.variables.set('extraStrums',game.gfStrums);
  for(i in 0...game.gfStrums.length) {
   game.setOnScripts('defaultGFStrumX'+i,game.gfStrums.members[i].x);
   game.setOnScripts('defaultGFStrumY'+i,game.gfStrums.members[i].y);
  }
 }
 public static function receptor(game:PlayState,note:Note):StrumNote {
  if(note.codenameLine>=0) return backend.codename.CodenameRuntime.receptor(game,note);
  return note.noteData>=0 && note.noteData<game.gfStrums.length ? game.gfStrums.members[note.noteData] : null;
 }
 public static function confirm(game:PlayState,note:Note):Void {
  var arrow=receptor(game,note);if(arrow==null)return;arrow.playAnim('confirm',true);arrow.resetAnim=0.15/Math.max(0.01,game.playbackRate);
 }
}
