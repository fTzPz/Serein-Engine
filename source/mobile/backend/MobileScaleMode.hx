package mobile.backend;

import flixel.system.scaleModes.BaseScaleMode;

/**
 * @author Karim Akra, adapted for Plus Engine
 */
class MobileScaleMode extends BaseScaleMode
{
	public static var allowInfinityDisplay(default, set):Bool = true;

	public static inline function getSafeWidth():Float
		return Math.max(1, FlxG.width - AndroidScreen.left - AndroidScreen.right);

	public static inline function getSafeHeight():Float
		return Math.max(1, FlxG.height - AndroidScreen.top - AndroidScreen.bottom);

	public static inline function getScreenWidth():Float
		return FlxG.width;

	public static inline function getScreenHeight():Float
		return FlxG.height;

	public static inline function getHorizontalOffset():Float
		return AndroidScreen.left;

	public static inline function getVerticalOffset():Float
		return AndroidScreen.top;

	public static inline function safeX(x:Float):Float
		return AndroidScreen.left + x;

	public static inline function safeY(y:Float):Float
		return AndroidScreen.top + y;

	public static inline function safeCenterX(width:Float):Float
		return safeX((getSafeWidth() - width) / 2);

	public static inline function safeCenterY(height:Float):Float
		return safeY((getSafeHeight() - height) / 2);

	override function updateGameSize(Width:Int, Height:Int):Void
	{
		if (ClientPrefs.data.infinityDisplay && allowInfinityDisplay)
		{
			super.updateGameSize(Width, Height);
		}
		else
		{
			var ratio:Float = FlxG.width / FlxG.height;
			var realRatio:Float = Width / Height;

			var scaleY:Bool = realRatio < ratio;

			if (scaleY)
			{
				gameSize.x = Width;
				gameSize.y = Math.floor(gameSize.x / ratio);
			}
			else
			{
				gameSize.y = Height;
				gameSize.x = Math.floor(gameSize.y * ratio);
			}
		}
	}

	override function updateGamePosition():Void
	{
		if (ClientPrefs.data.infinityDisplay && allowInfinityDisplay)
			FlxG.game.x = FlxG.game.y = 0;
		else
			super.updateGamePosition();
	}

	@:noCompletion
	private static function set_allowInfinityDisplay(value:Bool):Bool
	{
		allowInfinityDisplay = value;
		FlxG.scaleMode = new MobileScaleMode();
		return value;
	}
}
