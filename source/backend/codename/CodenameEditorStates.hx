package backend.codename;

/** Keep native editor imports callable with Codename's constructor arguments. */
class CodenameCharter extends states.editors.ChartingState
{
 public function new(?song:String,?difficulty:String,?variation:Dynamic,fromPlayState:Bool=false) {
  if(song!=null) states.PlayState.loadSong(song,difficulty,variation);
  super(true);
 }
}
