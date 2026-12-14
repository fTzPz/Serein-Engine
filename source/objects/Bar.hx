package objects;

import flixel.math.FlxRect;

class Bar extends FlxSpriteGroup
{
	public var leftBar:FlxSprite;
	public var rightBar:FlxSprite;
	public var bg:FlxSprite;
	public var valueFunction:Void->Float = null;
	// Legacy FlxBar API: a script can drive the visual bar independently
	// from the actual gameplay health value.
	public var parent:Dynamic = null;
	public var parentVariable:String = null;
	public var numDivisions(default, set):Int = 100;
	var parentTracksPosition:Bool = false;
	var parentOffsetX:Int = 0;
	var parentOffsetY:Int = 0;
	var useLegacyDivisions:Bool = false;
	public var percent(default, set):Float = 0;
	public var bounds:Dynamic = {min: 0, max: 1};
	public var leftToRight(default, set):Bool = true;
	public var barCenter(default, null):Float = 0;

	// you might need to change this if you want to use a custom bar
	public var barWidth(default, set):Int = 1;
	public var barHeight(default, set):Int = 1;
	public var barOffset:FlxPoint = new FlxPoint(3, 3);

	public var smoothPercent:Float = 0; 

	public function new(x:Float, y:Float, image:String = 'healthBar', valueFunction:Void->Float = null, boundX:Float = 0, boundY:Float = 1)
	{
		super(x, y);
		
		this.valueFunction = valueFunction;
		setBounds(boundX, boundY);
		
		bg = new FlxSprite().loadGraphic(Paths.image(image));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		barWidth = Std.int(bg.width - 6);
		barHeight = Std.int(bg.height - 6);

		leftBar = new FlxSprite().makeGraphic(Std.int(bg.width), Std.int(bg.height), FlxColor.WHITE);
		//leftBar.color = FlxColor.WHITE;
		leftBar.antialiasing = antialiasing = ClientPrefs.data.antialiasing;

		rightBar = new FlxSprite().makeGraphic(Std.int(bg.width), Std.int(bg.height), FlxColor.WHITE);
		rightBar.color = FlxColor.BLACK;
		rightBar.antialiasing = ClientPrefs.data.antialiasing;

		add(leftBar);
		add(rightBar);
		add(bg);
		regenerateClips();
	}

	public var enabled:Bool = true;
	override function update(elapsed:Float) {
		if(!enabled)
		{
			super.update(elapsed);
			return;
		}

		if(parent != null && parentVariable != null)
		{
			refreshParent();
			// The bound property may already be interpolated by the script.
			// Do not introduce a second smoothing layer.
			smoothPercent = percent;
			updateBar();
			super.update(elapsed);
			return;
		}
		if(valueFunction != null)
		{
			var value:Null<Float> = FlxMath.remapToRange(FlxMath.bound(valueFunction(), bounds.min, bounds.max), bounds.min, bounds.max, 0, 100);
			percent = (value != null ? value : 0);
		}
		else percent = 0;

		// Interpolación suave si está habilitada
		if(ClientPrefs.data.smoothHealthBar) {
			smoothPercent = FlxMath.lerp(smoothPercent, percent, 1 - Math.pow(0.9, Math.max(0, elapsed) * 60));
			updateBarSmooth();
		}

		super.update(elapsed);
	}
	
	public function updateBarSmooth()
    {
    if(leftBar == null || rightBar == null) return;

    leftBar.setPosition(bg.x, bg.y);
    rightBar.setPosition(bg.x, bg.y);

    var leftSize:Float = 0;
    if(leftToRight) leftSize = FlxMath.lerp(0, barWidth, renderPercent(smoothPercent) / 100);
    else leftSize = FlxMath.lerp(0, barWidth, 1 - renderPercent(smoothPercent) / 100);

    leftBar.clipRect.width = leftSize;
    leftBar.clipRect.height = barHeight;
    leftBar.clipRect.x = barOffset.x;
    leftBar.clipRect.y = barOffset.y;

    rightBar.clipRect.width = barWidth - leftSize;
    rightBar.clipRect.height = barHeight;
    rightBar.clipRect.x = barOffset.x + leftSize;
    rightBar.clipRect.y = barOffset.y;

    barCenter = leftBar.x + leftSize + barOffset.x;

    leftBar.clipRect = leftBar.clipRect;
    rightBar.clipRect = rightBar.clipRect;
    }
	
	public function setParent(parentRef:Dynamic, variable:String, track:Bool = false, offsetX:Int = 0, offsetY:Int = 0):Void
	{
		parent = parentRef;
		parentVariable = variable;
		parentTracksPosition = track;
		parentOffsetX = offsetX;
		parentOffsetY = offsetY;
		refreshParent();
		smoothPercent = percent;
		updateBar();
	}

	function refreshParent():Void
	{
		if(parent == null || parentVariable == null || parentVariable == '') return;
		var raw:Dynamic = Reflect.getProperty(parent, parentVariable);
		if(Std.isOfType(raw, Float) || Std.isOfType(raw, Int))
		{
			var value:Float = raw;
			if(Math.isFinite(value) && bounds.max > bounds.min)
				percent = FlxMath.remapToRange(FlxMath.bound(value, bounds.min, bounds.max), bounds.min, bounds.max, 0, 100);
		}
		if(parentTracksPosition)
		{
			var px:Dynamic = Reflect.getProperty(parent, 'x');
			var py:Dynamic = Reflect.getProperty(parent, 'y');
			if((Std.isOfType(px, Float) || Std.isOfType(px, Int)) && (Std.isOfType(py, Float) || Std.isOfType(py, Int)))
				setPosition((px:Float) + parentOffsetX, (py:Float) + parentOffsetY);
		}
	}

	function set_numDivisions(value:Int):Int
	{
		numDivisions = value > 0 ? value : 100;
		useLegacyDivisions = true;
		if(leftBar != null && rightBar != null) updateBar();
		return numDivisions;
	}

	function renderPercent(value:Float):Float
	{
		var bounded = FlxMath.bound(value, 0, 100);
		return useLegacyDivisions ? Math.floor(bounded / 100 * numDivisions + 0.0000001) * 100 / numDivisions : bounded;
	}

	public function setBounds(min:Float, max:Float)
	{
		bounds.min = min;
		bounds.max = max;
	}

	public function setColors(left:FlxColor = null, right:FlxColor = null)
	{
		if (left != null)
			leftBar.color = left;
		if (right != null)
			rightBar.color = right;
	}

	/**
	 * Psych Engine compatibility alias.
	 * Sets the bar colors and refreshes the current fill state.
	 */
	public function createFilledBar(left:FlxColor = null, right:FlxColor = null)
	{
		setColors(left, right);
		updateBar();
	}

	public function updateBar()
	{
		if(leftBar == null || rightBar == null) return;

		leftBar.setPosition(bg.x, bg.y);
		rightBar.setPosition(bg.x, bg.y);

		var leftSize:Float = 0;
		if(leftToRight) leftSize = FlxMath.lerp(0, barWidth, renderPercent(percent) / 100);
		else leftSize = FlxMath.lerp(0, barWidth, 1 - renderPercent(percent) / 100);

		leftBar.clipRect.width = leftSize;
		leftBar.clipRect.height = barHeight;
		leftBar.clipRect.x = barOffset.x;
		leftBar.clipRect.y = barOffset.y;

		rightBar.clipRect.width = barWidth - leftSize;
		rightBar.clipRect.height = barHeight;
		rightBar.clipRect.x = barOffset.x + leftSize;
		rightBar.clipRect.y = barOffset.y;

		barCenter = leftBar.x + leftSize + barOffset.x;

		// flixel is retarded
		leftBar.clipRect = leftBar.clipRect;
		rightBar.clipRect = rightBar.clipRect;
	}

	public function regenerateClips()
	{
		if(leftBar != null)
		{
			leftBar.setGraphicSize(Std.int(bg.width), Std.int(bg.height));
			leftBar.updateHitbox();
			leftBar.clipRect = new FlxRect(0, 0, Std.int(bg.width), Std.int(bg.height));
		}
		if(rightBar != null)
		{
			rightBar.setGraphicSize(Std.int(bg.width), Std.int(bg.height));
			rightBar.updateHitbox();
			rightBar.clipRect = new FlxRect(0, 0, Std.int(bg.width), Std.int(bg.height));
		}
		updateBar();
	}

	private function set_percent(value:Float)
	{
		var doUpdate:Bool = false;
		if(value != percent) doUpdate = true;
		percent = value;

		if(doUpdate && !ClientPrefs.data.smoothHealthBar) updateBar();
		return value;
	}

	private function set_leftToRight(value:Bool)
	{
		leftToRight = value;
		if(ClientPrefs.data.smoothHealthBar) updateBarSmooth();
		else updateBar();
		return value;
	}

	private function set_barWidth(value:Int)
	{
		barWidth = value;
		regenerateClips();
		return value;
	}

	private function set_barHeight(value:Int)
	{
		barHeight = value;
		regenerateClips();
		return value;
	}
}
