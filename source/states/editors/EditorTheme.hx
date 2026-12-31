package states.editors;

import options.OptionsMenuTheme;

/** Shared visual rules for Serein's authoring tools. */
class EditorTheme
{
	public static inline var HEADER_HEIGHT:Int = 40;

	public static function label(x:Float, y:Float, width:Float, value:String, size:Int = 16, ?color:Int):FlxText
	{
		var text = new FlxText(x, y, width, value, size);
		text.setFormat(Paths.font('vcr.ttf'), size, color == null ? OptionsMenuTheme.titleColor() : color);
		text.scrollFactor.set();
		return text;
	}

	public static function panel(box:PsychUIBox):Void
	{
		if (box == null || box.bg == null) return;
		var accent = OptionsMenuTheme.current().accent;
		box.selectedStyle = {bgColor: accent, textColor: OptionsMenuTheme.readableTextOn(accent), bgAlpha: 1};
		box.hoverStyle = {bgColor: OptionsMenuTheme.cardFill(true), textColor: OptionsMenuTheme.titleColor(), bgAlpha: 1};
		box.unselectedStyle = {bgColor: OptionsMenuTheme.panelSurfaceColor(), textColor: OptionsMenuTheme.bodyTextColor(), bgAlpha: 1};
		box.bg.color = OptionsMenuTheme.panelSurfaceColor();
		box.bg.alpha = 0.97;
		// A double tap should not make a beginner's inspector disappear.
		box.canMinimize = false;
		var extra = Math.max(0, 28 - box.tabHeight);
		box.tabHeight = 28;
		box.resize(Std.int(box.bg.width), Std.int(box.bg.height + extra));
		for (tab in box.tabs)
			if (tab != null && tab.text != null) tab.text.setFormat(Paths.font('vcr.ttf'), 12, OptionsMenuTheme.titleColor(), CENTER);
		box.forceCheckNext = true;
		keepOnScreen(box);
	}

	/** Inspectors remain draggable, but cannot be lost outside the game window. */
	public static function keepOnScreen(box:PsychUIBox):Void
	{
		if (box == null || box.bg == null) return;
		box.x = Math.max(8, Math.min(box.x, FlxG.width - box.bg.width - 8));
		box.y = Math.max(HEADER_HEIGHT + 8, Math.min(box.y, FlxG.height - box.bg.height - 8));
	}
}
