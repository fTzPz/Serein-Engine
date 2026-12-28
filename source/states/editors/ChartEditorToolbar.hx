package states.editors;

import options.OptionsMenuTheme;

private typedef ChartToolbarItem =
{
	var id:String;
	var background:FlxSprite;
	var text:FlxText;
	var enabled:Bool;
}

/** Directly tappable transport and editing commands, shared by both chart modes. */
class ChartEditorToolbar extends FlxSpriteGroup
{
	public static inline var HEIGHT:Int = 44;
	var items:Array<ChartToolbarItem> = [];
	var pendingAction:String = null;
	var pointer:FlxPoint = new FlxPoint();
	var songTime:FlxText;

	public function new()
	{
		super();
		scrollFactor.set();
		add(new FlxSprite().makeGraphic(FlxG.width, HEIGHT, OptionsMenuTheme.panelHeaderColor()));
		add(new FlxSprite(0, HEIGHT - 2).makeGraphic(FlxG.width, 2, OptionsMenuTheme.current().accent));
		add(EditorTheme.label(12, 13, 150, 'SEREIN / CHART', 14));
		var ids = ['play', 'preview', 'save', 'check', 'undo', 'redo', 'generator', 'tool', 'mode', 'help', 'camera', 'back'];
		var labels = ['Play', 'Preview', 'Save', 'Check', 'Undo', 'Redo', 'Generator', 'Tool: Place', 'Mode: Simple', 'Help', 'Camera Editor', 'Back'];
		var widths = [68, 78, 60, 62, 52, 52, 88, 92, 110, 56, 114, 60];
		var x:Float = 172;
		for (i in 0...ids.length)
		{
			var bg = new FlxSprite(x, 4).makeGraphic(widths[i], 34, FlxColor.WHITE);
			bg.color = OptionsMenuTheme.cardFill(false);
			add(bg);
			var label = EditorTheme.label(x, 14, widths[i], labels[i], 13);
			label.alignment = CENTER;
			add(label);
			items.push({id: ids[i], background: bg, text: label, enabled: true});
			x += widths[i] + 8;
		}
		songTime = EditorTheme.label(x + 4, 14, Math.max(0, FlxG.width - x - 10), '', 13, OptionsMenuTheme.footerTextColor());
		add(songTime);
	}

	public function refresh(playing:Bool, hasAudio:Bool, canUndo:Bool, canRedo:Bool, simple:Bool, selecting:Bool, time:String):Void
	{
		for (item in items)
		{
			switch (item.id)
			{
				case 'play': item.text.text = playing ? 'Pause' : 'Play'; item.enabled = hasAudio;
				case 'preview': item.enabled = hasAudio;
				case 'undo': item.enabled = canUndo;
				case 'redo': item.enabled = canRedo;
				case 'tool': item.text.text = selecting ? 'Tool: Select' : 'Tool: Place';
				case 'mode': item.text.text = simple ? 'Mode: Simple' : 'Mode: Advanced';
			}
			item.background.alpha = item.text.alpha = item.enabled ? 1 : 0.4;
		}
		songTime.text = time;
	}

	public function consumeAction():String
	{
		var result = pendingAction;
		pendingAction = null;
		return result;
	}

	public function coversPointer():Bool
	{
		FlxG.mouse.getScreenPosition(camera, pointer);
		return visible && pointer.y >= 0 && pointer.y < HEIGHT;
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (FlxG.state.subState != null) return;
		var hovered = -1;
		#if !mobile
		FlxG.mouse.getScreenPosition(camera, pointer);
		hovered = itemAt(pointer.x, pointer.y);
		if (FlxG.mouse.justPressed) activate(hovered);
		#else
		for (touch in FlxG.touches.list) if (touch.justPressed)
		{
			touch.getScreenPosition(camera, pointer);
			var index = itemAt(pointer.x, pointer.y);
			if (index >= 0) { activate(index); break; }
		}
		#end
		for (i => item in items)
		{
			item.background.color = OptionsMenuTheme.cardFill(i == hovered && item.enabled);
			item.text.color = i == hovered && item.enabled ? OptionsMenuTheme.current().accent : OptionsMenuTheme.titleColor();
		}
	}

	function itemAt(x:Float, y:Float):Int
	{
		for (i => item in items)
			if (x >= item.background.x && x < item.background.x + item.background.width && y >= item.background.y && y < item.background.y + item.background.height) return i;
		return -1;
	}

	function activate(index:Int):Void
	{
		if (index < 0 || !items[index].enabled || pendingAction != null) return;
		PsychUIInputText.focusOn = null;
		pendingAction = items[index].id;
	}
}
