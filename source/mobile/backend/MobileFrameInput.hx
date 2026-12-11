package mobile.backend;

/** Runs after Flixel's keyboard and touch managers, before any mod onUpdate. */
class MobileFrameInput implements flixel.input.IFlxInputManager
{
 public function new() {}
 public function update():Void {MobileControls.advance();}
 public function reset():Void {MobileControls.releaseKeys();}
 public function onFocus():Void {}
 public function onFocusLost():Void {reset();}
 public function destroy():Void {reset();}
}
