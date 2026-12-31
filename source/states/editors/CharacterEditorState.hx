package states.editors;

import backend.CameraTarget;
import backend.CharacterShadowData.CharacterShadowSettings;
import flixel.graphics.FlxGraphic;

import flixel.system.debug.interaction.tools.Pointer.GraphicCursorCross;
import openfl.net.FileReference;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.MouseEvent;
import openfl.events.TouchEvent;
import openfl.geom.Point;

import objects.Character;
import objects.HealthIcon;
import objects.Bar;

import states.editors.content.Prompt;
import states.editors.content.PsychJsonPrinter;
import backend.ui.SereinEditorTheme;
import backend.ui.SereinEditorChrome;
import backend.EditorFilePicker;

class CharacterEditorState extends MusicBeatState implements PsychUIEventHandler.PsychUIEvent
{
	var workspace:EditorWorkspace;
	var character:Character;
	var ghost:FlxSprite;
	var animateGhost:FlxAnimate;
	var animateGhostImage:String;
	var cameraFollowPointer:FlxSprite;
	var isAnimateSprite:Bool = false;

	var silhouettes:FlxSpriteGroup;
	var dadPosition = FlxPoint.weak();
	var bfPosition = FlxPoint.weak();

	var helpBg:FlxSprite;
	var helpTexts:FlxSpriteGroup;
	var cameraZoomText:FlxText;
	var frameAdvanceText:FlxText;

	var healthBar:Bar;
	var healthIcon:HealthIcon;

	var copiedOffset:Array<Float> = [0, 0];
	var _char:String = null;
	var _goToPlayState:Bool = true;

	var anims = null;
	var animsTxt:FlxText;
	var curAnim = 0;

	private var camEditor:FlxCamera;
	private var camHUD:FlxCamera;

	var UI_box:PsychUIBox;
	var UI_characterbox:PsychUIBox;
	var editorGuide:FlxSprite;
	var editorPicker:EditorFilePicker;
	var fileStatus:FlxText;

	var unsavedProgress:Bool = false;

	var selectedFormat:FlxTextFormat = new FlxTextFormat(SereinEditorTheme.ACCENT);

	var cameraPosition:Point = new Point();
	var isDragging:Bool = false;
	var isDraggingChar:Bool = false;
	var dragStartTouch:FlxPoint = FlxPoint.get();
	var dragStartPos:Array<Float> = [0, 0];

	public function new(char:String = null, goToPlayState:Bool = true)
	{
		this._char = char;
		this._goToPlayState = goToPlayState;
		if(this._char == null) this._char = Character.DEFAULT_CHARACTER;

		super();
	}

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		if(FlxG.sound.music != null) FlxG.sound.music.stop();
		camEditor = initPsychCamera();

		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		FlxG.cameras.add(camHUD, false);
		editorPicker = new EditorFilePicker();
		add(editorPicker);

		loadBG();

		silhouettes = new FlxSpriteGroup();
		add(silhouettes);

		var dad:FlxSprite = new FlxSprite(dadPosition.x, dadPosition.y).loadGraphic(Paths.image('editors/silhouetteDad'));
		dad.antialiasing = ClientPrefs.data.antialiasing;
		dad.active = false;
		dad.offset.set(-4, 1);
		silhouettes.add(dad);

		var boyfriend:FlxSprite = new FlxSprite(bfPosition.x, bfPosition.y + 350).loadGraphic(Paths.image('editors/silhouetteBF'));
		boyfriend.antialiasing = ClientPrefs.data.antialiasing;
		boyfriend.active = false;
		boyfriend.offset.set(-6, 2);
		silhouettes.add(boyfriend);

		silhouettes.alpha = 0.25;

		ghost = new FlxSprite();
		ghost.visible = false;
		ghost.alpha = ghostAlpha;
		add(ghost);
		
		editorGuide = new FlxSprite(16, 82).makeGraphic(286, 430, SereinEditorTheme.PANEL);
		editorGuide.alpha = 0.92;
		editorGuide.cameras = [camHUD];
		add(editorGuide);
		var animationsTitle = new FlxText(28, 94, 260, 'ANIMATIONS / OFFSETS', 12);
		animationsTitle.color = SereinEditorTheme.ACCENT;
		animationsTitle.cameras = [camHUD];
		add(animationsTitle);
		animsTxt = new FlxText(28, 122, 260, '');
		animsTxt.setFormat(null, 16, FlxColor.WHITE, LEFT, OUTLINE_FAST, FlxColor.BLACK);
		animsTxt.scrollFactor.set();
		animsTxt.borderSize = 1;
		animsTxt.cameras = [camHUD];

		addCharacter();

		cameraFollowPointer = new FlxSprite().loadGraphic(FlxGraphic.fromClass(GraphicCursorCross));
		cameraFollowPointer.setGraphicSize(40, 40);
		cameraFollowPointer.updateHitbox();

		healthBar = new Bar(30, FlxG.height - 75);
		healthBar.scrollFactor.set();
		healthBar.cameras = [camHUD];

		healthIcon = new HealthIcon(character.healthIcon, false, false);
		healthIcon.y = FlxG.height - 150;
		healthIcon.cameras = [camHUD];

		add(cameraFollowPointer);
		add(healthBar);
		add(healthIcon);
		add(animsTxt);

		var tipText:FlxText = new FlxText(FlxG.width - 300, FlxG.height - 24, 300, 'Press ${(controls.mobileC) ? 'F' : 'F1'} for Help', 20);
		tipText.cameras = [camHUD];
		tipText.setFormat(null, 16, FlxColor.WHITE, RIGHT, OUTLINE_FAST, FlxColor.BLACK);
		tipText.borderColor = FlxColor.BLACK;
		tipText.scrollFactor.set();
		tipText.borderSize = 1;
		tipText.active = false;
		add(tipText);

		cameraZoomText = new FlxText(0, 82, 200, 'Zoom: 1x');
		cameraZoomText.setFormat(null, 16, FlxColor.WHITE, CENTER, OUTLINE_FAST, FlxColor.BLACK);
		cameraZoomText.scrollFactor.set();
		cameraZoomText.borderSize = 1;
		cameraZoomText.screenCenter(X);
		cameraZoomText.cameras = [camHUD];
		add(cameraZoomText);

		frameAdvanceText = new FlxText(0, 106, 350, '');
		frameAdvanceText.setFormat(null, 16, FlxColor.WHITE, CENTER, OUTLINE_FAST, FlxColor.BLACK);
		frameAdvanceText.scrollFactor.set();
		frameAdvanceText.borderSize = 1;
		frameAdvanceText.screenCenter(X);
		frameAdvanceText.cameras = [camHUD];
		add(frameAdvanceText);

		addHelpScreen();
		FlxG.mouse.visible = true;
		FlxG.camera.zoom = 1;

		makeUIMenu();
		var guide = new FlxText(28, 428, 260, 'Choose an animation, preview it, then adjust its offset. A / D steps frames; Space replays. Ghost keeps a visual reference.', 12);
		guide.color = SereinEditorTheme.MUTED;
		guide.cameras = [camHUD];
		add(guide);


		updatePointerPos();
		updateHealthBar();
		character.finishAnimation();
		workspace = new EditorWorkspace('Character Editor',
			'1. Choose a character, open a JSON file or start from the template in Settings.

2. Character sets the image, scale, health icon and camera position.

3. Animations maps names to atlas prefixes. Replay and align each offset.

4. Use a Ghost as an alignment reference, then Save the JSON.

W/S: animation   Arrows: offset   Space: replay   Ctrl+S: save
Q/E: zoom   J/K/L/I: move camera   F1: complete controls
Save character JSON in mods/<your-mod>/characters/.', [UI_box, UI_characterbox]);
		workspace.cameras = [camHUD];
		add(workspace);


		addTouchPad('LEFT_FULL', 'CHARACTER_EDITOR');
		addTouchPadCamera();

		if (controls.mobileC)
		{
			FlxG.stage.addEventListener(MouseEvent.MOUSE_DOWN, onMouseEvent);
			FlxG.stage.addEventListener(MouseEvent.MOUSE_MOVE, onMouseEvent);
			FlxG.stage.addEventListener(MouseEvent.MOUSE_UP, onMouseEvent);

			FlxG.stage.addEventListener(TouchEvent.TOUCH_BEGIN, onTouchEvent);
			FlxG.stage.addEventListener(TouchEvent.TOUCH_MOVE, onTouchEvent);
			FlxG.stage.addEventListener(TouchEvent.TOUCH_END, onTouchEvent);
		}

		if(ClientPrefs.data.cacheOnGPU) Paths.clearUnusedMemory();

		super.create();
	}

	function addHelpScreen()
	{
		var str:Array<String> = (controls.mobileC) ? [
			"CAMERA",
			"X/Y - Camera Zoom In/Out",
			"G + Arrow Buttons - Move Camera",
			"Z - Reset Camera Zoom",
			"",
			"CHARACTER",
			"A - Reset Current Offset",
			"V/D - Previous/Next Animation",
			"Arrow Buttons - Move Offset",
			"",
			"OTHER",
			"S - Toggle Silhouettes",
			"Hold C - Move Offsets 10x faster and Camera 4x faster"
		] : [
			"CAMERA",
			"E/Q - Camera Zoom In/Out",
			"J/K/L/I - Move Camera",
			"R - Reset Camera Zoom",
			"",
			"CHARACTER",
			"Ctrl + R - Reset Current Offset",
			"Ctrl + C - Copy Current Offset",
			"Ctrl + V - Paste Copied Offset on Current Animation",
			"Ctrl + Z - Undo Last Paste or Reset",
			"W/S - Previous/Next Animation",
			"Space - Replay Animation",
			"Arrow Keys/Mouse & Right Click - Move Offset",
			"A/D - Frame Advance (Back/Forward)",
			"",
			"OTHER",
			"F12 - Toggle Silhouettes",
			"Hold Shift - Move Offsets 10x faster and Camera 4x faster",
			"Hold Control - Move camera 4x slower"
		];

		helpBg = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		helpBg.scale.set(FlxG.width, FlxG.height);
		helpBg.updateHitbox();
		helpBg.alpha = 0.6;
		helpBg.cameras = [camHUD];
		helpBg.active = helpBg.visible = false;
		add(helpBg);

		helpTexts = new FlxSpriteGroup();
		helpTexts.cameras = [camHUD];
		for (i => txt in str)
		{
			if(txt.length < 1) continue;

			var helpText:FlxText = new FlxText(0, 0, 600, txt, 16);
			helpText.setFormat(null, 16, FlxColor.WHITE, CENTER, OUTLINE_FAST, FlxColor.BLACK);
			helpText.borderColor = FlxColor.BLACK;
			helpText.scrollFactor.set();
			helpText.borderSize = 1;
			helpText.screenCenter();
			add(helpText);
			helpText.y += ((i - str.length/2) * 32) + 16;
			helpText.active = false;
			helpTexts.add(helpText);
		}
		helpTexts.active = helpTexts.visible = false;
		add(helpTexts);
	}

	function addCharacter(reload:Bool = false)
	{
		var pos:Int = -1;
		var isPlayer = reload && character != null ? character.isPlayer : !predictCharacterIsNotPlayer(_char);
		var keepAnimatedIcon:Null<Bool> = null;
		if(character != null)
		{
			pos = members.indexOf(character);
			if(reload && animatedIconCheckBox != null)
				keepAnimatedIcon = animatedIconCheckBox.checked;
			remove(character);
			character.destroy();
		}

		clearEditHistory();
		character = new Character(0, 0, _char, isPlayer, true, isGirlfriendRole());

		if(keepAnimatedIcon != null)
			character.animatedIcon = keepAnimatedIcon;

		if(!reload && character.editorIsPlayer != null && isPlayer != character.editorIsPlayer)
		{
			character.isPlayer = !character.isPlayer;
			character.flipX = (character.originalFlipX != character.isPlayer);
		}
		if(check_player != null) check_player.checked = character.isPlayer;
		
		character.debugMode = true;
		character.missingCharacter = false;

		if(pos > -1) insert(pos, character);
		else add(character);
		updateCharacterPositions();
		reloadAnimList();
		if(healthBar != null && healthIcon != null) updateHealthBar();
	}

	function makeUIMenu()
	{
		UI_box = new PsychUIBox(FlxG.width - 366, 82, 350, 135, ['Ghost', 'Settings']);
		UI_box.scrollFactor.set();
		UI_box.cameras = [camHUD];

		UI_characterbox = new PsychUIBox(UI_box.x, 234, 350, 378, ['Animations', 'Character', 'Shadow']);
		UI_characterbox.scrollFactor.set();
		UI_characterbox.cameras = [camHUD];
		add(UI_characterbox);
		add(UI_box);

		addGhostUI();
		addSettingsUI();
		addAnimationsUI();
		addCharacterUI();
		addShadowUI();

		UI_box.selectedName = 'Settings';
		UI_characterbox.selectedName = 'Character';
		for(box in [UI_box, UI_characterbox]) SereinEditorTheme.styleBox(box);
		UI_box.getTab('Settings').text.text = 'Preview';
		UI_characterbox.getTab('Character').text.text = 'Appearance';
	}

	var shadowEnabled:PsychUICheckBox;
	var shadowFlipX:PsychUICheckBox;
	var shadowFlipY:PsychUICheckBox;
	var shadowReflection:PsychUICheckBox;
	var shadowOpacity:PsychUINumericStepper;
	var reloadingShadow:Bool = false;
	var shadowValues:Array<Array<PsychUINumericStepper>> = [];

	var shadowUndo:Array<CharacterShadowSettings> = [];
	var shadowRedo:Array<CharacterShadowSettings> = [];

	function clearEditHistory():Void
	{
		shadowUndo.resize(0);
		shadowRedo.resize(0);
		undoOffsets = null;
		isDraggingChar = false;
	}

	function shadowSnapshot():CharacterShadowSettings
	{
		var settings = character.shadowSettings;
		return {
			enabled:settings.enabled, flipX:settings.flipX, flipY:settings.flipY,
			offset:settings.offset.copy(), scale:settings.scale.copy(), skew:settings.skew.copy(),
			opacity:settings.opacity, reflection:settings.reflection
		};
	}

	function beforeShadowEdit():Void
	{
		if (shadowUndo.length >= 32) shadowUndo.shift();
		shadowUndo.push(shadowSnapshot());
		shadowRedo.resize(0);
	}

	function restoreShadow(redo:Bool):Void
	{
		var source = redo ? shadowRedo : shadowUndo;
		var destination = redo ? shadowUndo : shadowRedo;
		if (source.length == 0 || character == null) return;
		destination.push(shadowSnapshot());
		character.shadowSettings = source.pop();
		reloadShadowOptions();
		unsavedProgress = true;
	}

	function addShadowUI():Void {
		var menu = UI_characterbox.getTab('Shadow').menu;
		shadowEnabled = new PsychUICheckBox(15, 20, 'Enable shadow', 115);
		shadowFlipX = new PsychUICheckBox(150, 20, 'Flip X', 68);
		shadowFlipY = new PsychUICheckBox(235, 20, 'Flip Y', 68);
		shadowEnabled.onClick = function() {
			if(reloadingShadow) return;
			if (character.shadowSettings.enabled == shadowEnabled.checked) return;
			beforeShadowEdit();
			character.shadowSettings.enabled = shadowEnabled.checked;
			unsavedProgress = true;
		};
		shadowFlipX.onClick = function() {
			if(reloadingShadow) return;
			if (character.shadowSettings.flipX == shadowFlipX.checked) return;
			beforeShadowEdit();
			character.shadowSettings.flipX = shadowFlipX.checked;
			unsavedProgress = true;
		};
		shadowFlipY.onClick = function() {
			if(reloadingShadow) return;
			if (character.shadowSettings.flipY == shadowFlipY.checked) return;
			beforeShadowEdit();
			character.shadowSettings.flipY = shadowFlipY.checked;
			unsavedProgress = true;
		};
		for (box in [shadowEnabled, shadowFlipX, shadowFlipY]) menu.add(box);

		var rows = [
			{label:'Offset X / Y', min:-9000., max:9000., step:1.},
			{label:'Scale X / Y', min:0., max:10., step:0.1},
			{label:'Skew X / Y', min:-89., max:89., step:1.}
		];
		for (rowIndex => row in rows) {
			var y = 55 + rowIndex * 56;
			menu.add(new FlxText(15, y, 150, row.label));
			var controls:Array<PsychUINumericStepper> = [];
			for (axis in 0...2) {
				var control = new PsychUINumericStepper(15 + axis * 115, y + 20, row.step, 0, row.min, row.max, 2);
				control.onValueChange = function() {
					if(reloadingShadow) return;
					var settings = character.shadowSettings;
					var values = [settings.offset, settings.scale, settings.skew][rowIndex];
					if (values[axis] == control.value) return;
					beforeShadowEdit();
					values[axis] = control.value;
					unsavedProgress = true;
				};
				controls.push(control);
				menu.add(control);
			}
			shadowValues.push(controls);
		}
		shadowReflection = new PsychUICheckBox(15, 230, 'Keep sprite colors', 150);
		shadowReflection.onClick = function() {
			if(reloadingShadow) return;
			if (character.shadowSettings.reflection == shadowReflection.checked) return;
			beforeShadowEdit();
			character.shadowSettings.reflection = shadowReflection.checked;
			unsavedProgress = true;
		};
		menu.add(shadowReflection);
		menu.add(new FlxText(15, 258, 145, 'Opacity (0 - 1)'));
		shadowOpacity = new PsychUINumericStepper(15, 278, 0.05, 0.35, 0, 1, 2);
		shadowOpacity.onValueChange = function() {
			if(reloadingShadow) return;
			if (character.shadowSettings.opacity == shadowOpacity.value) return;
			beforeShadowEdit();
			character.shadowSettings.opacity = shadowOpacity.value;
			unsavedProgress = true;
		};
		menu.add(shadowOpacity);
		function preset(kind:String):Void {
			if (character == null) return;
			// Retain the artist's ground contact point for every character size.
			beforeShadowEdit();
			var anchor = character.shadowSettings.offset.copy();
			character.shadowSettings = backend.CharacterShadowData.preset(kind);
			character.shadowSettings.offset = anchor;
			reloadShadowOptions();
			unsavedProgress = true;
		}
		menu.add(new PsychUIButton(145, 266, 'Ground', () -> preset('ground'), 83, 25));
		menu.add(new PsychUIButton(236, 266, 'Mirror', () -> preset('mirror'), 83, 25));
		menu.add(new PsychUIButton(15, 313, 'Save Character', saveCharacter, 128, 24));
		menu.add(new PsychUIButton(150, 313, 'Undo', () -> restoreShadow(false), 78, 24));
		menu.add(new PsychUIButton(236, 313, 'Redo', () -> restoreShadow(true), 83, 24));
		UI_characterbox.getTab('Shadow').text.text = 'Shadows';
		reloadShadowOptions();
	}

	function reloadShadowOptions():Void {
		if (shadowEnabled == null || shadowReflection == null || shadowOpacity == null) return;
		reloadingShadow = true;
		var settings = character.shadowSettings;
		shadowEnabled.checked = settings.enabled;
		shadowFlipX.checked = settings.flipX;
		shadowFlipY.checked = settings.flipY;
		shadowReflection.checked = settings.reflection == true;
		shadowOpacity.value = backend.CharacterShadowData.opacity(settings);
		for (row => values in [settings.offset, settings.scale, settings.skew])
			for (axis in 0...2) shadowValues[row][axis].value = values[axis];
		reloadingShadow = false;
	}

	var ghostAlpha:Float = 0.6;
	function addGhostUI()
	{
		var tab_group = UI_box.getTab('Ghost').menu;

		//var hideGhostButton:PsychUIButton = null;
		var makeGhostButton:PsychUIButton = new PsychUIButton(25, 15, "Make Ghost", function() {
			if(!character.isAnimationNull())
			{
				var myAnim = Lambda.find(anims, definition -> definition.anim == character.getAnimationName());
				if(!character.isAnimateAtlas)
				{
					ghost.frames = character.frames;
					ghost.animation.copyFrom(character.animation);
					ghost.animation.play(character.animation.curAnim.name, true, false, character.animation.curAnim.curFrame);
					ghost.animation.pause();
				}
				else if(myAnim != null) //This is VERY unoptimized and bad, I hope to find a better replacement that loads only a specific frame as bitmap in the future.
				{
					if(animateGhost == null) //If I created the animateGhost on create() and you didn't load an atlas, it would crash the game on destroy, so we create it here
					{
						animateGhost = new FlxAnimate(ghost.x, ghost.y);
						animateGhost.showPivot = false;
						insert(members.indexOf(ghost), animateGhost);
						animateGhost.active = false;
					}

					var atlasPath = character.animationAtlasPath(myAnim);
					if(animateGhostImage != atlasPath)
					{
						try Paths.loadAnimateAtlas(animateGhost, atlasPath) catch (error:Dynamic) {
							animateGhostImage = null;
							animateGhost.visible = false;
							trace('[Character Editor] Ghost atlas: ' + Std.string(error));
							FlxG.sound.play(Paths.sound('cancelMenu'));
							return;
						}
						animateGhostImage = atlasPath;
					}
					if(!Character.registerAnimateAnimation(animateGhost, myAnim, 'anim')) return;

					animateGhost.anim.play('anim', true, false, character.atlas.anim.curFrame);
					animateGhost.anim.pause();
				}
				
				var spr:FlxSprite = !character.isAnimateAtlas ? ghost : animateGhost;
				if(spr != null)
				{
					spr.setPosition(character.x, character.y);
					spr.antialiasing = character.antialiasing;
					spr.flipX = character.flipX;
					spr.alpha = ghostAlpha;

					spr.scale.set(character.scale.x, character.scale.y);
					spr.updateHitbox();

					spr.offset.set(character.offset.x, character.offset.y);
					spr.visible = true;

					var otherSpr:FlxSprite = (spr == animateGhost) ? ghost : animateGhost;
					if(otherSpr != null) otherSpr.visible = false;
				}
				/*hideGhostButton.active = true;
				hideGhostButton.alpha = 1;*/
				trace('created ghost image');
			}
		});

		/*hideGhostButton = new PsychUIButton(20 + makeGhostButton.width, makeGhostButton.y, "Hide Ghost", function() {
			ghost.visible = false;
			hideGhostButton.active = false;
			hideGhostButton.alpha = 0.6;
		});
		hideGhostButton.active = false;
		hideGhostButton.alpha = 0.6;*/

		var highlightGhost:PsychUICheckBox = new PsychUICheckBox(20 + makeGhostButton.x + makeGhostButton.width, makeGhostButton.y, "Highlight Ghost", 100);
		highlightGhost.onClick = function()
		{
			var value = highlightGhost.checked ? 125 : 0;
			ghost.colorTransform.redOffset = value;
			ghost.colorTransform.greenOffset = value;
			ghost.colorTransform.blueOffset = value;
			if(animateGhost != null)
			{
				animateGhost.colorTransform.redOffset = value;
				animateGhost.colorTransform.greenOffset = value;
				animateGhost.colorTransform.blueOffset = value;
			}
		};

		var ghostAlphaSlider:PsychUISlider = new PsychUISlider(15, makeGhostButton.y + 25, function(v:Float)
		{
			ghostAlpha = v;
			ghost.alpha = ghostAlpha;
			if(animateGhost != null) animateGhost.alpha = ghostAlpha;

		}, ghostAlpha, 0, 1);
		ghostAlphaSlider.label = 'Opacity:';

		tab_group.add(makeGhostButton);
		//tab_group.add(hideGhostButton);
		tab_group.add(highlightGhost);
		tab_group.add(ghostAlphaSlider);
	}

	var check_player:PsychUICheckBox;
	var charDropDown:PsychUIDropDownMenu;
	function addSettingsUI()
	{
		var tab_group = UI_box.getTab('Settings').menu;
		fileStatus = new FlxText(10, 85, 325, '');

		check_player = new PsychUICheckBox(10, 60, "Playable Character", 100);
		check_player.checked = character.isPlayer;
		check_player.onClick = function()
		{
			character.isPlayer = !character.isPlayer;
			character.flipX = !character.flipX;
			updateCharacterPositions();
			updatePointerPos(false);
		};

		var reloadCharacter:PsychUIButton = new PsychUIButton(140, 20, "Reload Char", function()
		{
			addCharacter(true);
			updatePointerPos();
			reloadCharacterOptions();
			reloadCharacterDropDown();
		});
		var openCharacter = new PsychUIButton(230, 20, 'Open JSON', function()
		{
			if(unsavedProgress)
				openSubState(new Prompt('Open a file and discard unsaved changes?', openCharacterJson, null, 'Open'));
			else openCharacterJson();
		}, 100);

		var templateCharacter:PsychUIButton = new PsychUIButton(140, 50, "Load Template", function()
		{
			final _template:CharacterFile =
			{
				animations: [
					newAnim('idle', 'BF idle dance'),
					newAnim('singLEFT', 'BF NOTE LEFT0'),
					newAnim('singDOWN', 'BF NOTE DOWN0'),
					newAnim('singUP', 'BF NOTE UP0'),
					newAnim('singRIGHT', 'BF NOTE RIGHT0')
				],
				no_antialiasing: false,
				flip_x: false,
				healthicon: 'face',
				image: 'characters/BOYFRIEND',
				sing_duration: 4,
				scale: 1,
				healthbar_colors: [161, 161, 161],
				camera_position: [0, 0],
				position: [0, 0],
				vocals_file: null
			};

			character.loadCharacterFile(_template);
			character.missingCharacter = false;
			character.color = FlxColor.WHITE;
			character.alpha = 1;
			reloadAnimList();
			reloadCharacterOptions();
			updateCharacterPositions();
			updatePointerPos();
			reloadCharacterDropDown();
			updateHealthBar();
		});
		templateCharacter.normalStyle.bgColor = FlxColor.RED;
		templateCharacter.normalStyle.textColor = FlxColor.WHITE;


		charDropDown = new PsychUIDropDownMenu(10, 30, [''], function(index:Int, intended:String)
		{
			if(intended == null || intended.length < 1) return;

			var characterPath:String = 'characters/$intended.json';
			var path:String = backend.NativeSong.editorJSON('characters',intended) ?? Paths.getPath(characterPath, TEXT, null, true);
			#if MODS_ALLOWED
			if (FileSystem.exists(path))
			#else
			if (Assets.exists(path))
			#end
			{
				_char = intended;
				check_player.checked = character.isPlayer;
				addCharacter();
				reloadCharacterOptions();
				reloadCharacterDropDown();
				updatePointerPos();
			}
			else
			{
				reloadCharacterDropDown();
				FlxG.sound.play(Paths.sound('cancelMenu'));
			}
		});
		reloadCharacterDropDown();
		charDropDown.selectedLabel = _char;

		tab_group.add(new FlxText(charDropDown.x, charDropDown.y - 18, 80, 'Character:'));
		tab_group.add(check_player);
		tab_group.add(reloadCharacter);
		tab_group.add(openCharacter);
		tab_group.add(templateCharacter);
		tab_group.add(fileStatus);
		tab_group.add(charDropDown);
	}

	var animationDropDown:PsychUIDropDownMenu;
	var animationInputText:PsychUIInputText;
	var animationNameInputText:PsychUIInputText;
	var animationIndicesInputText:PsychUIInputText;
	var animationAtlasInputText:PsychUIInputText;
	var animationFrameLabelCheckBox:PsychUICheckBox;
	var animationFramerate:PsychUINumericStepper;
	var animationLoopCheckBox:PsychUICheckBox;
	function addAnimationsUI()
	{
		var tab_group = UI_characterbox.getTab('Animations').menu;

		animationInputText = new PsychUIInputText(15, 85, 80, '', 8);
		animationNameInputText = new PsychUIInputText(animationInputText.x, animationInputText.y + 35, 150, '', 8);
		animationIndicesInputText = new PsychUIInputText(animationNameInputText.x, animationNameInputText.y + 40, 250, '', 8);
		animationAtlasInputText = new PsychUIInputText(15, 215, 168, '', 8);
		animationFrameLabelCheckBox = new PsychUICheckBox(196, 214, 'Use frame label', 120);
		animationFramerate = new PsychUINumericStepper(animationInputText.x + 170, animationInputText.y, 1, 24, 0, 240, 0);
		animationLoopCheckBox = new PsychUICheckBox(animationNameInputText.x + 170, animationNameInputText.y - 1, "Should it Loop?", 100);
		var animationStatus = new FlxText(15, 294, 320, '');

		animationDropDown = new PsychUIDropDownMenu(15, animationInputText.y - 55, [''], function(selectedAnimation:Int, pressed:String) {
			var anim:AnimArray = character.animationsArray[selectedAnimation];
			if(anim == null) return;
			animationInputText.text = anim.anim;
			animationNameInputText.text = anim.name;
			animationLoopCheckBox.checked = anim.loop;
			animationFramerate.value = anim.fps;
			animationIndicesInputText.text = anim.indices == null ? '' : anim.indices.join(',');
			animationAtlasInputText.text = anim.atlasPath == null ? '' : anim.atlasPath;
			animationFrameLabelCheckBox.checked = anim.atlasAnimType == 'framelabel';
			animationStatus.text = '';
			curAnim = selectedAnimation;
			character.playAnim(anim.anim, true);
			updateText();
		});

		var addUpdateButton:PsychUIButton = new PsychUIButton(70, 262, "Add/Update", function() {
			var indicesText:String = animationIndicesInputText.text.trim();
			var indices:Array<Int> = [];
			if(indicesText.length > 0)
			{
				var indicesStr:Array<String> = animationIndicesInputText.text.trim().split(',');
				if(indicesStr.length > 0)
				{
					for (ind in indicesStr)
					{
						if(ind.contains('-'))
						{
							var splitIndices:Array<String> = ind.split('-');
							var indexStart:Int = Std.parseInt(splitIndices[0]);
							if(Math.isNaN(indexStart) || indexStart < 0) indexStart = 0;
	
							var indexEnd:Int = Std.parseInt(splitIndices[1]);
							if(Math.isNaN(indexEnd) || indexEnd < indexStart) indexEnd = indexStart;
	
							for (index in indexStart...indexEnd+1)
								indices.push(index);
						}
						else
						{
							var index:Int = Std.parseInt(ind);
							if(!Math.isNaN(index) && index > -1)
								indices.push(index);
						}
					}
				}
			}

			var addedAnim:AnimArray = newAnim(animationInputText.text, animationNameInputText.text);
			if(addedAnim.anim.trim() == '' || addedAnim.name.trim() == '')
			{
				animationStatus.text = 'Enter an animation name and a symbol or frame label.';
				return;
			}
			addedAnim.fps = Math.round(animationFramerate.value);
			addedAnim.loop = animationLoopCheckBox.checked;
			addedAnim.indices = indices;
			var atlasPath = animationAtlasInputText.text.trim();
			if(atlasPath != '') addedAnim.atlasPath = atlasPath;
			var existing = -1;
			for(i => anim in character.animationsArray)
			{
				if(anim.anim != addedAnim.anim) continue;
				existing = i;
				addedAnim.offsets = anim.offsets;
				if(anim.atlasAnimType != null) addedAnim.atlasAnimType = 'symbol';
				break;
			}
			if(animationFrameLabelCheckBox.checked) addedAnim.atlasAnimType = 'framelabel';
			if(!character.registerAnimation(addedAnim))
			{
				animationStatus.text = 'Check the atlas path, prefix, symbol or frame label and indices.';
				return;
			}
			if(existing < 0) character.animationsArray.push(addedAnim);
			else character.animationsArray[existing] = addedAnim;

			reloadAnimList();
			curAnim = character.animationsArray.indexOf(addedAnim);
			character.playAnim(addedAnim.anim, true);
			updateText();
			unsavedProgress = true;
			animationStatus.text = 'Animation ready to preview.';
		});

		var removeButton:PsychUIButton = new PsychUIButton(180, 262, "Remove", function() {
			for (anim in character.animationsArray)
				if(animationInputText.text == anim.anim)
				{
					var resetAnim = anim.anim == character.getAnimationName();
					character.removeRegisteredAnimation(anim.anim);
					character.animationsArray.remove(anim);

					if(resetAnim && character.animationsArray.length > 0) {
						curAnim = FlxMath.wrap(curAnim, 0, anims.length-1);
						character.playAnim(anims[curAnim].anim, true);
					}
					reloadAnimList();
					unsavedProgress = true;
					animationStatus.text = 'Animation removed.';
					break;
				}
		});
		reloadAnimList();
		animationDropDown.selectedLabel = anims[0] != null ? anims[0].anim : '';

		tab_group.add(new FlxText(animationDropDown.x, animationDropDown.y - 18, 100, 'Animations:'));
		tab_group.add(new FlxText(animationInputText.x, animationInputText.y - 18, 100, 'Animation name:'));
		tab_group.add(new FlxText(animationFramerate.x, animationFramerate.y - 18, 100, 'Framerate:'));
		tab_group.add(new FlxText(animationNameInputText.x, animationNameInputText.y - 18, 150, 'Animation Symbol Name/Tag:'));
		tab_group.add(new FlxText(animationIndicesInputText.x, animationIndicesInputText.y - 18, 170, 'ADVANCED - Animation Indices:'));
		tab_group.add(new FlxText(15, 197, 168, 'Atlas path (optional)'));

		tab_group.add(animationInputText);
		tab_group.add(animationNameInputText);
		tab_group.add(animationIndicesInputText);
		tab_group.add(animationAtlasInputText);
		tab_group.add(animationFrameLabelCheckBox);
		tab_group.add(animationStatus);
		tab_group.add(animationFramerate);
		tab_group.add(animationLoopCheckBox);
		tab_group.add(addUpdateButton);
		tab_group.add(removeButton);
		tab_group.add(animationDropDown);
	}

	var imageInputText:PsychUIInputText;
	var healthIconInputText:PsychUIInputText;
	var vocalsInputText:PsychUIInputText;

	var singDurationStepper:PsychUINumericStepper;
	var scaleStepper:PsychUINumericStepper;
	var positionXStepper:PsychUINumericStepper;
	var positionYStepper:PsychUINumericStepper;
	var positionCameraXStepper:PsychUINumericStepper;
	var positionCameraYStepper:PsychUINumericStepper;

	var flipXCheckBox:PsychUICheckBox;
	var noAntialiasingCheckBox:PsychUICheckBox;
	var animatedIconCheckBox:PsychUICheckBox;

	var healthColorStepperR:PsychUINumericStepper;
	var healthColorStepperG:PsychUINumericStepper;
	var healthColorStepperB:PsychUINumericStepper;
	function addCharacterUI()
	{
		var tab_group = UI_characterbox.getTab('Character').menu;

		imageInputText = new PsychUIInputText(15, 30, 200, character.imageFile, 8);
		var reloadImage:PsychUIButton = new PsychUIButton(imageInputText.x + 210, imageInputText.y - 3, "Reload Image", function()
		{
			reloadCharacterImage();
		});

		var decideIconColor:PsychUIButton = new PsychUIButton(reloadImage.x, reloadImage.y + 30, "Get Icon Color", function()
			{
				var coolColor:FlxColor = FlxColor.fromInt(CoolUtil.dominantColor(healthIcon));
				character.healthColorArray[0] = coolColor.red;
				character.healthColorArray[1] = coolColor.green;
				character.healthColorArray[2] = coolColor.blue;
				updateHealthBar();
			});

		healthIconInputText = new PsychUIInputText(15, imageInputText.y + 35, 75, healthIcon.getCharacter(), 8);
			
		animatedIconCheckBox = new PsychUICheckBox(healthIconInputText.x + 85, healthIconInputText.y + 2, "Animated Icon", 120);
		animatedIconCheckBox.checked = character.animatedIcon == true;
		animatedIconCheckBox.onClick = function() {
		character.animatedIcon = animatedIconCheckBox.checked;
		healthIcon.changeIcon(character.healthIcon, false, character.animatedIcon);
	};

		vocalsInputText = new PsychUIInputText(15, healthIconInputText.y + 35, 75, character.vocalsFile != null ? character.vocalsFile : '', 8);	
			
		singDurationStepper = new PsychUINumericStepper(15, vocalsInputText.y + 45, 0.1, 4, 0, 999, 1);

		scaleStepper = new PsychUINumericStepper(15, singDurationStepper.y + 40, 0.1, 1, 0.05, 10, 2);

		flipXCheckBox = new PsychUICheckBox(singDurationStepper.x + 98, singDurationStepper.y, "Flip X", 50);
		flipXCheckBox.checked = character.flipX;
		if(character.isPlayer) flipXCheckBox.checked = !flipXCheckBox.checked;
		flipXCheckBox.onClick = function() {
			character.originalFlipX = !character.originalFlipX;
			character.flipX = (character.originalFlipX != character.isPlayer);
		};

		noAntialiasingCheckBox = new PsychUICheckBox(flipXCheckBox.x, flipXCheckBox.y + 40, "No Antialiasing", 80);
		noAntialiasingCheckBox.checked = character.noAntialiasing;
		noAntialiasingCheckBox.onClick = function() {
			character.antialiasing = false;
			if(!noAntialiasingCheckBox.checked && ClientPrefs.data.antialiasing) {
				character.antialiasing = true;
			}
			character.noAntialiasing = noAntialiasingCheckBox.checked;
		};

		positionXStepper = new PsychUINumericStepper(flipXCheckBox.x + 80, flipXCheckBox.y, 1, character.positionArray[0], -9000, 9000, 4, 38);
		positionYStepper = new PsychUINumericStepper(positionXStepper.x + 76, positionXStepper.y, 1, character.positionArray[1], -9000, 9000, 4, 38);

		positionCameraXStepper = new PsychUINumericStepper(positionXStepper.x, positionXStepper.y + 40, 1, character.cameraPosition[0], -9000, 9000, 4, 38);
		positionCameraYStepper = new PsychUINumericStepper(positionYStepper.x, positionYStepper.y + 40, 1, character.cameraPosition[1], -9000, 9000, 4, 38);

		var saveCharacterButton:PsychUIButton = new PsychUIButton(reloadImage.x, noAntialiasingCheckBox.y + 40, "Save Character", function() {
			saveCharacter();
		});

		healthColorStepperR = new PsychUINumericStepper(singDurationStepper.x, saveCharacterButton.y, 20, character.healthColorArray[0], 0, 255, 0, 28);
		healthColorStepperG = new PsychUINumericStepper(singDurationStepper.x + 65, saveCharacterButton.y, 20, character.healthColorArray[1], 0, 255, 0, 28);
		healthColorStepperB = new PsychUINumericStepper(singDurationStepper.x + 130, saveCharacterButton.y, 20, character.healthColorArray[2], 0, 255, 0, 28);

		tab_group.add(new FlxText(15, imageInputText.y - 18, 100, 'Image file name:'));
		tab_group.add(new FlxText(15, healthIconInputText.y - 18, 100, 'Health icon name:'));
		tab_group.add(new FlxText(15, vocalsInputText.y - 18, 100, 'Vocals File Postfix:'));
		tab_group.add(new FlxText(15, singDurationStepper.y - 18, 120, 'Sing Animation length:'));
		tab_group.add(new FlxText(15, scaleStepper.y - 18, 100, 'Scale:'));
		tab_group.add(new FlxText(positionXStepper.x, positionXStepper.y - 18, 100, 'Character X/Y:'));
		tab_group.add(new FlxText(positionCameraXStepper.x, positionCameraXStepper.y - 18, 100, 'Camera X/Y:'));
		tab_group.add(new FlxText(healthColorStepperR.x, healthColorStepperR.y - 18, 100, 'Health Bar R/G/B:'));
		tab_group.add(imageInputText);
		tab_group.add(reloadImage);
		tab_group.add(decideIconColor);
		tab_group.add(healthIconInputText);
		tab_group.add(animatedIconCheckBox);
		tab_group.add(vocalsInputText);
		tab_group.add(singDurationStepper);
		tab_group.add(scaleStepper);
		tab_group.add(flipXCheckBox);
		tab_group.add(noAntialiasingCheckBox);
		tab_group.add(positionXStepper);
		tab_group.add(positionYStepper);
		tab_group.add(positionCameraXStepper);
		tab_group.add(positionCameraYStepper);
		tab_group.add(healthColorStepperR);
		tab_group.add(healthColorStepperG);
		tab_group.add(healthColorStepperB);
		tab_group.add(saveCharacterButton);
	}

	public function UIEvent(id:String, sender:Dynamic) {
		//trace(id, sender);
		if(id == PsychUICheckBox.CLICK_EVENT)
			unsavedProgress = true;

		if(id == PsychUIInputText.CHANGE_EVENT)
		{
			if(sender == healthIconInputText) {
				var lastIcon = healthIcon.getCharacter();
				healthIcon.changeIcon(healthIconInputText.text, false, character.animatedIcon == true);
				character.healthIcon = healthIconInputText.text;
				if(lastIcon != healthIcon.getCharacter()) updatePresence();
				unsavedProgress = true;
			}
			else if(sender == vocalsInputText)
			{
				character.vocalsFile = vocalsInputText.text;
				unsavedProgress = true;
			}
			else if(sender == imageInputText)
			{
				// Keep the last working atlas until the candidate has been validated.
				unsavedProgress = true;
			}
		}
		else if(id == PsychUINumericStepper.CHANGE_EVENT)
		{
			if (sender == scaleStepper)
			{
				character.jsonScale = sender.value;
				character.scale.set(character.jsonScale, character.jsonScale);
				character.updateHitbox();
				updatePointerPos(false);
				unsavedProgress = true;
			}
			else if(sender == positionXStepper)
			{
				character.positionArray[0] = positionXStepper.value;
				updateCharacterPositions();
				unsavedProgress = true;
			}
			else if(sender == positionYStepper)
			{
				character.positionArray[1] = positionYStepper.value;
				updateCharacterPositions();
				unsavedProgress = true;
			}
			else if(sender == singDurationStepper)
			{
				character.singDuration = singDurationStepper.value;
				unsavedProgress = true;
			}
			else if(sender == positionCameraXStepper)
			{
				character.cameraPosition[0] = positionCameraXStepper.value;
				updatePointerPos();
				unsavedProgress = true;
			}
			else if(sender == positionCameraYStepper)
			{
				character.cameraPosition[1] = positionCameraYStepper.value;
				updatePointerPos();
				unsavedProgress = true;
			}
			else if(sender == healthColorStepperR)
			{
				character.healthColorArray[0] = Math.round(healthColorStepperR.value);
				updateHealthBar();
				unsavedProgress = true;
			}
			else if(sender == healthColorStepperG)
			{
				character.healthColorArray[1] = Math.round(healthColorStepperG.value);
				updateHealthBar();
				unsavedProgress = true;
			}
			else if(sender == healthColorStepperB)
			{
				character.healthColorArray[2] = Math.round(healthColorStepperB.value);
				updateHealthBar();
				unsavedProgress = true;
			}
		}
	}

	function reloadCharacterImage():Bool
	{
		var requested = imageInputText.text.trim();
		var previous = character.imageFile;
		var lastAnim = character.getAnimName();
		var working = [for (clip in character.animationsArray) if (clip != null && character.hasAnimation(clip.anim)) clip.anim];
		var replaced = false;
		try {
			if (requested == '') throw 'Empty atlas path';
			var keys = [for (key in requested.split(',')) key.trim()];
			for (raw in keys) {
				var key = raw.startsWith('shared:') ? raw.substr(7) : raw;
				#if flxanimate
				if (keys.length == 1 && Paths.hasAnimateAtlas(key)) continue;
				#end
				if (key == '' || !Paths.fileExists('images/' + key + '.png', IMAGE)
					|| (!Paths.fileExists('images/' + key + '.xml', TEXT) && !Paths.fileExists('images/' + key + '.txt', TEXT)
						&& !Paths.fileExists('images/' + key + '.json', TEXT)))
					throw 'Missing PNG or atlas metadata for ' + key;
			}
			character.imageFile = requested;
			replaced = true;
			character.reloadCharacterArt();
			for (clip in working) if (!character.hasAnimation(clip)) throw 'Missing animation ' + clip;
			if (character.frames == null && !character.isAnimateAtlas) throw 'Invalid texture atlas';
		} catch (error:Dynamic) {
			if (replaced) {
				character.imageFile = previous;
				character.reloadCharacterArt();
				if (lastAnim != '') character.playAnim(lastAnim,true); else character.dance();
			}
			if (fileStatus != null) fileStatus.text = 'Texture error: ' + Std.string(error);
			FlxG.log.warn('Character texture: ' + Std.string(error));
			FlxG.sound.play(Paths.sound('cancelMenu'),0.5);
			return false;
		}
		character.color = FlxColor.WHITE;
		character.alpha = 1;
		if (lastAnim != '' && character.hasAnimation(lastAnim)) character.playAnim(lastAnim,true); else character.dance();
		character.updateHitbox();
		updatePointerPos(false);
		if (fileStatus != null) fileStatus.text = 'Loaded ' + requested;
		if (previous != requested) unsavedProgress = true;
		return true;
	}

	function reloadCharacterOptions() {
		if(UI_characterbox == null) return;

		check_player.checked = character.isPlayer;
		imageInputText.text = character.imageFile;
		healthIconInputText.text = character.healthIcon;
		vocalsInputText.text = character.vocalsFile != null ? character.vocalsFile : '';
		singDurationStepper.value = character.singDuration;
		scaleStepper.value = character.jsonScale;
		flipXCheckBox.checked = character.originalFlipX;
		noAntialiasingCheckBox.checked = character.noAntialiasing;
		positionXStepper.value = character.positionArray[0];
		positionYStepper.value = character.positionArray[1];
		positionCameraXStepper.value = character.cameraPosition[0];
		positionCameraYStepper.value = character.cameraPosition[1];

		animatedIconCheckBox.checked = character.animatedIcon == true;
		reloadShadowOptions();
		reloadAnimationDropDown();
		updateHealthBar();
	}

	var holdingArrowsTime:Float = 0;
	var holdingArrowsElapsed:Float = 0;
	var holdingFrameTime:Float = 0;
	var holdingFrameElapsed:Float = 0;
	var undoOffsets:Array<Float> = null;
	override function update(elapsed:Float)
	{
		if (subState != null) { super.update(elapsed); return; }
		if (workspace != null && workspace.handle(this, saveCharacter, unsavedProgress)) { super.update(elapsed); return; }

		super.update(elapsed);
		if(editorPicker != null && editorPicker.busy) return;

		if(PsychUIInputText.focusOn != null)
		{
			ClientPrefs.toggleVolumeKeys(false);
			return;
		}
		ClientPrefs.toggleVolumeKeys(true);

		if (FlxG.keys.justPressed.F1 || touchPad.buttonF.justPressed || (helpBg.visible && (FlxG.keys.justPressed.ESCAPE || workspace.takeBack())))
		{
			toggleDetailedHelp();
			return;
		}
		if (helpBg.visible) return;

		if (!ClientPrefs.data.dragCharacterToMove)
		{
			isDraggingChar = false;
		}
		else
		{
			if (FlxG.mouse.justPressed && !isMouseOverUI() && !controls.mobileC)
			{
				var mouseWorld:FlxPoint = FlxG.mouse.getWorldPosition();
				if (character.overlapsPoint(mouseWorld))
				{
					undoOffsets = [character.offset.x, character.offset.y];
					isDraggingChar = true;
					dragStartTouch.set(mouseWorld.x, mouseWorld.y);
					var anim = anims[curAnim];
					if (anim != null)
					{
						dragStartPos[0] = character.offset.x;
						dragStartPos[1] = character.offset.y;
					}
					else
					{
						dragStartPos[0] = 0;
						dragStartPos[1] = 0;
					}
				}
				mouseWorld.put();
			}

			if (isDraggingChar && !controls.mobileC)
			{
				if (FlxG.mouse.justReleased)
				{
					isDraggingChar = false;
				}
				else
				{
					var mouseWorld:FlxPoint = FlxG.mouse.getWorldPosition();
					var deltaX:Float = mouseWorld.x - dragStartTouch.x;
					var deltaY:Float = mouseWorld.y - dragStartTouch.y;

					character.offset.x = dragStartPos[0] - deltaX;
					character.offset.y = dragStartPos[1] - deltaY;

					commitOffset(anims[curAnim]);
					mouseWorld.put();
				}
			}
		}

		var shiftMult:Float = 1;
		var ctrlMult:Float = 1;
		var shiftMultBig:Float = 1;
		if(FlxG.keys.pressed.SHIFT || touchPad.buttonC.pressed)
		{
			shiftMult = 4;
			shiftMultBig = 10;
		}
		if(FlxG.keys.pressed.CONTROL) ctrlMult = 0.25;

		// CAMERA CONTROLS
		if (FlxG.keys.pressed.J) FlxG.camera.scroll.x -= elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.K) FlxG.camera.scroll.y += elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.L) FlxG.camera.scroll.x += elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.I) FlxG.camera.scroll.y -= elapsed * 500 * shiftMult * ctrlMult;

		var lastZoom = FlxG.camera.zoom;
		if(FlxG.keys.justPressed.R && !FlxG.keys.pressed.CONTROL || touchPad.buttonZ.justPressed) FlxG.camera.zoom = 1;
		else if ((FlxG.keys.pressed.E || touchPad.buttonX.pressed) && FlxG.camera.zoom < 3) {
			FlxG.camera.zoom += elapsed * FlxG.camera.zoom * shiftMult * ctrlMult;
			if(FlxG.camera.zoom > 3) FlxG.camera.zoom = 3;
		}
		else if ((FlxG.keys.pressed.Q || touchPad.buttonY.pressed) && FlxG.camera.zoom > 0.1) {
			FlxG.camera.zoom -= elapsed * FlxG.camera.zoom * shiftMult * ctrlMult;
			if(FlxG.camera.zoom < 0.1) FlxG.camera.zoom = 0.1;
		}

		if(lastZoom != FlxG.camera.zoom) cameraZoomText.text = 'Zoom: ' + FlxMath.roundDecimal(FlxG.camera.zoom, 2) + 'x';

		// CHARACTER CONTROLS
		var changedAnim:Bool = false;
		if(anims.length > 1)
		{
			if((FlxG.keys.justPressed.W || touchPad.buttonV.justPressed) && (changedAnim = true)) curAnim--;
			else if((FlxG.keys.justPressed.S || touchPad.buttonD.justPressed) && (changedAnim = true)) curAnim++;

			if(changedAnim)
			{
				undoOffsets = null;
				curAnim = FlxMath.wrap(curAnim, 0, anims.length-1);
				character.playAnim(anims[curAnim].anim, true);
				updateText();
			}
		}

		var changedOffset = false;
		var moveKeysP = (controls.mobileC) ? [touchPad.buttonLeft.justPressed, touchPad.buttonRight.justPressed, touchPad.buttonUp.justPressed, touchPad.buttonDown.justPressed] : [FlxG.keys.justPressed.LEFT, FlxG.keys.justPressed.RIGHT, FlxG.keys.justPressed.UP, FlxG.keys.justPressed.DOWN];
		var moveKeys =  (controls.mobileC) ? [touchPad.buttonLeft.pressed, touchPad.buttonRight.pressed, touchPad.buttonUp.pressed, touchPad.buttonDown.pressed] : [FlxG.keys.pressed.LEFT, FlxG.keys.pressed.RIGHT, FlxG.keys.pressed.UP, FlxG.keys.pressed.DOWN];
		if (moveKeysP.contains(true) || (FlxG.mouse.justPressedRight && !isMouseOverUI()))
			undoOffsets = [character.offset.x, character.offset.y];
		if(moveKeysP.contains(true))
		{
			character.offset.x += ((moveKeysP[0] ? 1 : 0) - (moveKeysP[1] ? 1 : 0)) * shiftMultBig;
			character.offset.y += ((moveKeysP[2] ? 1 : 0) - (moveKeysP[3] ? 1 : 0)) * shiftMultBig;
			changedOffset = true;
		}

		if(moveKeys.contains(true))
		{
			holdingArrowsTime += elapsed;
			if(holdingArrowsTime > 0.6)
			{
				holdingArrowsElapsed += elapsed;
				while(holdingArrowsElapsed > (1/60))
				{
					character.offset.x += ((moveKeys[0] ? 1 : 0) - (moveKeys[1] ? 1 : 0)) * shiftMultBig;
					character.offset.y += ((moveKeys[2] ? 1 : 0) - (moveKeys[3] ? 1 : 0)) * shiftMultBig;
					holdingArrowsElapsed -= (1/60);
					changedOffset = true;
				}
			}
		}
		else holdingArrowsTime = 0;

		if(FlxG.mouse.pressedRight && !isMouseOverUI() && (FlxG.mouse.deltaScreenX != 0 || FlxG.mouse.deltaScreenY != 0))
		{
			character.offset.x -= FlxG.mouse.deltaScreenX / FlxG.camera.zoom;
			character.offset.y -= FlxG.mouse.deltaScreenY / FlxG.camera.zoom;
			changedOffset = true;
		}

		if(FlxG.keys.pressed.CONTROL)
		{
			if(FlxG.keys.justPressed.C)
			{
				copiedOffset[0] = character.offset.x;
				copiedOffset[1] = character.offset.y;
			}
			else if(FlxG.keys.justPressed.V)
			{
				undoOffsets = [character.offset.x, character.offset.y];
				character.offset.x = copiedOffset[0];
				character.offset.y = copiedOffset[1];
				changedOffset = true;
			}
			else if(FlxG.keys.justPressed.R)
			{
				undoOffsets = [character.offset.x, character.offset.y];
				character.offset.set(0, 0);
				changedOffset = true;
			}
			else if(FlxG.keys.justPressed.Z && undoOffsets != null)
			{
				character.offset.x = undoOffsets[0];
				character.offset.y = undoOffsets[1];
				changedOffset = true;
			}
		}
		if (touchPad.buttonA.justPressed)
		{
			undoOffsets = [character.offset.x, character.offset.y];
			character.offset.x = copiedOffset[0];
			character.offset.y = copiedOffset[1];
			changedOffset = true;
		}

		if (changedOffset) commitOffset(anims[curAnim]);

		var txt = 'ERROR: No Animation Found';
		var clr = FlxColor.RED;
		if(!character.isAnimationNull())
		{
			if(FlxG.keys.pressed.A || FlxG.keys.pressed.D)
			{
				holdingFrameTime += elapsed;
				if(holdingFrameTime > 0.5) holdingFrameElapsed += elapsed;
			}
			else holdingFrameTime = 0;

			if(FlxG.keys.justPressed.SPACE)
				character.playAnim(character.getAnimationName(), true);

			var frames:Int = -1;
			var length:Int = -1;
			if(!character.isAnimateAtlas && character.animation.curAnim != null)
			{
				frames = character.animation.curAnim.curFrame;
				length = character.animation.curAnim.numFrames;
			}
			else if(character.isAnimateAtlas && character.atlas.anim != null)
			{
				frames = character.atlas.anim.curFrame;
				length = character.atlas.anim.length;
			}

			if(length >= 0)
			{
				if(FlxG.keys.justPressed.A || FlxG.keys.justPressed.D || holdingFrameTime > 0.5)
				{
					var isLeft = false;
					if((holdingFrameTime > 0.5 && FlxG.keys.pressed.A) || FlxG.keys.justPressed.A) isLeft = true;
					character.animPaused = true;
	
					if(holdingFrameTime <= 0.5 || holdingFrameElapsed > 0.1)
					{
						frames = FlxMath.wrap(frames + Std.int(isLeft ? -shiftMult : shiftMult), 0, length-1);
						if(!character.isAnimateAtlas) character.animation.curAnim.curFrame = frames;
						else character.atlas.anim.curFrame = frames;
						holdingFrameElapsed -= 0.1;
					}
				}
	
				txt = 'Frames: ( $frames / ${length-1} )';
				//if(character.animation.curAnim.paused) txt += ' - PAUSED';
				clr = FlxColor.WHITE;
			}
		}
		if(txt != frameAdvanceText.text) frameAdvanceText.text = txt;
		frameAdvanceText.color = clr;

		// OTHER CONTROLS
		if(FlxG.keys.justPressed.F12 || touchPad.buttonS.justPressed)
			silhouettes.visible = !silhouettes.visible;


		if(workspace.takeBack() || FlxG.keys.justPressed.ESCAPE || touchPad.buttonB.justPressed)
		{
			if(!_goToPlayState)
			{
				if(!unsavedProgress)
				{
					MusicBeatState.switchState(new states.editors.MasterEditorMenu());
					FlxG.sound.playMusic(Paths.music('freakyMenu'));
				}
				else openSubState(new ExitConfirmationPrompt());
			}
			else
			{
				FlxG.mouse.visible = false;
				MusicBeatState.switchState(new PlayState());
			}
			return;
		}
	}

	function toggleDetailedHelp():Void
	{
		helpBg.visible = !helpBg.visible;
		helpTexts.visible = helpBg.visible;
		if (controls.mobileC) touchPad.forEachAlive(function(button:TouchButton)
		{
			if (button.tag != 'F') button.visible = !helpBg.visible;
		});
	}

	final assetFolder = 'week1';  //load from assets/week1/
	inline function loadBG()
	{
		var lastLoaded = Paths.currentLevel;
		Paths.currentLevel = assetFolder;

		/////////////
		// bg data //
		/////////////
		#if !BASE_GAME_FILES
		camEditor.bgColor = options.OptionsMenuTheme.previewSurfaceColor();
		#else
		var bg:BGSprite = new BGSprite('stageback', -600, -200, 0.9, 0.9);
		add(bg);

		var stageFront:BGSprite = new BGSprite('stagefront', -650, 600, 0.9, 0.9);
		stageFront.setGraphicSize(Std.int(stageFront.width * 1.1));
		stageFront.updateHitbox();
		add(stageFront);
		#end

		dadPosition.set(100, 100);
		bfPosition.set(770, 100);
		/////////////

		Paths.currentLevel = lastLoaded;
	}

	inline function updatePointerPos(?snap:Bool = true)
	{
		if(character == null || cameraFollowPointer == null) return;

		var role = character.isPlayer ? CameraTarget.PLAYER : isGirlfriendRole() ? CameraTarget.GIRLFRIEND : CameraTarget.OPPONENT;
		var point = CameraTarget.point(character, role);
		cameraFollowPointer.setPosition(point.x - cameraFollowPointer.width / 2, point.y - cameraFollowPointer.height / 2);
		if (snap) FlxG.camera.scroll.set(point.x - FlxG.width / 2, point.y - FlxG.height / 2);
		point.put();
	}

	inline function updateHealthBar()
	{
		healthColorStepperR.value = character.healthColorArray[0];
		healthColorStepperG.value = character.healthColorArray[1];
		healthColorStepperB.value = character.healthColorArray[2];
		healthBar.leftBar.color = healthBar.rightBar.color = FlxColor.fromRGB(character.healthColorArray[0], character.healthColorArray[1], character.healthColorArray[2]);
		healthIcon.changeIcon(character.healthIcon, false, character.animatedIcon == true);
		updatePresence();
	}

	function isMouseOverUI():Bool
	{
		if(editorPicker != null && editorPicker.busy) return true;
		if(editorGuide != null && editorGuide.visible && FlxG.mouse.overlaps(editorGuide, camHUD)) return true;
		if (workspace != null && FlxG.mouse.getScreenPosition(camHUD).y < EditorTheme.HEADER_HEIGHT) return true;
		var mouseX = FlxG.mouse.screenX;
		var mouseY = FlxG.mouse.screenY;

		if (UI_box != null && UI_box.visible && UI_box.bg != null)
		{
			if (mouseX >= UI_box.x && mouseX <= UI_box.x + UI_box.bg.width &&
				mouseY >= UI_box.y && mouseY <= UI_box.y + UI_box.bg.height)
				return true;
			
			if (UI_characterbox != null && UI_characterbox.visible && UI_characterbox.bg != null)
			{
				if (mouseX >= UI_characterbox.x && mouseX <= UI_characterbox.x + UI_characterbox.bg.width &&
					mouseY >= UI_characterbox.y && mouseY <= UI_characterbox.y + UI_characterbox.bg.height)
					return true;
			}
		}

		if (helpBg != null && helpBg.visible)
		{
			return true;
		}

		if (controls.mobileC && touchPad != null)
		{
			var isOverButton = false;
			touchPad.forEachAlive(function(button:TouchButton) {
				if (button.visible && !isOverButton)
				{
					if (mouseX >= button.x && mouseX <= button.x + button.width &&
						mouseY >= button.y && mouseY <= button.y + button.height)
						isOverButton = true;
				}
			});
			return isOverButton;
		}

		return false;
	}
	
	inline function updatePresence() {
		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("Character Editor", "Character: " + _char, healthIcon.getCharacter());
		#end
	}

	inline function reloadAnimList()
	{
		anims = character.animationsArray;
		if(anims.length > 0) character.playAnim(anims[0].anim, true);
		curAnim = 0;

		updateText();
		if(animationDropDown != null) reloadAnimationDropDown();
	}

	inline function updateText()
	{
		animsTxt.removeFormat(selectedFormat);

		var intendText:String = '';
		var first:Int = Std.int(Math.max(0, Math.min(curAnim - 6, anims.length - 14)));
		var end:Int = Std.int(Math.min(anims.length, first + 14));
		for (num in first...end)
		{
			var anim = anims[num];
			if(num > first) intendText += '\n';

			if(num == curAnim)
			{
				var n:Int = intendText.length;
				intendText += anim.anim + ": " + anim.offsets;
				animsTxt.addFormat(selectedFormat, n, intendText.length);
			}
			else intendText += anim.anim + ": " + anim.offsets;
		}
		if(anims.length > 14) intendText += '\n[' + (first + 1) + '-' + end + ' of ' + anims.length + ']';
		animsTxt.text = intendText;
	}

	inline function updateCharacterPositions()
	{
		if (character == null) return;
		if (!character.isPlayer) character.setPosition(dadPosition.x, dadPosition.y);
		else character.setPosition(bfPosition.x, bfPosition.y);

		character.x += character.positionArray[0];
		character.y += character.positionArray[1];
		updatePointerPos(false);
	}

	inline function isGirlfriendRole():Bool
	{
		return _char == 'gf' || _char.startsWith('gf-') || _char.endsWith('-gf') || _char == 'nene';
	}

	inline function predictCharacterIsNotPlayer(name:String)
	{
		return (name != 'bf' && !name.startsWith('bf-') && !name.endsWith('-player') && !name.endsWith('-playable') && !name.endsWith('-dead')) ||
				name.endsWith('-opponent') || name.startsWith('gf-') || name.endsWith('-gf') || name == 'gf';
	}

	/** Keep keyboard, mouse and touch edits consistent on imported animations
	 * whose optional offsets were absent or incomplete in the original JSON. */
	function commitOffset(anim:AnimArray):Void
	{
		if (anim == null || !Math.isFinite(character.offset.x) || !Math.isFinite(character.offset.y)) return;
		if (anim.offsets == null || anim.offsets.length != 2) anim.offsets = [0, 0];
		anim.offsets[0] = character.offset.x;
		anim.offsets[1] = character.offset.y;
		character.addOffset(anim.anim, character.offset.x, character.offset.y);
		unsavedProgress = true;
		updateText();
	}

	inline function newAnim(anim:String, name:String):AnimArray
	{
		return {
			offsets: [0, 0],
			loop: false,
			fps: 24,
			anim: anim,
			indices: [],
			name: name
		};
	}

	var characterList:Array<String> = [];
	function reloadCharacterDropDown() {
		characterList = Mods.mergeAllTextsNamed('data/characterList.txt');
		var foldersToCheck:Array<String> = Mods.directoriesWithFile(Paths.getSharedPath(), 'characters/');
		for (folder in foldersToCheck)
			for (file in Paths.readDirectory(folder))
				if(file.toLowerCase().endsWith('.json'))
				{
					var charToCheck:String = file.substr(0, file.length - 5);
					if(!characterList.contains(charToCheck))
						characterList.push(charToCheck);
				}

		backend.NativeSong.addEditorIds('characters',characterList);
		if(characterList.length < 1) characterList.push('');
		charDropDown.list = characterList;
		charDropDown.selectedLabel = _char;
	}

	function reloadAnimationDropDown() {
		var animList:Array<String> = [];
		for (anim in anims) animList.push(anim.anim);
		if(animList.length < 1) animList.push('NO ANIMATIONS'); //Prevents crash

		animationDropDown.list = animList;
	}

	// save
	var _file:FileReference;
	function onSaveComplete(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		unsavedProgress = false;
		FlxG.log.notice("Successfully saved file.");
	}

	/**
		* Called when the save file dialog is cancelled.
		*/
	function onSaveCancel(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	/**
		* Called if there is an error while saving the gameplay recording.
		*/
	function onSaveError(_):Void
	{
		if(_file == null) return;
		_file.removeEventListener(Event.COMPLETE, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		FlxG.log.error("Problem saving file");
	}

	function saveCharacter() {
		if(editorPicker == null || editorPicker.busy) return;
		if(imageInputText != null && imageInputText.text.trim() != character.imageFile && !reloadCharacterImage()) return;
		PsychUIInputText.focusOn = null;

		var json:Dynamic = {
			"animations": character.animationsArray,
			"image": character.imageFile,
			"scale": character.jsonScale,
			"sing_duration": character.singDuration,
			"healthicon": character.healthIcon,

			"position":	character.positionArray,
			"camera_position": character.cameraPosition,

			"flip_x": character.originalFlipX,
			"no_antialiasing": character.noAntialiasing,
			"healthbar_colors": character.healthColorArray,
			"vocals_file": character.vocalsFile,
			"animatedIcon": character.animatedIcon,
			"_editor_isPlayer": character.isPlayer
		};
		if (character.authoredDanceEvery>0) Reflect.setField(json,'sereinDanceEvery',character.authoredDanceEvery);
		backend.CharacterShadowData.write(json, character.shadowSettings);

		var data:String = PsychJsonPrinter.print(json, ['offsets', 'position', 'healthbar_colors', 'camera_position', 'indices']);

		if(data.length > 0) editorPicker.saveJson(data, '$_char.json', function(path) {
			unsavedProgress = false;
			fileStatus.text = 'Saved';
		}, function() fileStatus.text = 'Save cancelled', function(error) {
			fileStatus.text = 'Save failed';
			FlxG.log.error(error);
		});
	}

	function openCharacterJson():Void
	{
		if(editorPicker == null || editorPicker.busy) return;
		PsychUIInputText.focusOn = null;
		editorPicker.openJson(function(file)
		{
			var candidate:Character = null;
			try
			{
				var data:Dynamic = haxe.Json.parse(file.bytes.toString());
				var image:Dynamic = Reflect.field(data, 'image');
				var asset:Dynamic = Reflect.field(data, 'assetPath');
				if((!Std.isOfType(image, String) || image == '') && (!Std.isOfType(asset, String) || asset == ''))
					throw 'A character image or asset path is required.';
				var player:Dynamic = Reflect.field(data, '_editor_isPlayer');
				candidate = new Character(0, 0, Character.DEFAULT_CHARACTER, Std.isOfType(player, Bool) ? player : character.isPlayer);
				candidate.loadCharacterFile(data);
			}
			catch(error:Dynamic)
			{
				if(candidate != null) candidate.destroy();
				fileStatus.text = 'Could not open character JSON.';
				FlxG.log.error(Std.string(error));
				return;
			}

			var previous = character;
			var index = members.indexOf(previous);
			_char = haxe.io.Path.withoutExtension(file.name);
			clearEditHistory();
			character = candidate;
			character.curCharacter = character.name = _char;
			character.debugMode = true;
			remove(previous, true);
			previous.destroy();
			insert(index, character);
			reloadAnimList();
			reloadCharacterOptions();
			updateCharacterPositions();
			updateHealthBar();
			unsavedProgress = false;
			fileStatus.text = 'Opened ' + file.name;
		}, null, function(error)
		{
			fileStatus.text = 'Could not open character JSON.';
			FlxG.log.error(error);
		});
	}

	function onMouseEvent(e:MouseEvent):Void
	{
		if (!controls.mobileC || FlxG.stage == null || UI_box == null || UI_characterbox == null)
			return;

		if (isDraggingChar) return;

		switch (e.type)
		{
			case MouseEvent.MOUSE_DOWN:
				if (!isMouseOverUI())
				{
					var mouse = new Point(e.stageX, e.stageY);
					cameraPosition.x = FlxG.camera.scroll.x + mouse.x;
					cameraPosition.y = FlxG.camera.scroll.y + mouse.y;
					isDragging = true;
				}

			case MouseEvent.MOUSE_MOVE if (isDragging):
				var mouse = new Point(e.stageX, e.stageY);
				FlxG.camera.scroll.x = cameraPosition.x - mouse.x;
				FlxG.camera.scroll.y = cameraPosition.y - mouse.y;

			case MouseEvent.MOUSE_UP:
				isDragging = false;
		}
    }

	function getWorldFromScreen(screenX:Float, screenY:Float):FlxPoint 
	{
		var cam = FlxG.camera;
		return FlxPoint.get(
			(screenX - cam.x) / cam.zoom + cam.scroll.x,
			(screenY - cam.y) / cam.zoom + cam.scroll.y
		);
	}

	function onTouchEvent(e:TouchEvent):Void 
	{
		if (!controls.mobileC || FlxG.stage == null)
			return;

		if (!ClientPrefs.data.dragCharacterToMove)
		{
			isDraggingChar = false;
			return;
		}

		var touchX:Float = e.stageX;
		var touchY:Float = e.stageY;

		switch (e.type) {
			case TouchEvent.TOUCH_BEGIN:
				var mouseWorld = getWorldFromScreen(touchX, touchY);
				if (character.overlapsPoint(mouseWorld) && !isMouseOverUI()) {
					undoOffsets = [character.offset.x, character.offset.y];
					isDraggingChar = true;
					dragStartTouch.set(mouseWorld.x, mouseWorld.y);
					var anim = anims[curAnim];
					if (anim != null)
					{
						dragStartPos[0] = character.offset.x;
						dragStartPos[1] = character.offset.y;
					}
					else
					{
						dragStartPos[0] = 0;
						dragStartPos[1] = 0;
					}
				}
				mouseWorld.put();

			case TouchEvent.TOUCH_MOVE:
				if (isDraggingChar) {
					var mouseWorld = getWorldFromScreen(touchX, touchY);
					var deltaX = mouseWorld.x - dragStartTouch.x;
					var deltaY = mouseWorld.y - dragStartTouch.y;

					character.offset.x = dragStartPos[0] - deltaX;
					character.offset.y = dragStartPos[1] - deltaY;

					commitOffset(anims[curAnim]);
					mouseWorld.put();
				}

			case TouchEvent.TOUCH_END:
				isDraggingChar = false;
		}
	}

	override function destroy()
	{
		if (controls.mobileC && FlxG.stage != null)
		{
			FlxG.stage.removeEventListener(MouseEvent.MOUSE_DOWN, onMouseEvent);
			FlxG.stage.removeEventListener(MouseEvent.MOUSE_MOVE, onMouseEvent);
			FlxG.stage.removeEventListener(MouseEvent.MOUSE_UP, onMouseEvent);

			FlxG.stage.removeEventListener(TouchEvent.TOUCH_BEGIN, onTouchEvent);
			FlxG.stage.removeEventListener(TouchEvent.TOUCH_MOVE, onTouchEvent);
			FlxG.stage.removeEventListener(TouchEvent.TOUCH_END, onTouchEvent);
		}

		if (dragStartTouch != null) dragStartTouch.put();
		isDragging = false;
		isDraggingChar = false;
		super.destroy();
	}
}
