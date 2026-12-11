package states.editors;

import options.OptionsMenuTheme;

/** A common toolbar; each editor still owns its data, save and exit logic. */
class EditorWorkspace extends FlxSpriteGroup
{
	var panels:Array<PsychUIBox>;
	var guide:String;
	var editorTitle:String;
	var buttons:Array<FlxSprite> = [];
	var buttonLabels:Array<FlxText> = [];
	var status:FlxText;
	var backRequested:Bool = false;
	var saveRequested:Bool = false;
	var guideRequested:Bool = false;
	var pointer:FlxPoint = new FlxPoint();

	public function new(title:String, guide:String, ?panels:Array<PsychUIBox>)
	{
		super();
		editorTitle = title;
		this.guide = guide;
		this.panels = panels == null ? [] : panels;
		for (panel in this.panels) EditorTheme.panel(panel);
		scrollFactor.set();
		add(new FlxSprite().makeGraphic(FlxG.width, EditorTheme.HEADER_HEIGHT, OptionsMenuTheme.panelHeaderColor()));
		add(new FlxSprite(0, EditorTheme.HEADER_HEIGHT - 2).makeGraphic(FlxG.width, 2, OptionsMenuTheme.current().accent));
		// Inherited mobile editor pads occupy the top corners; use the free middle.
		var left:Float = #if mobile 324 #else 16 #end;
		var right:Float = #if mobile FlxG.width - 430 #else FlxG.width - 12 #end;
		var actionStart = right - 222;
		add(EditorTheme.label(left, 11, Math.max(100, actionStart - left - 12),
			'SEREIN / ' + title.toUpperCase(), #if mobile 13 #else 18 #end));
		#if !mobile
		status = EditorTheme.label(actionStart - 88, 14, 80, '', 12, OptionsMenuTheme.footerTextColor());
		add(status);
		#end
		for (i => name in ['Guide', 'Save', 'Back'])
		{
			var button = new FlxSprite(actionStart + i * 74, 4).makeGraphic(68, 32, FlxColor.WHITE);
			button.color = OptionsMenuTheme.cardFill(false);
			buttons.push(button);
			add(button);
			var text = EditorTheme.label(button.x, 12, 68, name, 13);
			text.alignment = CENTER;
			buttonLabels.push(text);
			add(text);
		}
	}

	/** Call before editor shortcuts; opening a guide or saving consumes this frame. */
	public function handle(owner:MusicBeatState, save:Void->Void, dirty:Bool = false):Bool
	{
		if (status != null)
		{
			status.text = dirty ? 'Unsaved' : 'Ready';
			status.color = dirty ? OptionsMenuTheme.current().accent : OptionsMenuTheme.footerTextColor();
		}
		if (guideRequested)
		{
			guideRequested = false;
			owner.openSubState(new EditorGuideSubstate(editorTitle, guide));
			return true;
		}
		if (saveRequested || (PsychUIInputText.focusOn == null && FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S))
		{
			saveRequested = false;
			if (save != null) save();
			return true;
		}
		return false;
	}

	public function takeBack():Bool
	{
		var result = backRequested;
		backRequested = false;
		return result;
	}

	public function containsScreenPoint(x:Float, y:Float):Bool
	{
		return visible && y >= 0 && y < EditorTheme.HEADER_HEIGHT;
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		for (panel in panels) EditorTheme.keepOnScreen(panel);
		if (FlxG.state.subState != null) return;
		var hovered = -1;
		#if !mobile
		FlxG.mouse.getScreenPosition(camera, pointer);
		hovered = buttonAt(pointer.x, pointer.y);
		if (FlxG.mouse.justPressed && hovered >= 0) activate(hovered);
		#else
		for (touch in FlxG.touches.list)
		{
			if (!touch.justPressed || mobile.backend.MobileControls.ownsMenuTouch(touch)) continue;
			touch.getScreenPosition(camera, pointer);
			var index = buttonAt(pointer.x, pointer.y);
			if (index >= 0) { activate(index); break; }
		}
		#end
		for (i => button in buttons)
		{
			button.color = OptionsMenuTheme.cardFill(hovered == i);
			buttonLabels[i].color = hovered == i ? OptionsMenuTheme.current().accent : OptionsMenuTheme.titleColor();
		}
	}

	function buttonAt(x:Float, y:Float):Int
	{
		for (i => button in buttons)
			if (x >= button.x && x < button.x + button.width && y >= button.y && y < button.y + button.height) return i;
		return -1;
	}

	function activate(index:Int):Void
	{
		PsychUIInputText.focusOn = null;
		switch (index)
		{
			case 0: guideRequested = true;
			case 1: saveRequested = true;
			case 2: backRequested = true;
		}
	}
}

/** Beginner workflow help with direct touch dismissal. */
class EditorGuideSubstate extends MusicBeatSubstate
{
	@:keep public var directMenuTouch:Bool = true;
	var editorTitle:String;
	var guide:String;
	var closeButton:FlxSprite;
	var pointer:FlxPoint = new FlxPoint();
	var delay:Float = 0.15;
	var wasInSubstate:Bool;
	var closed:Bool = false;

	public function new(title:String, guide:String)
	{
		super();
		editorTitle = title;
		this.guide = guide;
	}

	override function create():Void
	{
		wasInSubstate = controls.isInSubstate;
		controls.isInSubstate = true;
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
		var shade = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xDD08090D);
		shade.cameras = cameras;
		add(shade);
		var panel = new FlxSprite(80, 92).makeGraphic(FlxG.width - 160, FlxG.height - 184, OptionsMenuTheme.panelSurfaceColor());
		panel.cameras = cameras;
		add(panel);
		var accent = new FlxSprite(80, 92).makeGraphic(FlxG.width - 160, 4, OptionsMenuTheme.current().accent);
		accent.cameras = cameras;
		add(accent);
		var title = EditorTheme.label(112, 116, FlxG.width - 224, editorTitle + ' / Quick start', 26);
		title.cameras = cameras;
		add(title);
		var text = EditorTheme.label(112, 168, FlxG.width - 224, guide, 17, OptionsMenuTheme.bodyTextColor());
		text.cameras = cameras;
		add(text);
		closeButton = new FlxSprite(FlxG.width - 240, FlxG.height - 152).makeGraphic(128, 40, OptionsMenuTheme.current().accent);
		closeButton.cameras = cameras;
		add(closeButton);
		var closeText = EditorTheme.label(closeButton.x, closeButton.y + 10, 128, 'Continue', 17,
			OptionsMenuTheme.readableTextOn(OptionsMenuTheme.current().accent));
		closeText.alignment = CENTER;
		closeText.cameras = cameras;
		add(closeText);
		var hint = EditorTheme.label(112, FlxG.height - 140, FlxG.width - 380, 'Enter / Esc: close guide', 14, OptionsMenuTheme.footerTextColor());
		hint.cameras = cameras;
		add(hint);
		super.create();
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		delay = Math.max(0, delay - elapsed);
		if (closed || delay > 0) return;
		var dismiss = controls.BACK || controls.ACCEPT || FlxG.keys.justPressed.F1;
		#if !mobile
		if (FlxG.mouse.justPressed)
		{
			FlxG.mouse.getScreenPosition(camera, pointer);
			dismiss = dismiss || overClose(pointer.x, pointer.y);
		}
		#else
		for (touch in FlxG.touches.list) if (touch.justPressed)
		{
			touch.getScreenPosition(camera, pointer);
			if (overClose(pointer.x, pointer.y)) dismiss = true;
		}
		#end
		if (dismiss) close();
	}

	function overClose(x:Float, y:Float):Bool
	{
		return x >= closeButton.x && x < closeButton.x + closeButton.width && y >= closeButton.y && y < closeButton.y + closeButton.height;
	}

	override function close():Void
	{
		if (closed) return;
		closed = true;
		controls.isInSubstate = wasInSubstate;
		super.close();
	}
}
