package backend.codename;

/** Script-created screens stay in the active Codename mod and use data/states. */
class CodenameModState extends MusicBeatState
{

 public var data:Dynamic;
 public function new(name:String,?data:Dynamic) {
  super();scriptName=CodenameData.safePath(name);this.data=data;
 }
}

class CodenameModSubState extends MusicBeatSubstate
{
 public var scriptName:String;
 public var data:Dynamic;
 public function new(name:String,?data:Dynamic) {
  super();scriptName=CodenameData.safePath(name);this.data=data;
 }
}

/** Original mod menus open the picker as a substate. Enter our shared picker. */
class CodenameModSwitchMenu extends MusicBeatSubstate
{
 public function new() {super();}
 override public function create():Void
 {
  super.create();
  MusicBeatState.switchState(new states.CodenameModsState());
 }
}

/** Native menus open EditorPicker with openSubState, not switchState. */
class CodenameEditorPicker extends MusicBeatSubstate
{
 public function new() {super();}
 override public function create():Void
 {
  super.create();
  MusicBeatState.switchState(new states.editors.MasterEditorMenu());
 }
}
