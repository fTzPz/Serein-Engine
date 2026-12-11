package backend.video;

#if VIDEOS_ALLOWED
import flixel.graphics.FlxGraphic;
@:keep
class LegacyVideoSprite extends FlxSprite
{
	public var bitmap(default, null):LegacyVideoHandler;
	var disposed:Bool = false;
	var resumeOnFocus:Bool = false;
	public function new(x:Float = 0, y:Float = 0)
	{
		super(x,y);
		makeGraphic(1,1,FlxColor.TRANSPARENT);
		bitmap = new LegacyVideoHandler();
		bitmap.onTextureSetup.add(function()
		{
			if(!disposed && bitmap.bitmapData != null)
				loadGraphic(FlxGraphic.fromBitmapData(bitmap.bitmapData, false, null, false));
		});
		FlxG.signals.focusLost.add(onFocusLost);
		FlxG.signals.focusGained.add(onFocusGained);
	}
	public function play(?location:String, shouldLoop:Bool = false):Int return disposed ? -1 : bitmap.play(location,shouldLoop);
	public function load(location:String, ?options:Array<String>):Bool return !disposed && bitmap.load(location,options);
	public function stop():Void { if(!disposed) bitmap.stop(); }
	public function pause():Void { if(!disposed) bitmap.pause(); }
	public function resume():Void { if(!disposed) bitmap.resume(); }
	public function togglePaused():Void { if(!disposed) bitmap.togglePaused(); }
	function onFocusLost():Void { resumeOnFocus = !disposed && FlxG.autoPause && bitmap.isPlaying; if(resumeOnFocus) pause(); }
	function onFocusGained():Void { if(resumeOnFocus) resume(); resumeOnFocus = false; }
	public var finishCallback(get, set):Void->Void;
	function get_finishCallback():Void->Void return bitmap.finishCallback;
	function set_finishCallback(value:Void->Void):Void->Void return bitmap.finishCallback = value;
	public var volume(get, set):Int;
	function get_volume():Int return bitmap.volume;
	function set_volume(value:Int):Int return bitmap.volume = value;
	override public function update(elapsed:Float):Void
	{
		#if FLX_SOUND_SYSTEM
		if(!disposed) bitmap.volume = Std.int((FlxG.sound.muted ? 0 : 1) * FlxG.sound.volume * 100);
		#end
		super.update(elapsed);
	}
	override public function kill():Void { pause(); super.kill(); }
	override public function revive():Void { super.revive(); resume(); }
	override public function destroy():Void
	{
		if(disposed) return;
		disposed = true;
		FlxG.signals.focusLost.remove(onFocusLost);
		FlxG.signals.focusGained.remove(onFocusGained);
		bitmap.dispose();
		super.destroy();
	}
}
#end
