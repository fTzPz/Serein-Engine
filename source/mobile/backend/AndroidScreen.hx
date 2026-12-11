package mobile.backend;

/** Projects the Android display safe area into the current Flixel viewport. */
class AndroidScreen
{
	public static var left(default, null):Float = 0;
	public static var top(default, null):Float = 0;
	public static var right(default, null):Float = 0;
	public static var bottom(default, null):Float = 0;
	static var installed:Bool = false;
	static var failed:Bool = false;
	#if android
	static var refreshNative:Void->Void;
	static var readNative:Void->Array<Int>;
	#end

	public static function install():Void
	{
		#if android
		if (!installed)
		{
			installed = true;
			FlxG.signals.preUpdate.add(refresh);
			lime.app.Application.current.window.onFocusIn.add(requestRefresh);
		}
		requestRefresh();
		#end
	}

	public static function requestRefresh():Void
	{
		#if android
		try
		{
			var bridge = 'org/serein/engine/SafeAreaBridge';
			if (refreshNative == null) refreshNative = lime.system.JNI.createStaticMethod(bridge, 'refresh', '()V');
			if (readNative == null) readNative = lime.system.JNI.createStaticMethod(bridge, 'snapshot', '()[I');
			refreshNative();
			refresh();
		}
		catch (error:Dynamic) report(error);
		#end
	}

	public static function refresh():Void
	{
		#if android
		if (failed || readNative == null || FlxG.game == null || FlxG.scaleMode == null) return;
		try
		{
			var values = readNative();
			if (values == null || values.length < 6 || values[4] <= 0 || values[5] <= 0) return;
			var mode = FlxG.scaleMode;
			if (mode.scale.x <= 0 || mode.scale.y <= 0 || mode.deviceSize.x <= 0 || mode.deviceSize.y <= 0) return;
			var unitX = mode.deviceSize.x / values[4];
			var unitY = mode.deviceSize.y / values[5];
			left = clamp((values[0] * unitX - FlxG.game.x) / mode.scale.x, FlxG.width);
			top = clamp((values[1] * unitY - FlxG.game.y) / mode.scale.y, FlxG.height);
			right = clamp(FlxG.width - (mode.deviceSize.x - values[2] * unitX - FlxG.game.x) / mode.scale.x, FlxG.width - left);
			bottom = clamp(FlxG.height - (mode.deviceSize.y - values[3] * unitY - FlxG.game.y) / mode.scale.y, FlxG.height - top);
		}
		catch (error:Dynamic) report(error);
		#end
	}

	static inline function clamp(value:Float, limit:Float):Float
		return Math.isFinite(value) ? Math.max(0, Math.min(value, limit)) : 0;

	static function report(error:Dynamic):Void
	{
		if (!failed) backend.Startup.mark('Android safe-area query failed: ' + Std.string(error));
		failed = true;
		left = top = right = bottom = 0;
	}
}
