package substates;

import backend.CharacterSelection;
import objects.Character;

/** Shared P-Slice-inspired picker with keyboard, controller, mouse and touch input. */
class CharacterSelectSubState extends MusicBeatSubstate
{
	var ids:Array<String>;
	var selected:Int = 0;
	var preview:Character;
	var rows:Array<FlxText> = [];
	var nameText:FlxText;
	var confirmButton:FlxText;
	var backButton:FlxText;
	var inputDelay:Float = 0.12;
	#if !mobile
	var previousMouseVisible:Bool;
	#end

	public function new() { super(); }

	override public function create():Void
	{
		ids = CharacterSelection.choices();
		selected = ids.indexOf(ClientPrefs.data.selectedPlayer);
		if(selected < 0) selected = 0;
		var background = new FlxSprite().loadGraphic(Paths.image('charSelect/charSelectBG'));
		background.setGraphicSize(FlxG.width, FlxG.height);
		background.updateHitbox(); background.scrollFactor.set(); add(background);
		var shade = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xC0071324);
		shade.scrollFactor.set(); add(shade);
		text(50, 32, FlxG.width - 100, 'SELECT CHARACTER', 42);
		text(52, 94, 760, 'AUTO keeps the chart player. Your choice applies to normal Freeplay.\nMod characters are listed when they are available in the active mod.', 20);
		for(id in ids)
		{
			var row = text(70, 180, 470, CharacterSelection.label(id), 28);
			rows.push(row);
		}
		nameText = text(590, 155, 620, '', 28); nameText.alignment = CENTER;
		add(new FlxSprite(620, 589).makeGraphic(365, 48, 0xFF203C53));
		confirmButton = text(620, 595, 365, 'USE CHARACTER', 28); confirmButton.alignment = CENTER;
		add(new FlxSprite(1020, 589).makeGraphic(200, 48, 0xFF203C53));
		backButton = text(1020, 595, 200, 'BACK', 28); backButton.alignment = CENTER;
		text(50, 665, FlxG.width - 100,
			#if mobile 'Arrows: preview  |  A: use character  |  B: back'
			#else 'Arrows / D-pad: preview  |  ENTER / A: use  |  ESC / B: back  |  Mouse: click or scroll' #end, 18);
		#if !mobile
		previousMouseVisible = FlxG.mouse.visible; FlxG.mouse.visible = true;
		#end
		show(); super.create();
	}

	function text(x:Float, y:Float, width:Float, value:String, size:Int):FlxText
	{
		var result = new FlxText(x, y, width, value, size);
		result.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE);
		result.scrollFactor.set(); add(result); return result;
	}

	function show():Void
	{
		for(i in 0...rows.length)
		{
			rows[i].y = 280 + (i - selected) * 58;
			rows[i].alpha = i == selected ? 1 : 0.45;
			rows[i].color = i == selected ? 0xFFFDCD4A : FlxColor.WHITE;
			rows[i].visible = rows[i].y >= 180 && rows[i].y <= 530;
		}
		if(preview != null) { remove(preview, true); preview.destroy(); preview = null; }
		nameText.text = CharacterSelection.label(ids[selected]);
		try
		{
			preview = new Character(650, 230, ids[selected] == 'auto' ? 'bf' : ids[selected], true);
			var size = Math.min(430 / Math.max(1, preview.width), 340 / Math.max(1, preview.height));
			preview.scale.set(preview.scale.x * size, preview.scale.y * size);
			preview.updateHitbox(); preview.x = 910 - preview.width / 2; preview.y = 560 - preview.height;
			preview.scrollFactor.set(); preview.dance(); add(preview);
		}
		catch(error:Dynamic)
		{
			if(preview != null) { preview.destroy(); preview = null; }
			nameText.text += '\nPREVIEW UNAVAILABLE';
			backend.Startup.mark('Character preview unavailable: ' + ids[selected] + ': ' + Std.string(error));
		}
	}

	function changeSelection(change:Int):Void
	{
		selected = FlxMath.wrap(selected + change, 0, ids.length - 1);
		FlxG.sound.play(Paths.sound('scrollMenu')); show();
	}

	function clicked(x:Float, y:Float):Bool
	{
		if(y >= confirmButton.y && y < confirmButton.y + confirmButton.height && x >= confirmButton.x && x < confirmButton.x + confirmButton.width)
		{
			confirm(); return true;
		}
		if(y >= backButton.y && y < backButton.y + backButton.height && x >= backButton.x && x < backButton.x + backButton.width)
		{
			cancel(); return true;
		}
		if(x >= 50 && x < 550)
			for(i in 0...rows.length)
				if(rows[i].visible && y >= rows[i].y && y < rows[i].y + 48)
				{
					if(selected != i) { selected = i; FlxG.sound.play(Paths.sound('scrollMenu')); show(); }
					break;
				}
		return false;
	}

	function confirm():Void
	{
		ClientPrefs.data.selectedPlayer = ids[selected]; ClientPrefs.saveSettings();
		FlxG.sound.play(Paths.sound('confirmMenu')); close();
	}
	function cancel():Void { FlxG.sound.play(Paths.sound('cancelMenu')); close(); }

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if(inputDelay > 0) { inputDelay -= elapsed; return; }
		if(controls.BACK) { cancel(); return; }
		if(controls.UI_UP_P || controls.UI_LEFT_P) changeSelection(-1);
		else if(controls.UI_DOWN_P || controls.UI_RIGHT_P) changeSelection(1);
		#if !mobile
		if(FlxG.mouse.wheel != 0) changeSelection(-FlxG.mouse.wheel);
		confirmButton.color = FlxG.mouse.overlaps(confirmButton, FlxG.camera) ? 0xFFFDCD4A : FlxColor.WHITE;
		backButton.color = FlxG.mouse.overlaps(backButton, FlxG.camera) ? 0xFFFDCD4A : FlxColor.WHITE;
		if(FlxG.mouse.justPressed)
		{
			var point = FlxG.mouse.getScreenPosition(FlxG.camera, FlxPoint.weak());
			if(clicked(point.x, point.y)) return;
		}
		#else
		for(touch in FlxG.touches.list) if(touch.justPressed)
		{
			var point = touch.getScreenPosition(FlxG.camera, FlxPoint.weak());
			if(clicked(point.x, point.y)) return;
		}
		#end
		if(controls.ACCEPT) confirm();
	}

	override public function beatHit():Void { super.beatHit(); if(preview != null) preview.dance(); }
	override public function destroy():Void
	{
		#if !mobile FlxG.mouse.visible = previousMouseVisible; #end
		super.destroy();
	}
}
