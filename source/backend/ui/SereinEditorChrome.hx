package backend.ui;

/** Fixed editor heading and genuine action buttons; no editor data is owned here. */
class SereinEditorChrome extends FlxSpriteGroup
{
	public var background(default, null):FlxSprite;
	public var titleText(default, null):FlxText;
	public var statusText(default, null):FlxText;
	var actions:Array<PsychUIButton> = [];
	var barHeight:Int;

	public function new(title:String, subtitle:String = '', height:Int = 64)
	{
		super();
		barHeight = height;
		scrollFactor.set();
		background = new FlxSprite().makeGraphic(FlxG.width, height, SereinEditorTheme.BASE);
		add(background);
		var edge = new FlxSprite(0, height - 2).makeGraphic(FlxG.width, 2, SereinEditorTheme.ACCENT);
		edge.alpha = 0.65;
		add(edge);
		titleText = new FlxText(20, 10, FlxG.width - 40, 'SEREIN / ' + title.toUpperCase(), 18);
		titleText.color = SereinEditorTheme.TEXT;
		add(titleText);
		statusText = new FlxText(20, 36, FlxG.width - 40, subtitle, 12);
		statusText.color = SereinEditorTheme.MUTED;
		add(statusText);
	}

	public function addAction(label:String, callback:Void->Void, width:Int = 88, accent:Bool = false):PsychUIButton
	{
		var button = new PsychUIButton(0, 0, label, callback, width, 32);
		button.text.size = 12;
		button.resize(width, 32);
		SereinEditorTheme.styleButton(button, accent);
		actions.push(button);
		add(button);
		var total:Float = 0;
		for(action in actions) total += action.bg.width + 8;
		var nextX:Float = x + FlxG.width - 12 - total;
		for(action in actions)
		{
			action.setPosition(nextX, y + (barHeight - 32) / 2);
			nextX += action.bg.width + 8;
		}
		titleText.fieldWidth = statusText.fieldWidth = Math.max(80, FlxG.width - total - 48);
		return button;
	}

	public function setStatus(text:String):Void
	{
		if(statusText.text != text) statusText.text = text;
	}

	public function overlapsMouse():Bool
	{
		return visible && exists && FlxG.mouse.overlaps(background, camera);
	}
}
