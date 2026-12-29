package objects;

class MenuItem extends FlxSprite
{
	public var targetY:Float = 0;

	public function new(x:Float, y:Float, weekName:String = '', ?caption:String, ?artwork:String)
	{
		super(x, y);
		if (caption == null) loadGraphic(Paths.image('storymenu/' + weekName));
		else {
			var art = artwork == null ? null : Paths.image(artwork);
			if (art == null) renderCaption(caption);
			else {
				loadGraphic(art);
				var factor = Math.min(500 / Math.max(1,width), 110 / Math.max(1,height));
				scale.set(factor,factor);
				updateHitbox();
			}
		}
		antialiasing = ClientPrefs.data.antialiasing;
	}

	function renderCaption(caption:String):Void
	{
		var label = new FlxText(0,0,500,caption.toUpperCase(),32);
		label.setFormat(Paths.font('vcr.ttf'),32,FlxColor.WHITE,CENTER,OUTLINE,FlxColor.BLACK);
		label.borderSize = 3;
		label.drawFrame(true);
		loadGraphic(label.pixels.clone(),false,0,0,true);
		label.destroy();
	}

	public var isFlashing(default, set):Bool = false;
	private var _flashingElapsed:Float = 0;
	final _flashColor = 0xFF33FFFF;
	final flashes_ps:Int = 6;

	public function set_isFlashing(value:Bool = true):Bool
	{
		isFlashing = value;
		_flashingElapsed = 0;
		color = (isFlashing) ? _flashColor : FlxColor.WHITE;
		return isFlashing;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (isFlashing)
		{
			_flashingElapsed += elapsed;
			color = (Math.floor(_flashingElapsed * FlxG.updateFramerate * flashes_ps) % 2 == 0) ? _flashColor : FlxColor.WHITE;
		}
	}
}
