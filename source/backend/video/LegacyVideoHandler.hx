package backend.video;

#if VIDEOS_ALLOWED
import openfl.display.Bitmap;
import lime.app.Event;
import haxe.Int64;
import hxvlc.openfl.Video;

/** hxCodec 3.x API, implemented using the current hxvlc decoder. */
@:keep
class LegacyVideoHandler extends Bitmap
{
	public var native(default, null):Video;
	public var finishCallback:Void->Void;
	public var onEncounteredError(default, null):Event<Void->Void> = new Event<Void->Void>();
	public var disposed(default, null):Bool = false;
	var loaded:Bool = false;
	var savedVolume:Float = 1;
	public function new()
	{
		super();
		native = new Video(true);
		native.onMediaChanged.add(function(media) onMediaChanged.dispatch());
		native.visible = false;
		native.onFormatSetup.add(function() { if(!disposed) bitmapData = native.bitmapData; });
		native.onEndReached.add(function()
		{
			var callback = finishCallback;
			finishCallback = null;
			if(!disposed && callback != null) callback();
		});
		native.onEncounteredError.add(function(message:String)
		{
			if(disposed) return;
			if(PlayState.instance != null) PlayState.instance.addTextToDebug('Video: ' + message, FlxColor.RED); else trace('Video: ' + message);
			onEncounteredError.dispatch();
		});
		if(FlxG.game != null) FlxG.game.addChild(native);
	}
	public function load(location:String, ?options:Array<String>):Bool
	{
		if(disposed || location == null) return false;
		if(!FileSystem.exists(location) && location.indexOf('://') < 0)
		{
			var path = Paths.video(location);
			if(FileSystem.exists(path)) location = path;
		}
		return loaded = native.load(location, options);
	}
	/** Old hxCodec: 0 means success, -1 means failure. */
	public function play(?location:String, shouldLoop:Bool = false):Int
	{
		if(disposed) return -1;
		if(location != null && !load(location, shouldLoop ? ['input-repeat=65545'] : null)) return -1;
		return loaded && native.play() ? 0 : -1;
	}
	public function playVideo(location:String):Int return play(location);
	public function stop():Void { if(!disposed) native.stop(); }
	public function pause():Void { if(!disposed) native.pause(); }
	public function resume():Void { if(!disposed) native.resume(); }
	public function togglePaused():Void { if(!disposed) native.togglePaused(); }
	public function dispose():Void
	{
		if(disposed) return;
		disposed = true;
		finishCallback = null;
		if(native.parent != null) native.parent.removeChild(native);
		native.dispose();
		bitmapData = null;
	}
	public function destroy():Void dispose();
	public var onOpening(get, never):Event<Void->Void>;
	function get_onOpening() return native.onOpening;
	public var onPlaying(get, never):Event<Void->Void>;
	function get_onPlaying() return native.onPlaying;
	public var onStopped(get, never):Event<Void->Void>;
	function get_onStopped() return native.onStopped;
	public var onPaused(get, never):Event<Void->Void>;
	function get_onPaused() return native.onPaused;
	public var onEndReached(get, never):Event<Void->Void>;
	function get_onEndReached() return native.onEndReached;
	public var onTextureSetup(get, never):Event<Void->Void>;
	function get_onTextureSetup() return native.onFormatSetup;
	public var onFormatSetup(get, never):Event<Void->Void>;
	function get_onFormatSetup() return native.onFormatSetup;
	public var onMediaChanged(default,null):Event<Void->Void>=new Event<Void->Void>();
	public var videoWidth(get, never):Int;
	function get_videoWidth():Int return native.bitmapData == null ? 0 : native.bitmapData.width;
	public var videoHeight(get, never):Int;
	function get_videoHeight():Int return native.bitmapData == null ? 0 : native.bitmapData.height;
	public var time(get, set):Int;
	function get_time():Int return Int64.toInt(native.time);
	function set_time(value:Int):Int { native.time = Int64.ofInt(value); return value; }
	public var duration(get, never):Int;
	function get_duration():Int return Int64.toInt(native.duration);
	public var length(get, never):Int;
	function get_length():Int return Int64.toInt(native.length);
	public var position(get, set):Float;
	function get_position():Float return native.position;
	function set_position(value:Float):Float return native.position = value;
	public var rate(get, set):Float;
	function get_rate():Float return native.rate;
	function set_rate(value:Float):Float return native.rate = value;
	public var volume(get, set):Int;
	function get_volume():Int return Math.round(native.volume*100);
	function set_volume(value:Int):Int {native.volume=FlxMath.bound(value/100,0,1);return value;}
	public var mute(get, set):Bool;
	function get_mute():Bool return native.volume == 0;
	function set_mute(value:Bool):Bool
	{
		if(value) { if(native.volume > 0) savedVolume = native.volume; native.volume = 0; } else native.volume = savedVolume;
		return value;
	}
	public var isPlaying(get, never):Bool;
	function get_isPlaying():Bool return !disposed && native.isPlaying;
	public var isSeekable(get, never):Bool;
	function get_isSeekable():Bool return !disposed && native.isSeekable;
	public var canPause(get, never):Bool;
	function get_canPause():Bool return !disposed && loaded;
	public var mrl(get, never):String;
	function get_mrl():String return native.mrl;
}
#end
