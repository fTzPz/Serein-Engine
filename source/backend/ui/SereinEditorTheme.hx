package backend.ui;

/** Shared, asset-free editor styling. Control callbacks and geometry stay with each editor. */
class SereinEditorTheme
{
	public static inline var BASE:FlxColor = 0xFF071321;
	public static inline var PANEL:FlxColor = 0xFF102438;
	public static inline var RAISED:FlxColor = 0xFF1C3B52;
	public static inline var ACCENT:FlxColor = 0xFF62D9F3;
	public static inline var TEXT:FlxColor = 0xFFEAF6FF;
	public static inline var MUTED:FlxColor = 0xFFA2BBCD;
	public static inline var DANGER:FlxColor = 0xFFFF788B;

	public static function styleBox(box:PsychUIBox):Void
	{
		if(box == null || box.bg == null || box.tabs == null) return;
		box.selectedStyle = {bgColor: RAISED, textColor: ACCENT, bgAlpha: 1};
		box.hoverStyle = {bgColor: RAISED, textColor: TEXT, bgAlpha: 1};
		box.unselectedStyle = {bgColor: PANEL, textColor: MUTED, bgAlpha: 0.98};
		box.bg.color = PANEL;
		box.bg.alpha = 0.98;
		box.tabHeight = 30;
		box.updateTabs();
		for(tab in box.tabs)
		{
			tab.text.size = 12;
			tab.text.borderStyle = NONE;
			tab.text.color = TEXT;
			styleGroup(tab.menu);
		}
		box.forceCheckNext = true;
	}

	public static function styleButton(button:PsychUIButton, accent:Bool = false, danger:Bool = false):Void
	{
		if(button == null || button.bg == null || button.text == null) return;
		var foreground:FlxColor = danger ? DANGER : (accent ? BASE : TEXT);
		button.normalStyle = {bgColor: accent ? ACCENT : RAISED, textColor: foreground, bgAlpha: 1};
		button.hoverStyle = {bgColor: accent ? 0xFF9BEAFF : 0xFF2C536C, textColor: danger ? DANGER : (accent ? BASE : TEXT), bgAlpha: 1};
		button.clickStyle = {bgColor: danger ? DANGER : ACCENT, textColor: BASE, bgAlpha: 1};
		button.bg.color = button.normalStyle.bgColor;
		button.bg.alpha = 1;
		button.text.color = foreground;
		button.forceCheckNext = true;
	}

	public static function styleGroup(group:FlxSpriteGroup):Void
	{
		if(group == null || group.members == null) return;
		for(member in group.members)
		{
			if(member == null || !member.exists) continue;
			if(Std.isOfType(member, PsychUIButton))
			{
				var button:PsychUIButton = cast member;
				var label = button.label == null ? '' : button.label.toLowerCase();
				var danger = label.indexOf('delete') >= 0 || label.indexOf('clear') >= 0 || label.indexOf('remove') >= 0;
				var primary = !danger && (label.indexOf('save') >= 0 || label.indexOf('apply') >= 0 || label.indexOf('export') >= 0 || label.indexOf('generate') >= 0);
				styleButton(button, primary, danger);
			}
			else if(Std.isOfType(member, PsychUIBox)) styleBox(cast member);
			else if(Std.isOfType(member, PsychUIInputText))
			{
				var input:PsychUIInputText = cast member;
				input.bg.color = ACCENT;
				input.behindText.color = BASE;
				input.textObj.color = input.caret.color = TEXT;
				input.selection.color = RAISED;
				if(Std.isOfType(input, PsychUINumericStepper))
				{
					var number:PsychUINumericStepper = cast input;
					number.buttonPlus.color = number.buttonMinus.color = ACCENT;
				}
				if(Std.isOfType(input, PsychUIDropDownMenu))
				{
					var dropdown:PsychUIDropDownMenu = cast input;
					dropdown.button.color = ACCENT;
				}
			}
			else if(Std.isOfType(member, PsychUICheckBox))
			{
				var check:PsychUICheckBox = cast member;
				check.box.color = ACCENT;
				check.text.color = TEXT;
			}
			else if(Std.isOfType(member, FlxSpriteGroup)) styleGroup(cast member);
			else if(Std.isOfType(member, FlxText))
			{
				var text:FlxText = cast member;
				if(text.color == FlxColor.WHITE || text.color == FlxColor.BLACK) text.color = TEXT;
			}
		}
	}
}
