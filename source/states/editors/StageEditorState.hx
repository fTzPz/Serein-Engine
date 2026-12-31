package states.editors;

import backend.CameraTarget;
import backend.StageData;
import objects.Character;

import flixel.FlxObject;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.util.FlxDestroyUtil;



import psychlua.ModchartSprite;

import states.editors.content.Prompt;
import states.editors.content.PreloadListSubState;
import backend.ui.SereinEditorTheme;
import backend.ui.SereinEditorChrome;
import backend.EditorFilePicker;
import backend.EditorFilePicker.EditorPickedFile;
import backend.StageImageImport;

class StageEditorState extends MusicBeatState implements PsychUIEventHandler.PsychUIEvent
{
	var workspace:EditorWorkspace;
	final minZoom = 0.1;
	final maxZoom = 2;

	var gf:Character;
	var dad:Character;
	var boyfriend:Character;
	var stageJson:StageFile;

	var camGame:FlxCamera;
	public var camHUD:FlxCamera;

	var UI_stagebox:PsychUIBox;
	var UI_box:PsychUIBox;
	var spriteList_box:PsychUIBox;
	var editorPicker:EditorFilePicker;
	var stageSprites:Array<StageEditorMetaSprite> = [];
	public function new(stageToLoad:String = 'stage', cachedJson:StageFile = null)
	{
		lastLoadedStage = stageToLoad;
		stageJson = cachedJson == null ? null : StageData.normalize(cachedJson);
		unsavedProgress = cachedJson != null;
		super();
	}

	var lastLoadedStage:String;
	var camFollow:FlxObject = new FlxObject(0, 0, 1, 1);

	var helpBg:FlxSprite;
	var helpTexts:FlxSpriteGroup;
	var posTxt:FlxText;
	var outputTxt:FlxText;

	var animationEditor:StageEditorAnimationSubstate;
	var unsavedProgress:Bool = false;
	
	var selectionSprites:FlxSpriteGroup = new FlxSpriteGroup();
	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		camGame = initPsychCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		FlxG.cameras.add(camHUD, false);

		#if DISCORD_ALLOWED
		DiscordClient.changePresence('Stage Editor', 'Stage: ' + lastLoadedStage);
		#end

		if(stageJson == null) stageJson = backend.NativeSong.editorStage(lastLoadedStage);
		FlxG.camera.follow(null, LOCKON, 0);

		loadJsonAssetDirectory();
		gf = new Character(0, 0, stageJson._editorMeta != null ? stageJson._editorMeta.gf : 'gf', false, true, true);
		gf.visible = !(stageJson.hide_girlfriend);
		gf.scrollFactor.set(0.95, 0.95);
		dad = new Character(0, 0, stageJson._editorMeta != null ? stageJson._editorMeta.dad : 'dad', false, true);
		boyfriend = new Character(0, 0, stageJson._editorMeta != null ? stageJson._editorMeta.boyfriend : 'bf', true, true);

		for (i in 0...4)
		{
			var spr:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.LIME);
			spr.alpha = 0.8;
			selectionSprites.add(spr);
		}

		FlxG.camera.zoom = stageJson.defaultZoom;
		repositionGirlfriend();
		repositionDad();
		repositionBoyfriend();
		var point = focusOnTarget('boyfriend');
		FlxG.camera.scroll.set(point.x - FlxG.width/2, point.y - FlxG.height/2);
		point.put();
		editorPicker = new EditorFilePicker();
		add(editorPicker);

		screenUI();
		spriteCreatePopup();
		editorUI();
		
		add(camFollow);
		updateSpriteList();

		addHelpScreen();

		FlxG.mouse.visible = true;
		animationEditor = new StageEditorAnimationSubstate();
		workspace = new EditorWorkspace('Stage Editor',
			'1. Choose a stage, or create a template in the Stage inspector.

2. Add a PNG. For animated layers select the matching XML, JSON or TXT when prompted.

3. Object edits position, scale, scroll factor and visibility.

4. Set the camera and character positions, then Save the stage JSON.

W/S: layer   Arrows: move object   Ctrl+S: save
Q/E: zoom   J/K/L/I: move camera   F1: complete controls
Stage JSON belongs in mods/<your-mod>/stages/.', [UI_stagebox, UI_box, spriteList_box]);
		workspace.cameras = [camHUD];
		add(workspace);


		addTouchPad('LEFT_FULL', 'CHARACTER_EDITOR');
		addTouchPadCamera();

		super.create();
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

	function loadJsonAssetDirectory()
	{
		var directory:String = 'shared';
		var weekDir:String = stageJson.directory;
		if (weekDir != null && weekDir.length > 0 && weekDir != '') directory = weekDir;

		Paths.setCurrentLevel(directory);
		trace('Setting asset folder to ' + directory);
	}

	var showSelectionQuad:Bool = true;
	function addHelpScreen()
	{
		#if FLX_DEBUG
		var btn = 'F3';
		#else
		var btn = 'F2';
		#end

		var str:Array<String> = (controls.mobileC) ? ["X/Y - Camera Zoom In/Out",
			"G + Arrow Buttons - Move Camera",
			"Z - Reset Camera Zoom",
			"Arrow Buttons/Drag - Move Object",
			"",
			"S - Toggle HUD",
			// "F12 - Toggle Selection Rectangle",
			// "Hold Control - Move Objects pixel-by-pixel and Camera 4x slower",
			"Hold C - Move Objects and Camera 4x faster"
		] : ["E/Q - Camera Zoom In/Out",
			"J/K/L/I - Move Camera",
			"R - Reset Camera Zoom",
			"Arrow Keys/Mouse & Right Click - Move Object",
			"",
			'$btn - Toggle HUD',
			"F12 - Toggle Selection Rectangle",
			"Hold Shift - Move Objects and Camera 4x faster",
			"Hold Control - Move Objects pixel-by-pixel and Camera 4x slower"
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

			var helpText:FlxText = new FlxText(0, 0, 680, txt, 16);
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

	function updateSpriteList()
	{
		for (spr in stageSprites)
			if(spr != null && !StageData.reservedNames.contains(spr.type))
				spr.sprite = FlxDestroyUtil.destroy(spr.sprite);

		stageSprites = [];
		var list:Map<String, FlxSprite> = [];
		if(stageJson.objects != null && stageJson.objects.length > 0)
		{
			list = StageData.addObjectsToState(stageJson.objects, gf, dad, boyfriend, null, true);
			// A missing atlas must not shift selection indices or erase the layer on save.
			var byIndex = new Map<Int,FlxSprite>();
			for (spr in list) byIndex.set(spr.ID,spr);
			for (index => data in stageJson.objects) {
				if (data == null) continue;
				var sprite = byIndex.get(index);
				if (sprite == null) {
					if (StageData.reservedNames.contains(data.type)) continue;
					var placeholder = new ModchartSprite(data.x ?? 0,data.y ?? 0);
					placeholder.makeGraphic(48,48,0xCCDD357A);
					placeholder.alpha = data.alpha ?? 1;
					placeholder.angle = data.angle ?? 0;
					placeholder.flipX = data.flipX==true;
					placeholder.flipY = data.flipY==true;
					sprite = placeholder;
				}
				var layer = new StageEditorMetaSprite(data,sprite);
				if (!byIndex.exists(index)) layer.markMissing();
				stageSprites.push(layer);
			}

			/*for (num => spr in stageSprites)
				trace('$num: ${spr.type}, ${spr.name}');*/
		}

		for (character in ['gf', 'dad', 'boyfriend'])
			if(!list.exists(character))
				stageSprites.push(new StageEditorMetaSprite({type: character}, Reflect.field(this, character)));

		updateSpriteListRadio();
	}

	var spriteListRadioGroup:PsychUIRadioGroup;
	var focusRadioGroup:PsychUIRadioGroup;

	function screenUI()
	{
		var lowQualityCheckbox:PsychUICheckBox = null;
		var highQualityCheckbox:PsychUICheckBox = null;
		function visibilityFilterUpdate()
		{
			curFilters = 0;
			if(lowQualityCheckbox.checked) curFilters |= LOW_QUALITY;
			if(highQualityCheckbox.checked) curFilters |= HIGH_QUALITY;
		}

		spriteList_box = new PsychUIBox(16, 82, 330, 260, ['Sprite List']);
		spriteList_box.scrollFactor.set();
		spriteList_box.cameras = [camHUD];
		add(spriteList_box);
		addSpriteListBox();

		var bg:FlxSprite = new FlxSprite(0, FlxG.height - 60).makeGraphic(1, 1, SereinEditorTheme.BASE);
		bg.cameras = [camHUD];
		bg.alpha = 0.94;
		bg.scale.set(FlxG.width, FlxG.height - bg.y);
		bg.updateHitbox();
		add(bg);
		
		var tipText:FlxText = new FlxText(0, FlxG.height - 44, 300, 'Press ${(controls.mobileC) ? 'F' : 'F1'} for Help', 20);
		tipText.alignment = CENTER;
		tipText.cameras = [camHUD];
		tipText.scrollFactor.set();
		tipText.screenCenter(X);
		tipText.active = false;
		add(tipText);

		var targetTxt:FlxText = new FlxText(30, FlxG.height - 52, 300, 'Camera Target', 16);
		targetTxt.alignment = CENTER;
		targetTxt.cameras = [camHUD];
		targetTxt.scrollFactor.set();
		targetTxt.active = false;
		add(targetTxt);

		focusRadioGroup = new PsychUIRadioGroup(targetTxt.x, FlxG.height - 24, ['dad', 'boyfriend', 'gf'], 10, 0, true);
		focusRadioGroup.onClick = function() {
			//trace('Changed focus to $target');
			var point = focusOnTarget(focusRadioGroup.labels[focusRadioGroup.checked]);
			camFollow.setPosition(point.x, point.y);
			point.put();
			FlxG.camera.target = camFollow;
		}
		focusRadioGroup.radios[0].label = 'Opponent';
		focusRadioGroup.radios[1].label = 'Boyfriend';
		focusRadioGroup.radios[2].label = 'Girlfriend';

		for (radio in focusRadioGroup.radios)
			radio.text.size = 11;
		
		focusRadioGroup.cameras = [camHUD];
		add(focusRadioGroup);

		lowQualityCheckbox = new PsychUICheckBox(FlxG.width - 240, FlxG.height - 36, 'Can see Low Quality Sprites?', 90);
		lowQualityCheckbox.cameras = [camHUD];
		lowQualityCheckbox.onClick = visibilityFilterUpdate;
		lowQualityCheckbox.checked = false;
		add(lowQualityCheckbox);

		highQualityCheckbox = new PsychUICheckBox(FlxG.width - 120, FlxG.height - 36, 'Can see High Quality Sprites?', 90);
		highQualityCheckbox.cameras = [camHUD];
		highQualityCheckbox.onClick = visibilityFilterUpdate;
		highQualityCheckbox.checked = true;
		add(highQualityCheckbox);
		visibilityFilterUpdate();

		posTxt = new FlxText(0, 84, 500, 'X: 0\nY: 0', 20);
		posTxt.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		posTxt.borderSize = 2;
		posTxt.cameras = [camHUD];
		posTxt.screenCenter(X);
		posTxt.visible = false;
		add(posTxt);

		outputTxt = new FlxText(0, 44, 800, '', 24);
		outputTxt.alignment = CENTER;
		outputTxt.borderStyle = OUTLINE_FAST;
		outputTxt.borderSize = 1;
		outputTxt.cameras = [camHUD];
		outputTxt.screenCenter();
		outputTxt.alpha = 0;
		add(outputTxt);
	}

	function addSpriteListBox()
	{
		var tab_group = spriteList_box.getTab('Sprite List').menu;
		spriteListRadioGroup = new PsychUIRadioGroup(10, 10, [], 25, 14, false, 200);
		spriteListRadioGroup.cameras = [camHUD];
		spriteListRadioGroup.onClick = function() {
			trace('Selected sprite: ${spriteListRadioGroup.checkedRadio.label}');
			updateSelectedUI();
		}
		tab_group.add(spriteListRadioGroup);
		
		// Menu coordinates are local to the panel, not screen coordinates.
		var buttonX = 238;
		var buttonY = 12;
		var buttonMoveUp:PsychUIButton = new PsychUIButton(buttonX, buttonY, 'Move Up', function()
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected < 0) return;

			var selected:Int = spriteListRadioGroup.labels.length - selected - 1;
			var spr = stageSprites[selected];
			if(spr == null) return;

			var newSel:Int = Std.int(Math.min(stageSprites.length-1, selected + 1));
			stageSprites.remove(spr);
			stageSprites.insert(newSel, spr);

			updateSpriteListRadio();
		});
		buttonMoveUp.cameras = [camHUD];
		tab_group.add(buttonMoveUp);

		var buttonMoveDown:PsychUIButton = new PsychUIButton(buttonX, buttonY + 30, 'Move Down', function()
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected < 0) return;

			var selected:Int = spriteListRadioGroup.labels.length - selected - 1;
			var spr = stageSprites[selected];
			if(spr == null) return;

			var newSel:Int = Std.int(Math.max(0, selected - 1));
			stageSprites.remove(spr);
			stageSprites.insert(newSel, spr);

			updateSpriteListRadio();
		});
		buttonMoveDown.cameras = [camHUD];
		tab_group.add(buttonMoveDown);
		
		var buttonCreate:PsychUIButton = new PsychUIButton(buttonX, buttonY + 60, 'New', function() createPopup.visible = createPopup.active = true);
		buttonCreate.cameras = [camHUD];
		buttonCreate.normalStyle.bgColor = FlxColor.GREEN;
		buttonCreate.normalStyle.textColor = FlxColor.WHITE;
		tab_group.add(buttonCreate);

		var buttonDuplicate:PsychUIButton = new PsychUIButton(buttonX, buttonY + 90, 'Duplicate', function()
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected < 0) return;

			var selected:Int = spriteListRadioGroup.labels.length - selected - 1;
			var spr = stageSprites[selected];
			if(spr == null || StageData.reservedNames.contains(spr.type)) return;

			// Rebuild the deep copy through the same loader as gameplay, including Animate.
			var data:Dynamic = haxe.Json.parse(haxe.Json.stringify(spr.formatToJson()));
			data.name = findUnoccupiedName(spr.name + '_copy');
			var copy = StageData.addObjectsToState([data],null,null,null,null,true).get(data.name);
			if (copy == null) {
				showOutput('Could not duplicate layer ' + spr.name,true);
				return;
			}
			var copiedMeta = new StageEditorMetaSprite(data,copy);
			insertMeta(copiedMeta, 1);
		});
		buttonDuplicate.cameras = [camHUD];
		buttonDuplicate.normalStyle.bgColor = FlxColor.BLUE;
		buttonDuplicate.normalStyle.textColor = FlxColor.WHITE;
		tab_group.add(buttonDuplicate);
	
		var buttonDelete:PsychUIButton = new PsychUIButton(buttonX, buttonY + 120, 'Delete', function()
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected < 0) return;

			var selected:Int = spriteListRadioGroup.labels.length - selected - 1;
			var spr = stageSprites[selected];
			if(spr == null || StageData.reservedNames.contains(spr.type)) return;

			stageSprites.remove(spr);
			spr.sprite = FlxDestroyUtil.destroy(spr.sprite);
			unsavedProgress = true;

			updateSpriteListRadio();
		});
		buttonDelete.cameras = [camHUD];
		buttonDelete.normalStyle.bgColor = FlxColor.RED;
		buttonDelete.normalStyle.textColor = FlxColor.WHITE;
		tab_group.add(buttonDelete);
	}

	function showOutput(txt:String, isError:Bool = false)
	{
		outputTxt.color = isError ? FlxColor.RED : FlxColor.WHITE;
		outputTxt.text = txt;
		outputTime = 3;
		
		if(isError) FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
		else FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}

	var createPopup:FlxSpriteGroup;
	function findUnoccupiedName(prefix = 'sprite')
	{
		var num:Int = 1;
		var name:String = 'unnamed';
		while(true)
		{
			var cantUseName:Bool = false;
			
			name = prefix + num;
			for (basic in stageSprites)
			{
				if(basic.name == name)
				{
					cantUseName = true;
					break;
				}
			}
			
			if(cantUseName)
			{
				num++;
				continue;
			}
			break;
		}
		return name;
	}

	function insertMeta(meta, insertOffset:Int = 0)
	{
		var num:Int = Std.int(Math.max(0, Math.min(spriteListRadioGroup.labels.length, spriteListRadioGroup.labels.length - spriteListRadioGroup.checked - 1 + insertOffset)));
		stageSprites.insert(num, meta);
		updateSpriteListRadio();
		createPopup.visible = createPopup.active = false;
		spriteListRadioGroup.checked = spriteListRadioGroup.labels.length - num - 1;
		updateSelectedUI();
		unsavedProgress = true;
	}

	function spriteCreatePopup()
	{
		createPopup = new FlxSpriteGroup();
		createPopup.cameras = [camHUD];
		
		var bg:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		bg.alpha = 0.6;
		bg.scale.set(300, 240);
		bg.updateHitbox();
		bg.screenCenter();
		createPopup.add(bg);

		var txt:FlxText = new FlxText(0, bg.y + 10, 180, 'New Sprite', 24);
		txt.screenCenter(X);
		txt.alignment = CENTER;
		createPopup.add(txt);

		var btnY = 320;
		var btn:PsychUIButton = new PsychUIButton(0, btnY, 'No Animation', function() loadImage('sprite'));
		btn.screenCenter(X);
		createPopup.add(btn);

		btnY += 50;
		var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Animated', function() loadImage('animatedSprite'));
		btn.screenCenter(X);
		createPopup.add(btn);

		btnY += 50;
		var btn:PsychUIButton = new PsychUIButton(0, btnY, 'Solid Color', function() {
			var meta:StageEditorMetaSprite = new StageEditorMetaSprite({type: 'square', scale: [200, 200], name: findUnoccupiedName()}, new ModchartSprite());
			meta.sprite.makeGraphic(1, 1, FlxColor.WHITE);
			meta.sprite.scale.set(200, 200);
			meta.sprite.updateHitbox();
			meta.sprite.screenCenter();
			insertMeta(meta);
		});
		btn.screenCenter(X);
		createPopup.add(btn);
		add(createPopup);
		createPopup.visible = createPopup.active = false;
	}
	
	function updateSpriteListRadio()
	{
		var _sel:String = (spriteListRadioGroup.checkedRadio != null ? spriteListRadioGroup.checkedRadio.label : null);
		var nameList:Array<String> = [];
		for (spr in stageSprites)
		{
			if(spr == null) continue;

			switch(spr.type)
			{
				case 'gf':
					nameList.push('- Girlfriend -');
				case 'boyfriend':
					nameList.push('- Boyfriend -');
				case 'dad':
					nameList.push('- Opponent -');
				default:
					nameList.push((spr.imageError == null ? '' : '[missing] ') + spr.name);
			}
		}
		nameList.reverse();
		
		spriteListRadioGroup.labels = nameList;
		for (radio in spriteListRadioGroup.radios)
		{
			if(radio.label == _sel)
			{
				spriteListRadioGroup.checkedRadio = radio;
				break;
			}
		}

		final maxNum:Int = 14;
		spriteList_box.resize(330, Std.int(Math.max(220, Math.min(maxNum, spriteListRadioGroup.labels.length) * 25 + 75)));
		SereinEditorTheme.styleBox(spriteList_box);
		spriteList_box.getTab('Sprite List').text.text = 'LAYERS / OBJECTS';
	}

	function editorUI()
	{
		var tabs = ['Meta', 'Data', 'Object'];
		#if SEREIN_3D tabs.push('3D'); #end
		UI_box = new PsychUIBox(FlxG.width - 306, 224, 290, 420, tabs);
		UI_box.cameras = [camHUD];
		UI_box.scrollFactor.set();
		add(UI_box);
		UI_box.selectedName = 'Data';

		UI_stagebox = new PsychUIBox(FlxG.width - 306, 82, 290, 126, ['Stage']);
		UI_stagebox.cameras = [camHUD];
		UI_stagebox.scrollFactor.set();
		add(UI_stagebox);

		addDataTab();
		addObjectTab();
		addMetaTab();
		#if SEREIN_3D add3DTab(); #end
		addStageTab();
		for(box in [UI_box, UI_stagebox, spriteList_box]) SereinEditorTheme.styleBox(box);
		UI_box.getTab('Meta').text.text = 'Preview';
		UI_box.getTab('Data').text.text = 'Stage';
		UI_box.getTab('Object').text.text = 'Object';
		var guide = new FlxText(24, 540, 314, 'Select a layer, then edit Object. Move Up / Down changes draw order. J I K L pans the camera; arrows move the selected object.', 12);
		guide.color = SereinEditorTheme.MUTED;
		guide.cameras = [camHUD];
		add(guide);
	}

	#if SEREIN_3D
	var scene3DInput:PsychUIInputText;
	var perspectiveFloorCheckbox:PsychUICheckBox;
	var scene3DPreview:backend.serein3d.Scene3DRuntime;
	var scene3DDraft:Dynamic;
	var scene3DDraftName:String;
	var scene3DDirty:Bool = false;
	var scene3DObjects:PsychUIDropDownMenu;
	var scene3DTransform:Array<PsychUINumericStepper> = [];
	static final SCENE3D_FIELDS = ['position', 'rotation', 'scale'];

	function add3DTab():Void
	{
		var menu = UI_box.getTab('3D').menu;
		menu.add(new FlxText(12, 12, 260, 'Scene ID in stages3d/'));
		scene3DInput = new PsychUIInputText(12, 34, 250, stageJson.scene3D ?? '', 12);
		scene3DInput.onChange = function(_, value) {
			var name = value.trim();
			stageJson.scene3D = name == '' ? null : name;
			unsavedProgress = true;
		};
		menu.add(scene3DInput);
		menu.add(new PsychUIButton(12, 68, 'Preview', preview3DScene));
		menu.add(new PsychUIButton(110, 68, 'Stop Preview', stop3DPreview, 110));
		perspectiveFloorCheckbox = new PsychUICheckBox(12, 90, 'Optional 2.5D floor', 210);
		perspectiveFloorCheckbox.checked = stageJson.perspectiveFloor == true;
		perspectiveFloorCheckbox.onClick = function() {
			stageJson.perspectiveFloor = perspectiveFloorCheckbox.checked;
			unsavedProgress = true;
		};
		menu.add(perspectiveFloorCheckbox);
		menu.add(new PsychUIButton(12, 108, 'Toggle 2D fallback for selected layer', function() {
			var index = stageSprites.length - spriteListRadioGroup.checked - 1;
			var layer = spriteListRadioGroup.checked < 0 ? null : stageSprites[index];
			if (layer == null || StageData.reservedNames.contains(layer.type)) {
				showOutput('Select a 2D stage layer first.', true);
				return;
			}
			layer.hideWith3D = !layer.hideWith3D;
			unsavedProgress = true;
			showOutput(layer.name + (layer.hideWith3D ? ' is a 2D fallback.' : ' is visible in 3D.'));
		}, 260));
		menu.add(new FlxText(12, 148, 260, '3D object'));
		scene3DObjects = new PsychUIDropDownMenu(12, 166, [], (_, id) -> select3DObject(id), 225);
		for (row => label in ['Position X / Y / Z', 'Rotation X / Y / Z', 'Scale X / Y / Z']) {
			var y = 201 + row * 50;
			menu.add(new FlxText(12, y, 250, label));
			for (axis in 0...3) {
				var index = row * 3 + axis;
				var limit = [1000000, 3600, 1000][row];
				var field = new PsychUINumericStepper(12 + axis * 86, y + 18, row == 2 ? 0.1 : 1, row == 2 ? 1 : 0, -limit, limit, 2, 48);
				field.onValueChange = () -> change3DTransform(index, field.value);
				scene3DTransform.push(field);
				menu.add(field);
			}
		}
		menu.add(new PsychUIButton(12, 366, 'Save Stage', saveData, 115));
		menu.add(new PsychUIButton(142, 366, 'Save 3D JSON', save3DScene, 127));
		menu.add(scene3DObjects);
	}

	function preview3DScene():Void
	{
		var name = stageJson.scene3D ?? lastLoadedStage;
		if (scene3DDirty && name != scene3DDraftName) {
			openSubState(new Prompt('Discard unsaved 3D changes?', () -> load3DPreview(name), null, 'Discard'));
			return;
		}
		load3DPreview(name);
	}

	function load3DPreview(name:String):Void
	{
		try {
			var path = backend.serein3d.SceneDefinition.sceneAsset(name);
			var existing = name == scene3DDraftName && scene3DDraft != null;
			var scene = existing ? scene3DDraft : backend.serein3d.SceneDefinition.parse(Paths.getTextFromFile(path));
			stop3DPreview();
			var next = new backend.serein3d.Scene3DRuntime(scene, camGame);
			scene3DPreview = next;
			scene3DDraft = scene;
			scene3DDraftName = name;
			if (!existing) scene3DDirty = false;
			scene3DObjects.list = [for (object in (cast scene.objects:Array<Dynamic>)) object.id];
			scene3DObjects.selectedLabel = scene3DObjects.list[0];
			select3DObject(scene3DObjects.selectedLabel);
			next.onError = message -> showOutput(message, true);
			showOutput('Previewing ' + name);
		} catch (error:Dynamic) showOutput('3D preview: ' + Std.string(error), true);
	}

	function select3DObject(id:String):Void
	{
		var object = find3DObject(id);
		for (index => field in scene3DTransform) {
			field.active = object != null;
			if (object != null) field.value = Reflect.field(object, SCENE3D_FIELDS[Std.int(index / 3)])[index % 3];
		}
	}

	function find3DObject(id:String):Dynamic
	{
		return scene3DDraft == null ? null : Lambda.find((cast scene3DDraft.objects:Array<Dynamic>), object -> object.id == id);
	}

	function change3DTransform(index:Int, value:Float):Void
	{
		var object = find3DObject(scene3DObjects.selectedLabel);
		if (object == null) return;
		var row = Std.int(index / 3);
		var property = backend.serein3d.SceneDefinition.transformProperties[index];
		if (!Math.isFinite(value) || (row == 2 && Math.abs(value) < 1e-6)
			|| (scene3DPreview != null && !scene3DPreview.setProperty(object.id, property, value))) {
			select3DObject(object.id);
			showOutput('Invalid 3D transform.', true);
			return;
		}
		var vector:Array<Float> = Reflect.field(object, SCENE3D_FIELDS[row]);
		if (vector[index % 3] == value) return;
		vector[index % 3] = value;
		scene3DDirty = true;
	}

	function save3DScene():Void
	{
		if (scene3DDraft == null || editorPicker.busy) return;
		var path = backend.serein3d.SceneDefinition.sceneAsset(scene3DDraftName);
		var json = haxe.Json.stringify(scene3DDraft, null, '\t');
		editorPicker.saveJson(json, haxe.io.Path.withoutDirectory(path), _ -> {
			if (json == haxe.Json.stringify(scene3DDraft, null, '\t')) scene3DDirty = false;
			showOutput('3D scene saved.');
		}, () -> showOutput('Save cancelled.'), error -> showOutput('Could not save 3D scene: ' + error, true));
	}

	function stop3DPreview():Void
	{
		if (scene3DPreview != null) scene3DPreview.dispose();
		scene3DPreview = null;
	}
	#end

	var directoryDropDown:PsychUIDropDownMenu;
	var uiInputText:PsychUIInputText;
	var hideGirlfriendCheckbox:PsychUICheckBox;
	var zoomStepper:PsychUINumericStepper;
	var cameraSpeedStepper:PsychUINumericStepper;
	var camDadStepperX:PsychUINumericStepper;
	var camDadStepperY:PsychUINumericStepper;
	var camGfStepperX:PsychUINumericStepper;
	var camGfStepperY:PsychUINumericStepper;
	var camBfStepperX:PsychUINumericStepper;
	var camBfStepperY:PsychUINumericStepper;

	function cameraField(x:Float, y:Float, role:Int, axis:Int):PsychUINumericStepper
	{
		// Always resolve the current stage. The Data tab survives stage changes.
		function pair():Array<Float> return switch (role)
		{
			case CameraTarget.PLAYER: stageJson.camera_boyfriend;
			case CameraTarget.GIRLFRIEND: stageJson.camera_girlfriend;
			default: stageJson.camera_opponent;
		};
		var field = new PsychUINumericStepper(x, y, 1, pair()[axis], -10000, 10000, 4, 76);
		field.onValueChange = function() {
			var offsets = pair();
			if (offsets[axis] == field.value) return;
			offsets[axis] = field.value;
			unsavedProgress = true;
			_updateCamera();
		};
		return field;
	}

	function addDataTab()
	{
		var tab_group = UI_box.getTab('Data').menu;

		var objX = 10;
		var objY = 20;
		tab_group.add(new FlxText(objX, objY - 18, 150, 'Compiled Assets:'));

		var folderList:Array<String> = [''];
		#if sys
		for (folder in Paths.readDirectory('assets/'))
			if(FileSystem.isDirectory('assets/$folder') && folder != 'shared' && !Mods.ignoreModFolders.contains(folder))
				folderList.push(folder);
		#end

		var saveButton:PsychUIButton = new PsychUIButton(UI_box.width - 90, UI_box.height - 50, 'Save', function() {
			saveData();
		});
		tab_group.add(saveButton);

		directoryDropDown = new PsychUIDropDownMenu(objX, objY, folderList, function(sel:Int, selected:String) {
			function changeDirectory() {
				stageJson.directory = selected;
				saveObjectsToJson();
				FlxTransitionableState.skipNextTransIn = FlxTransitionableState.skipNextTransOut = true;
				MusicBeatState.switchState(new StageEditorState(lastLoadedStage, stageJson));
			}
			#if SEREIN_3D
			if (scene3DDirty) {
				openSubState(new Prompt('Discard unsaved 3D changes?', changeDirectory, () -> {directoryDropDown.selectedLabel = stageJson.directory;}, 'Discard'));
				return;
			}
			#end
			changeDirectory();
		});
		directoryDropDown.selectedLabel = stageJson.directory;

		objY += 50;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'UI Style:'));
		uiInputText = new PsychUIInputText(objX, objY, 100, stageJson.stageUI != null ? stageJson.stageUI : '', 8);
		uiInputText.onChange = function(old:String, cur:String) {
			if (stageJson.stageUI != cur) unsavedProgress = true;
			stageJson.stageUI = cur;
		};

		objY += 30;
		hideGirlfriendCheckbox = new PsychUICheckBox(objX, objY, 'Hide Girlfriend?', 100);
		hideGirlfriendCheckbox.onClick = function()
		{
			unsavedProgress = true;
			stageJson.hide_girlfriend = hideGirlfriendCheckbox.checked;
			gf.visible = !hideGirlfriendCheckbox.checked && !dad.curCharacter.startsWith('gf');
			if(focusRadioGroup.checked > -1)
			{
				var point = focusOnTarget(focusRadioGroup.labels[focusRadioGroup.checked]);
				camFollow.setPosition(point.x, point.y);
				point.put();
			}
		};
		hideGirlfriendCheckbox.checked = stageJson.hide_girlfriend;

		objY += 50;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Camera Offsets:'));

		objY += 20;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Opponent:'));

		camDadStepperX = cameraField(objX, objY, CameraTarget.OPPONENT, 0);
		camDadStepperY = cameraField(objX + 122, objY, CameraTarget.OPPONENT, 1);

		objY += 40;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Girlfriend:'));
		camGfStepperX = cameraField(objX, objY, CameraTarget.GIRLFRIEND, 0);
		camGfStepperY = cameraField(objX + 122, objY, CameraTarget.GIRLFRIEND, 1);

		objY += 40;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Boyfriend:'));
		camBfStepperX = cameraField(objX, objY, CameraTarget.PLAYER, 0);
		camBfStepperY = cameraField(objX + 122, objY, CameraTarget.PLAYER, 1);

		objY += 50;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Camera Data:'));
		objY += 20;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Zoom:'));
		zoomStepper = new PsychUINumericStepper(objX, objY, 0.05, stageJson.defaultZoom, minZoom, maxZoom, 2);
		zoomStepper.onValueChange = function() {
			unsavedProgress = true;
			stageJson.defaultZoom = zoomStepper.value;
			FlxG.camera.zoom = stageJson.defaultZoom;
		};

		tab_group.add(new FlxText(objX + 122, objY - 18, 100, 'Speed:'));
		cameraSpeedStepper = new PsychUINumericStepper(objX + 122, objY, 0.1, stageJson.camera_speed != null ? stageJson.camera_speed : 1, 0, 10, 2);
		cameraSpeedStepper.onValueChange = function() {
			unsavedProgress = true;
			stageJson.camera_speed = cameraSpeedStepper.value;
			FlxG.camera.followLerp = 0.04 * stageJson.camera_speed;
		};
		FlxG.camera.followLerp = 0.04 * cameraSpeedStepper.value;

		tab_group.add(hideGirlfriendCheckbox);
		tab_group.add(camDadStepperX);
		tab_group.add(camDadStepperY);
		tab_group.add(camGfStepperX);
		tab_group.add(camGfStepperY);
		tab_group.add(camBfStepperX);
		tab_group.add(camBfStepperY);
		tab_group.add(zoomStepper);
		tab_group.add(cameraSpeedStepper);
		
		tab_group.add(uiInputText);
		tab_group.add(directoryDropDown);
	}
	
	function _updateCamera()
	{
		if(focusRadioGroup.checked > -1)
		{
			var point = focusOnTarget(focusRadioGroup.labels[focusRadioGroup.checked]);
			camFollow.setPosition(point.x, point.y);
			point.put();
		}
	}

	var colorInputText:PsychUIInputText;
	var nameInputText:PsychUIInputText;
	var imgTxt:FlxText;

	var scaleStepperX:PsychUINumericStepper;
	var scaleStepperY:PsychUINumericStepper;
	var scrollStepperX:PsychUINumericStepper;
	var scrollStepperY:PsychUINumericStepper;
	var angleStepper:PsychUINumericStepper;
	var alphaStepper:PsychUINumericStepper;

	var antialiasingCheckbox:PsychUICheckBox;
	var flipXCheckBox:PsychUICheckBox;
	var flipYCheckBox:PsychUICheckBox;
	var lowQualityCheckbox:PsychUICheckBox;
	var highQualityCheckbox:PsychUICheckBox;

	function getSelected(blockReserved:Bool = true)
	{
		var selected:Int = spriteListRadioGroup.checked;
		if(selected >= 0)
		{
			var spr = stageSprites[spriteListRadioGroup.labels.length - selected - 1];
			if(spr != null && (!blockReserved || !StageData.reservedNames.contains(spr.type)))
				return spr;
		}
		return null;
	}

	function addObjectTab()
	{
		var tab_group = UI_box.getTab('Object').menu;

		var objX = 10;
		var objY = 30;
		tab_group.add(new FlxText(objX, objY - 18, 150, 'Name (for Lua/HScript):'));
		nameInputText = new PsychUIInputText(objX, objY, 120, '', 8);
		nameInputText.customFilterPattern = ~/[^a-zA-Z0-9_\-]*/g;
		nameInputText.onChange = function(old:String, cur:String) {
			// change name
			var selected = getSelected();
			if(selected != null)
			{
				var changedName:String = nameInputText.text;
				if(changedName.length < 1)
				{
					showOutput('Sprite name cannot be empty!', true);
					return;
				}
				
				if(StageData.reservedNames.contains(changedName))
				{
					showOutput('To avoid conflicts, this name cannot be used!', true);
					return;
				}

				for (basic in stageSprites)
				{
					if (selected != basic && basic.name == changedName)
					{
						showOutput('Name "$changedName" is already in use!', true);
						return;
					}
				}

				selected.name = changedName;
				spriteListRadioGroup.checkedRadio.label = selected.name;
				outputTime = 0;
				outputTxt.alpha = 0;
			}
		};
		tab_group.add(nameInputText);

		objY += 35;
		imgTxt = new FlxText(objX, objY - 15, 200, 'Image: ', 8);
		var imgButton:PsychUIButton = new PsychUIButton(objX, objY, 'Change Image', function() {
			trace('attempt to load image');
			loadImage();
		});
		tab_group.add(imgButton);
		tab_group.add(imgTxt);
		
		var animationsButton:PsychUIButton = new PsychUIButton(objX + 90, objY, 'Animations', function() {
			var selected = getSelected();
			if(selected == null)
				return;

			if(selected.type != 'animatedSprite')
			{
				showOutput('Only Animated Sprites can hold Animation data.', true);
				return;
			}

			destroySubStates = persistentUpdate = persistentDraw = false;
			animationEditor.target = selected;
			unsavedProgress = true;
			removeTouchPad();
			openSubState(animationEditor);
		});
		tab_group.add(animationsButton);
		
		objY += 45;
		tab_group.add(new FlxText(objX, objY - 18, 80, 'Color:'));
		colorInputText = new PsychUIInputText(objX, objY, 80, 'FFFFFF', 8);
		colorInputText.filterMode = ONLY_ALPHANUMERIC;
		colorInputText.onChange = function(old:String, cur:String) {
			// change color
			var selected = getSelected();
			if(selected != null)
				selected.color = colorInputText.text;
		};
		tab_group.add(colorInputText);

		function updateScale()
		{
			// scale
			var selected = getSelected();
			if(selected != null)
				selected.setScale(scaleStepperX.value, scaleStepperY.value);
		}
		
		objY += 45;
		tab_group.add(new FlxText(objX, objY - 18, 100, 'Scale (X/Y):'));
		scaleStepperX = new PsychUINumericStepper(objX, objY, 0.05, 1, 0.05, 10, 2);
		scaleStepperY = new PsychUINumericStepper(objX + 70, objY, 0.05, 1, 0.05, 10, 2);
		scaleStepperX.onValueChange = scaleStepperY.onValueChange = updateScale;
		tab_group.add(scaleStepperX);
		tab_group.add(scaleStepperY);

		function updateScroll()
		{
			// scroll factor
			var selected = getSelected();
			if(selected != null)
				selected.setScrollFactor(scrollStepperX.value, scrollStepperY.value);
		}

		objY += 40;
		tab_group.add(new FlxText(objX, objY - 18, 150, 'Scroll Factor (X/Y):'));
		scrollStepperX = new PsychUINumericStepper(objX, objY, 0.05, 1, 0, 10, 2);
		scrollStepperY = new PsychUINumericStepper(objX + 70, objY, 0.05, 1, 0, 10, 2);
		scrollStepperX.onValueChange = scrollStepperY.onValueChange = updateScroll;
		tab_group.add(scrollStepperX);
		tab_group.add(scrollStepperY);
		
		objY += 40;
		tab_group.add(new FlxText(objX, objY - 18, 80, 'Opacity:'));
		alphaStepper = new PsychUINumericStepper(objX, objY, 0.1, 1, 0, 1, 2, true);
		alphaStepper.onValueChange = function() {
			// alpha/opacity
			var selected = getSelected();
			if(selected != null)
				selected.alpha = alphaStepper.value;
		};
		tab_group.add(alphaStepper);

		antialiasingCheckbox = new PsychUICheckBox(objX + 90, objY, 'Anti-Aliasing', 80);
		antialiasingCheckbox.onClick = function()
		{
			// antialiasing
			var selected = getSelected();
			if(selected != null)
			{
				if(selected.type != 'square')
					selected.antialiasing = antialiasingCheckbox.checked;
				else
				{
					antialiasingCheckbox.checked = false;
					selected.antialiasing = false;
				}
			}
		};
		tab_group.add(antialiasingCheckbox);

		objY += 40;
		tab_group.add(new FlxText(objX, objY - 18, 80, 'Angle:'));
		angleStepper = new PsychUINumericStepper(objX, objY, 10, 0, 0, 360, 0);
		angleStepper.onValueChange = function() {
			// alpha/opacity
			var selected = getSelected();
			if(selected != null)
				selected.angle = angleStepper.value;
		};
		tab_group.add(angleStepper);

		function updateFlip()
		{
			//flip X and flip Y
			var selected = getSelected();
			if(selected != null)
			{
				if(selected.type != 'square')
				{
					selected.flipX = flipXCheckBox.checked;
					selected.flipY = flipYCheckBox.checked;
				}
				else
				{
					flipXCheckBox.checked = flipYCheckBox.checked = false;
					selected.flipX = selected.flipY = false;
				}
			}
		}

		objY += 25;
		flipXCheckBox = new PsychUICheckBox(objX, objY, 'Flip X', 60);
		flipXCheckBox.onClick = updateFlip;
		flipYCheckBox = new PsychUICheckBox(objX + 90, objY, 'Flip Y', 60);
		flipYCheckBox.onClick = updateFlip;
		tab_group.add(flipXCheckBox);
		tab_group.add(flipYCheckBox);

		objY += 45;
		function recalcFilter()
		{
			// low and/or high quality
			var selected = getSelected();
			if(selected != null)
			{
				var filt = 0;
				if(lowQualityCheckbox.checked) filt |= LOW_QUALITY;
				if(highQualityCheckbox.checked) filt |= HIGH_QUALITY;
				selected.filters = filt;
			}
		};
		tab_group.add(new FlxText(objX + 60, objY - 18, 100, 'Visible in:'));
		lowQualityCheckbox = new PsychUICheckBox(objX, objY, 'Low Quality', 70);
		highQualityCheckbox = new PsychUICheckBox(objX + 90, objY, 'High Quality', 70);
		lowQualityCheckbox.onClick = recalcFilter;
		highQualityCheckbox.onClick = recalcFilter;
		tab_group.add(lowQualityCheckbox);
		tab_group.add(highQualityCheckbox);
	}

	var oppDropdown:PsychUIDropDownMenu;
	var gfDropdown:PsychUIDropDownMenu;
	var plDropdown:PsychUIDropDownMenu;
	function addMetaTab()
	{
		var tab_group = UI_box.getTab('Meta').menu;

		var characterList = Mods.mergeAllTextsNamed('data/characterList.txt');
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
		if(characterList.length < 1) characterList.push(''); //Prevents crash
		
		var objX = 10;
		var objY = 20;

		var openPreloadButton:PsychUIButton = new PsychUIButton(objX, objY, 'Preload List', function() {
			var lockedList:Array<String> = [];
			var currentMap:Map<String, LoadFilters> = [];
			for (spr in stageSprites)
			{
				if(spr == null || StageData.reservedNames.contains(spr.type)) continue;

				switch(spr.type)
				{
					case 'sprite', 'animatedSprite':
						if(spr.image != null && spr.image.length > 0 && !lockedList.contains(spr.image))
							lockedList.push(spr.image);
				}
			}

			if(stageJson.preload != null)
			{
				for (field in Reflect.fields(stageJson.preload))
				{
					if(!currentMap.exists(field) && !lockedList.contains(field))
						currentMap.set(field, Reflect.field(stageJson.preload, field));
				}
			}

			destroySubStates = true;
			openSubState(new PreloadListSubState(function(newSave:Map<String, LoadFilters>)
			{
				var len:Int = 0;
				for (name in newSave.keys())
					len++;

				stageJson.preload = {};
				for (key => value in newSave)
				{
					Reflect.setField(stageJson.preload, key, value);
				}
				unsavedProgress = true;
				showOutput('Saved new Preload List with $len files/folders!');
			}, lockedList, currentMap));
		});

		function setMetaData(data:String, char:String)
		{
			if(stageJson._editorMeta == null) stageJson._editorMeta = {dad: 'dad', gf: 'gf', boyfriend: 'bf'};
			unsavedProgress = true;
			Reflect.setField(stageJson._editorMeta, data, char);
		}

		objY += 60;
		oppDropdown = new PsychUIDropDownMenu(objX, objY, characterList, function(sel:Int, selected:String)
		{
			if(selected == null || selected.length < 1) return;
			dad.changeCharacter(selected);
			setMetaData('dad', selected);
			repositionDad();
			_updateCamera();
		});
		oppDropdown.selectedLabel = dad.curCharacter;

		objY += 60;
		gfDropdown = new PsychUIDropDownMenu(objX, objY, characterList, function(sel:Int, selected:String)
		{
			if(selected == null || selected.length < 1) return;
			gf.changeCharacter(selected);
			setMetaData('gf', selected);
			repositionGirlfriend();
			_updateCamera();
		});
		gfDropdown.selectedLabel = gf.curCharacter;

		objY += 60;
		plDropdown = new PsychUIDropDownMenu(objX, objY, characterList, function(sel:Int, selected:String)
		{
			if(selected == null || selected.length < 1) return;
			boyfriend.changeCharacter(selected);
			setMetaData('boyfriend', selected);
			repositionBoyfriend();
			_updateCamera();
		});
		plDropdown.selectedLabel = boyfriend.curCharacter;

		tab_group.add(openPreloadButton);
		tab_group.add(new FlxText(plDropdown.x, plDropdown.y - 18, 100, 'Player:'));
		tab_group.add(plDropdown);
		tab_group.add(new FlxText(gfDropdown.x, gfDropdown.y - 18, 100, 'Girlfriend:'));
		tab_group.add(gfDropdown);
		tab_group.add(new FlxText(oppDropdown.x, oppDropdown.y - 18, 100, 'Opponent:'));
		tab_group.add(oppDropdown);
	}

	var stageDropDown:PsychUIDropDownMenu;
	function addStageTab()
	{
		var tab_group = UI_stagebox.getTab('Stage').menu;
		var reloadStage:PsychUIButton = new PsychUIButton(140, 10, 'Reload', function()
		{
			#if DISCORD_ALLOWED
			DiscordClient.changePresence('Stage Editor', 'Stage: ' + lastLoadedStage);
			#end

			stageJson = backend.NativeSong.editorStage(lastLoadedStage);
			updateSpriteList();
			updateStageDataUI();
			reloadCharacters();
			reloadStageDropDown();
		});

		var dummyStage:PsychUIButton = new PsychUIButton(140, 40, 'Load Template', function()
		{
			#if DISCORD_ALLOWED
			DiscordClient.changePresence('Stage Editor', 'New Stage');
			#end

			stageJson = StageData.dummy();
			updateSpriteList();
			updateStageDataUI();
			reloadCharacters();
		});
		dummyStage.normalStyle.bgColor = FlxColor.RED;
		dummyStage.normalStyle.textColor = FlxColor.WHITE;

		stageDropDown = new PsychUIDropDownMenu(10, 30, [''], function(sel:Int, selected:String)
		{
			var characterPath:String = 'stages/$selected.json';
			var path:String = backend.NativeSong.editorJSON('stages',selected) ?? Paths.getPath(characterPath, TEXT, null, true);
			#if MODS_ALLOWED
			if (FileSystem.exists(path))
			#else
			if (Assets.exists(path))
			#end
			{
				stageJson = backend.NativeSong.editorStage(selected);
				lastLoadedStage = selected;
				#if DISCORD_ALLOWED
				DiscordClient.changePresence('Stage Editor', 'Stage: ' + lastLoadedStage);
				#end
				updateSpriteList();
				updateStageDataUI();
				reloadCharacters();
				reloadStageDropDown();
			}
			else
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				reloadStageDropDown();
			}
		});
		reloadStageDropDown();

		tab_group.add(new FlxText(stageDropDown.x, stageDropDown.y - 18, 60, 'Stage:'));
		tab_group.add(reloadStage);
		tab_group.add(dummyStage);
		tab_group.add(stageDropDown);
	}
	
	function updateStageDataUI()
	{
		#if SEREIN_3D
		stop3DPreview();
		if (scene3DInput != null) scene3DInput.text = stageJson.scene3D ?? '';
		if (perspectiveFloorCheckbox != null) perspectiveFloorCheckbox.checked = stageJson.perspectiveFloor == true;
		#end
		//input texts
		uiInputText.text = (stageJson.stageUI != null ? stageJson.stageUI : '');
		//checkboxes
		hideGirlfriendCheckbox.checked = (stageJson.hide_girlfriend);
		gf.visible = !hideGirlfriendCheckbox.checked && !dad.curCharacter.startsWith('gf');
		//steppers
		zoomStepper.value = FlxG.camera.zoom = stageJson.defaultZoom;
		
		if(stageJson.camera_speed != null) cameraSpeedStepper.value = stageJson.camera_speed;
		else cameraSpeedStepper.value = 1;
		FlxG.camera.followLerp = 0.04 * cameraSpeedStepper.value;

		if(stageJson.camera_opponent != null && stageJson.camera_opponent.length > 1)
		{
			camDadStepperX.value = stageJson.camera_opponent[0];
			camDadStepperY.value = stageJson.camera_opponent[1];
		}
		else camDadStepperX.value = camDadStepperY.value = 0;

		if(stageJson.camera_girlfriend != null && stageJson.camera_girlfriend.length > 1)
		{
			camGfStepperX.value = stageJson.camera_girlfriend[0];
			camGfStepperY.value = stageJson.camera_girlfriend[1];
		}
		else camGfStepperX.value = camGfStepperY.value = 0;

		if(stageJson.camera_boyfriend != null && stageJson.camera_boyfriend.length > 1)
		{
			camBfStepperX.value = stageJson.camera_boyfriend[0];
			camBfStepperY.value = stageJson.camera_boyfriend[1];
		}
		else camBfStepperX.value = camBfStepperY.value = 0;

		if(focusRadioGroup.checked > -1)
		{
			var point = focusOnTarget(focusRadioGroup.labels[focusRadioGroup.checked]);
			camFollow.setPosition(point.x, point.y);
			point.put();
		}
		loadJsonAssetDirectory();
	}

	function updateSelectedUI()
	{
		posTxt.visible = false;
		var selected = getSelected(false);
		if(selected == null) return;

		var displayX = selected.x;
		var displayY = selected.y;
		if (Std.isOfType(selected.sprite, Character))
		{
			var char:Character = cast selected.sprite;
			displayX -= char.positionArray[0];
			displayY -= char.positionArray[1];
		}

		posTxt.text = 'X: ' + FlxMath.roundDecimal(displayX, 4) + '\nY: ' + FlxMath.roundDecimal(displayY, 4);
		posTxt.visible = true;

		var selected = getSelected();
		if(selected == null) return;

		// Texts/Input Texts
		colorInputText.text = selected.color;
		nameInputText.text = selected.name;
		imgTxt.text = 'Image: ' + selected.image;

		// Steppers
		if (selected.type != 'square')
		{
			scaleStepperX.decimals = scaleStepperY.decimals = 2;
			scaleStepperX.max = scaleStepperY.max = 10;
			scaleStepperX.min = scaleStepperY.min = 0.05;
			scaleStepperX.step = scaleStepperY.step = 0.05;
		}
		else
		{
			scaleStepperX.decimals = scaleStepperY.decimals = 0;
			scaleStepperX.max = scaleStepperY.max = 10000;
			scaleStepperX.min = scaleStepperY.min = 50;
			scaleStepperX.step = scaleStepperY.step = 50;
		}
		scaleStepperX.value = selected.scale[0];
		scaleStepperY.value = selected.scale[1];
		scrollStepperX.value = selected.scroll[0];
		scrollStepperY.value = selected.scroll[1];
		angleStepper.value = selected.angle;
		alphaStepper.value = selected.alpha;

		// Checkboxes
		antialiasingCheckbox.checked = selected.antialiasing;
		flipXCheckBox.checked = selected.flipX;
		flipYCheckBox.checked = selected.flipY;
		lowQualityCheckbox.checked = (selected.filters & LOW_QUALITY) == LOW_QUALITY;
		highQualityCheckbox.checked = (selected.filters & HIGH_QUALITY) == HIGH_QUALITY;
	}

	function reloadCharacters()
	{
		if(stageJson._editorMeta != null)
		{
			gf.changeCharacter(stageJson._editorMeta.gf);
			dad.changeCharacter(stageJson._editorMeta.dad);
			boyfriend.changeCharacter(stageJson._editorMeta.boyfriend);
		}
		repositionGirlfriend();
		repositionDad();
		repositionBoyfriend();

		focusRadioGroup.checked = -1;
		FlxG.camera.target = null;
		var point = focusOnTarget('boyfriend');
		FlxG.camera.scroll.set(point.x - FlxG.width/2, point.y - FlxG.height/2);
		point.put();
		FlxG.camera.zoom = stageJson.defaultZoom;
		oppDropdown.selectedLabel = dad.curCharacter;
		gfDropdown.selectedLabel = gf.curCharacter;
		plDropdown.selectedLabel = boyfriend.curCharacter;
	}
	
	function reloadStageDropDown()
	{
		var stageList:Array<String> = [];
		var foldersToCheck:Array<String> = Mods.directoriesWithFile(Paths.getSharedPath(), 'stages/');
		for (folder in foldersToCheck)
			for (file in Paths.readDirectory(folder))
				if(file.toLowerCase().endsWith('.json'))
				{
					var stageToCheck:String = file.substr(0, file.length - '.json'.length);
					if(!stageList.contains(stageToCheck))
						stageList.push(stageToCheck);
				}

		backend.NativeSong.addEditorIds('stages',stageList);
		if(stageList.length < 1) stageList.push('');
		stageDropDown.list = stageList;
		stageDropDown.selectedLabel = lastLoadedStage;
		directoryDropDown.selectedLabel = stageJson.directory;
	}

	function checkUIOnObject()
	{
		if(UI_box.selectedName == 'Object')
		{
			var selected:Int = spriteListRadioGroup.checked;
			if(selected >= 0)
			{
				var spr = stageSprites[spriteListRadioGroup.labels.length - selected - 1];
				if(spr != null && StageData.reservedNames.contains(spr.type))
					UI_box.selectedName = 'Data';
			}
			else UI_box.selectedName = 'Data';
		}
	}

	public function UIEvent(id:String, sender:Dynamic)
	{
		switch(id)
		{
			case PsychUIRadioGroup.CLICK_EVENT, PsychUIBox.CLICK_EVENT:
				if(sender == spriteListRadioGroup || sender == UI_box)
					checkUIOnObject();
				
			case PsychUICheckBox.CLICK_EVENT:
				unsavedProgress = true;

			case PsychUIInputText.CHANGE_EVENT, PsychUINumericStepper.CHANGE_EVENT:
				unsavedProgress = true;
		}
	}

	override function closeSubState()
	{
		super.closeSubState();
		controls.isInSubstate = false;
		removeTouchPad();
		addTouchPad('LEFT_FULL', 'CHARACTER_EDITOR');
		addTouchPadCamera();
		persistentUpdate = true;
	}

	var outputTime:Float = 0;
	override function update(elapsed:Float)
	{
		if (subState != null) { super.update(elapsed); return; }
		if (workspace != null && workspace.handle(this, saveData, unsavedProgress)) { super.update(elapsed); return; }

		if(createPopup.visible && (FlxG.mouse.justPressedRight || (FlxG.mouse.justPressed && !FlxG.mouse.overlaps(createPopup, camHUD))))
			createPopup.visible = createPopup.active = false;

		for (basic in stageSprites)
			basic.update(curFilters, elapsed);

		super.update(elapsed);
		if(editorPicker != null && editorPicker.busy) return;
		
		outputTime = Math.max(0, outputTime - elapsed);
		outputTxt.alpha = outputTime;

		if(PsychUIInputText.focusOn != null) return;

		if (FlxG.keys.justPressed.F1 || touchPad.buttonF.justPressed || (helpBg.visible && (FlxG.keys.justPressed.ESCAPE || workspace.takeBack())))
		{
			toggleDetailedHelp();
			return;
		}
		if (helpBg.visible) return;

		if(workspace.takeBack() || FlxG.keys.justPressed.ESCAPE || touchPad.buttonB.justPressed)
		{
			if(!unsavedProgress #if SEREIN_3D && !scene3DDirty #end)
			{
				MusicBeatState.switchState(new states.editors.MasterEditorMenu());
				FlxG.sound.playMusic(Paths.music('freakyMenu'));
			}
			else openSubState(new ExitConfirmationPrompt());
			return;
		}

		if(FlxG.keys.justPressed.W || touchPad.buttonV.justPressed)
		{
			spriteListRadioGroup.checked = FlxMath.wrap(spriteListRadioGroup.checked - 1, 0, spriteListRadioGroup.labels.length-1);
			trace(spriteListRadioGroup.checked);
			checkUIOnObject();
			updateSelectedUI();
		}
		else if(FlxG.keys.justPressed.S || touchPad.buttonD.justPressed)
		{
			spriteListRadioGroup.checked = FlxMath.wrap(spriteListRadioGroup.checked + 1, 0, spriteListRadioGroup.labels.length-1);
			trace(spriteListRadioGroup.checked);
			checkUIOnObject();
			updateSelectedUI();
		}



		if(#if FLX_DEBUG FlxG.keys.justPressed.F3 #else FlxG.keys.justPressed.F2 #end || (touchPad.buttonS.justPressed && !touchPad.buttonF.justPressed))
		{
			UI_box.visible = !UI_box.visible;
			UI_box.active = !UI_box.active;

			if (controls.mobileC)
			{
				touchPad.forEachAlive(function(button:TouchButton)
				{
					if(button.tag != 'S')
						button.visible = !button.visible;
				});
			}

			var objs = [UI_stagebox, spriteListRadioGroup, spriteList_box];
			for (obj in objs)
			{
				obj.visible = UI_box.visible;
				if(!(obj is FlxText)) obj.active = UI_box.active;
			}
			spriteListRadioGroup.updateRadioItems();
		}
		
		if(FlxG.keys.justPressed.F12 || (touchPad.buttonS.justPressed && !touchPad.buttonG.justPressed))
			showSelectionQuad = !showSelectionQuad;
		
		var shiftMult:Float = 1;
		var ctrlMult:Float = 1;
		if(FlxG.keys.pressed.SHIFT || touchPad.buttonC.pressed) shiftMult = 4;
		if(FlxG.keys.pressed.CONTROL) ctrlMult = 0.25;

		// CAMERA CONTROLS
		var camX:Float = 0;
		var camY:Float = 0;
		var camMove:Float = elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.J || (touchPad.buttonLeft.pressed && touchPad.buttonG.pressed)) camX -= camMove;
		if (FlxG.keys.pressed.K || (touchPad.buttonDown.pressed && touchPad.buttonG.pressed)) camY += camMove;
		if (FlxG.keys.pressed.L || (touchPad.buttonRight.pressed && touchPad.buttonG.pressed)) camX += camMove;
		if (FlxG.keys.pressed.I || (touchPad.buttonUp.pressed && touchPad.buttonG.pressed)) camY -= camMove;

		if(camX != 0 || camY != 0)
		{
			FlxG.camera.scroll.x += camX;
			FlxG.camera.scroll.y += camY;
			if(FlxG.camera.target != null) FlxG.camera.target = null;
			if(focusRadioGroup.checked > -1) focusRadioGroup.checked = -1;
		}

		var lastZoom = FlxG.camera.zoom;
		if((FlxG.keys.justPressed.R || touchPad.buttonZ.justPressed) && !FlxG.keys.pressed.CONTROL)
			FlxG.camera.zoom = stageJson.defaultZoom;
		else if ((FlxG.keys.pressed.E || touchPad.buttonX.pressed) && FlxG.camera.zoom < maxZoom)
			FlxG.camera.zoom = Math.min(maxZoom, FlxG.camera.zoom + elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);
		else if ((FlxG.keys.pressed.Q || touchPad.buttonY.pressed) && FlxG.camera.zoom > minZoom)
			FlxG.camera.zoom = Math.max(minZoom, FlxG.camera.zoom - elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);
		
		// SPRITE X/Y
		var shiftMult:Float = 1;
		var ctrlMult:Float = 1;
		if(FlxG.keys.pressed.SHIFT || touchPad.buttonC.pressed) shiftMult = 4;
		if(FlxG.keys.pressed.CONTROL) ctrlMult = 0.2;

		var moveX:Float = 0;
		var moveY:Float = 0;
		if (!touchPad.buttonG.pressed) {
		if (FlxG.keys.justPressed.LEFT || touchPad.buttonLeft.justPressed) moveX -= 5 * shiftMult * ctrlMult;
		if (FlxG.keys.justPressed.RIGHT || touchPad.buttonRight.justPressed) moveX += 5 * shiftMult * ctrlMult;
		if (FlxG.keys.justPressed.UP || touchPad.buttonUp.justPressed) moveY -= 5 * shiftMult * ctrlMult;
		if (FlxG.keys.justPressed.DOWN || touchPad.buttonDown.justPressed) moveY += 5 * shiftMult * ctrlMult;
		}

		if(FlxG.mouse.pressedRight && !editorPointerBlocked() && (FlxG.mouse.deltaScreenX != 0 || FlxG.mouse.deltaScreenY != 0))
		{
			moveX += FlxG.mouse.deltaScreenX * ctrlMult / FlxG.camera.zoom;
			moveY += FlxG.mouse.deltaScreenY * ctrlMult / FlxG.camera.zoom;
		}

		if(moveX != 0 || moveY != 0)
		{
			unsavedProgress = true;
			var selected:Int = spriteListRadioGroup.checked;
			if(selected < 0) return;

			var spr = stageSprites[spriteListRadioGroup.labels.length - selected - 1];
			if(spr != null)
			{
				unsavedProgress = true;
				spr.x += moveX;
				spr.y += moveY;
				var displayX = spr.x;
				var displayY = spr.y;
				if (Std.isOfType(spr.sprite, Character))
				{
					var actor:Character = cast spr.sprite;
					var anchor = switch (spr.type)
					{
						case 'boyfriend': stageJson.boyfriend;
						case 'gf': stageJson.girlfriend;
						default: dad.curCharacter.startsWith('gf') ? stageJson.girlfriend : stageJson.opponent;
					};
					if (moveX != 0) anchor[0] = spr.x - actor.positionArray[0];
					if (moveY != 0) anchor[1] = spr.y - actor.positionArray[1];
					displayX = anchor[0];
					displayY = anchor[1];
					if (dad.curCharacter.startsWith('gf') && spr.type != 'boyfriend')
					{
						repositionGirlfriend();
						repositionDad();
					}
					_updateCamera();
				}
				posTxt.text = 'X: ' + FlxMath.roundDecimal(displayX, 4) + '\nY: ' + FlxMath.roundDecimal(displayY, 4);
			}
		}
	}

	function editorPointerBlocked():Bool
	{
		if(workspace != null && workspace.containsScreenPoint(FlxG.mouse.screenX, FlxG.mouse.screenY)) return true;
		if(helpBg != null && helpBg.visible) return true;
		if(createPopup != null && createPopup.visible && FlxG.mouse.overlaps(createPopup, camHUD)) return true;
		for(box in [UI_box, UI_stagebox, spriteList_box])
			if(box != null && box.visible && FlxG.mouse.overlaps(box.bg, camHUD)) return true;
		return PsychUIInputText.focusOn != null;
	}

	var curFilters:LoadFilters = (LOW_QUALITY)|(HIGH_QUALITY);
	override function draw()
	{
		#if SEREIN_3D
		if (scene3DPreview != null) scene3DPreview.render();
		#end
		if(persistentDraw || subState == null)
		{

			for (basic in stageSprites)
				if(basic.visible #if SEREIN_3D && !(basic.hideWith3D && scene3DPreview != null && scene3DPreview.ready) #end)
					basic.draw(curFilters);
	
			if(showSelectionQuad && spriteListRadioGroup.checkedRadio != null)
			{
				var spr = stageSprites[spriteListRadioGroup.labels.length - spriteListRadioGroup.checked - 1];
				if(spr != null) drawDebugOnCamera(spr.sprite);
			}
		}

		super.draw();
	}

	function focusOnTarget(target:String):FlxPoint
	{
		return switch (target)
		{
			case 'boyfriend': CameraTarget.point(boyfriend, CameraTarget.PLAYER, stageJson.camera_boyfriend);
			case 'gf' if (gf.visible): CameraTarget.point(gf, CameraTarget.GIRLFRIEND, stageJson.camera_girlfriend);
			default: CameraTarget.point(dad, CameraTarget.OPPONENT, stageJson.camera_opponent);
		};
	}

	function repositionGirlfriend()
	{
		gf.setPosition(stageJson.girlfriend[0], stageJson.girlfriend[1]);
		gf.x += gf.positionArray[0];
		gf.y += gf.positionArray[1];
	}
	function repositionDad()
	{
		var useGirlfriend = dad.curCharacter.startsWith('gf');
		var anchor = useGirlfriend ? stageJson.girlfriend : stageJson.opponent;
		gf.visible = !stageJson.hide_girlfriend && !useGirlfriend;
		dad.scrollFactor.set(useGirlfriend ? 0.95 : 1, useGirlfriend ? 0.95 : 1);
		dad.setPosition(anchor[0], anchor[1]);
		dad.x += dad.positionArray[0];
		dad.y += dad.positionArray[1];
	}
	function repositionBoyfriend()
	{
		boyfriend.setPosition(stageJson.boyfriend[0], stageJson.boyfriend[1]);
		boyfriend.x += boyfriend.positionArray[0];
		boyfriend.y += boyfriend.positionArray[1];
	}
	
	public function drawDebugOnCamera(spr:FlxSprite):Void
	{
		if (spr == null || !spr.isOnScreen(FlxG.camera))
			return;

		@:privateAccess
		var lineSize:Int = Std.int(Math.max(2, Math.floor(3 / FlxG.camera.zoom)));

		var sprX:Float = spr.x - spr.offset.x;
		var sprY:Float = spr.y - spr.offset.y;
		var sprWidth:Int = Std.int(spr.frameWidth * spr.scale.x);
		var sprHeight:Int = Std.int(spr.frameHeight * spr.scale.y);
		for (num => sel in selectionSprites.members)
		{
			sel.x = sprX;
			sel.y = sprY;
			switch(num)
			{
				case 0: //Top
					sel.setGraphicSize(sprWidth, lineSize);
				case 1: //Bottom
					sel.setGraphicSize(sprWidth, lineSize);
					sel.y += sprHeight - lineSize;
				case 2: //Left
					sel.setGraphicSize(lineSize, sprHeight);
				case 3: //Right
					sel.setGraphicSize(lineSize, sprHeight);
					sel.x += sprWidth - lineSize;
			}
			sel.updateHitbox();
			sel.scrollFactor.set(spr.scrollFactor.x, spr.scrollFactor.y);
		}
		selectionSprites.draw();
	}

	// save

	function saveObjectsToJson()
	{
		stageJson.objects = [];
		for (basic in stageSprites)
			stageJson.objects.push(basic.formatToJson());
	}

	function saveData()
	{
		if(editorPicker == null || editorPicker.busy) return;
		PsychUIInputText.focusOn = null;

		saveObjectsToJson();
		var data = haxe.Json.stringify(stageJson, '\t');
		if (data.length > 0)
		{
			editorPicker.saveJson(data, '$lastLoadedStage.json', function(path) {
				unsavedProgress = false;
				showOutput('Stage saved successfully.');
			}, function() showOutput('Save cancelled.'), function(error) showOutput('Could not save stage: ' + error, true));
		}
	}

	public function loadImage(onNewSprite:String = null):Void {
		if (editorPicker == null || editorPicker.busy) return;
		var target = onNewSprite == null ? getSelected() : null;
		if (onNewSprite == null && (target == null || (target.type != 'sprite' && target.type != 'animatedSprite'))) {
			showOutput('Choose an image layer first.', true);
			return;
		}
		var animated = (target == null ? onNewSprite : target.type) == 'animatedSprite';
		createPopup.visible = createPopup.active = false;
		var cancelled = function() showOutput('Image selection cancelled.');
		var fail = function(error:String) showOutput('Image not changed. ' + error, true);
		function apply(key:String):Void {
			Paths.retryImage(key);
			if (target != null && stageSprites.indexOf(target) < 0) throw 'The selected layer changed.';
			var layer = target;
			if (layer == null) layer = new StageEditorMetaSprite({type:onNewSprite, name:findUnoccupiedName()}, new ModchartSprite());
			layer.image = key;
			if (layer.imageError != null) {
				if (target == null) layer.sprite.destroy();
				throw layer.imageError;
			}
			if (target == null) {
				layer.sprite.x = Math.round(FlxG.camera.scroll.x + (FlxG.width-layer.sprite.width)/2);
				layer.sprite.y = Math.round(FlxG.camera.scroll.y + (FlxG.height-layer.sprite.height)/2);
				insertMeta(layer);
			}
			unsavedProgress = true;
			updateSelectedUI();
			showOutput('Loaded ' + key);
		}
		function confirmCopy(png:EditorPickedFile, atlas:EditorPickedFile):Void {
			openSubState(new Prompt('Import a copy into the selected mod?\nExisting images stay unchanged.', function() {
				try StageImageImport.copy(png,atlas,apply) catch (error:Dynamic) fail(Std.string(error));
			}, cancelled, 'Import'));
		}
		editorPicker.openImage(function(png) {
			try {
				StageImageImport.checkImage(png);
				var key = StageImageImport.installed(png);
				if (key != null && (!animated || StageImageImport.installedAtlas(png,key))) {
					apply(key);
					return;
				}
				var sidecar = animated ? StageImageImport.sibling(png) : null;
				if (!animated || sidecar != null) confirmCopy(png,sidecar);
				else {
					showOutput('Choose the matching XML, JSON or TXT atlas.');
					editorPicker.openAtlas(atlas -> confirmCopy(png,atlas), cancelled, fail);
				}
			} catch (error:Dynamic) fail(Std.string(error));
		}, cancelled, fail);
	}

	override function destroy()
	{
		#if SEREIN_3D stop3DPreview(); #end
		destroySubStates = true;
		if (animationEditor != null)
			animationEditor = FlxDestroyUtil.destroy(animationEditor);
		super.destroy();
	}
}

class StageEditorMetaSprite
{
	public var hideWith3D:Bool = false;
	public var sprite:FlxSprite;
	public var visible(get, set):Bool;
	function get_visible() return sprite.visible;
	function set_visible(v:Bool) return (sprite.visible = v);

	// basic variables for all types
	public var type:String;

	// variables for all types that aren't Character
	public var name:String;
	public var filters:LoadFilters = (LOW_QUALITY)|(HIGH_QUALITY);
	public var x(get, set):Float;
	public var y(get, set):Float;
	public var alpha(get, set):Float;
	public var angle(get, set):Float;
	function get_x() return sprite.x;
	function set_x(v:Float) return (sprite.x = v);
	function get_y() return sprite.y;
	function set_y(v:Float) return (sprite.y = v);
	function get_alpha() return sprite.alpha;
	function set_alpha(v:Float) return (sprite.alpha = v);
	function get_angle() return sprite.angle;
	function set_angle(v:Float) return (sprite.angle = v);

	public var color(default, set):String = 'FFFFFF';
	function set_color(v:String)
	{
		sprite.color = CoolUtil.colorFromString(v);
		return (color = v);
	}
	public var image(default, set):String = 'unknown';
	public var imageError(default, null):String;
	var sourceData:Dynamic;
	public var animate(default,null):Bool = false;
	public function markMissing():Void imageError = 'Missing art for '+name;
	public function clipOffsets():Map<String,Array<Float>> {
		#if flxanimate
		if (Std.isOfType(sprite,psychlua.ModchartAnimateSprite)) return cast(sprite,psychlua.ModchartAnimateSprite).animOffsets;
		#end
		return cast(sprite,ModchartSprite).animOffsets;
	}
	public function hasClip(id:String):Bool {
		if (id == null) return false;
		#if flxanimate
		if (Std.isOfType(sprite,psychlua.ModchartAnimateSprite)) return cast(sprite,psychlua.ModchartAnimateSprite).anim.getByName(id)!=null;
		#end
		return sprite.animation.exists(id);
	}
	public function preview(id:String,force:Bool):Void {
		if (!hasClip(id)) return;
		#if flxanimate
		if (Std.isOfType(sprite,psychlua.ModchartAnimateSprite)) {
			cast(sprite,psychlua.ModchartAnimateSprite).playAnim(id,force);
			if (!clipOffsets().exists(id)) sprite.offset.set(0,0);
			return;
		}
		#end
		cast(sprite,ModchartSprite).playAnim(id,force);
		if (!clipOffsets().exists(id)) sprite.updateHitbox();
	}
	// Validate with the same prefix/index rules as StageData before replacing
	// sprite.frames, which clears the animation controller on the live sprite.
	function bindSheetClips(target:FlxSprite):Void {
		if (animations == null) return;
		for (clip in animations) {
			if (clip == null || clip.name == null || clip.anim == null) throw 'Incomplete animation definition.';
			if (clip.indices == null || clip.indices.length == 0)
				target.animation.addByPrefix(clip.anim, clip.name, clip.fps, clip.loop);
			else
				target.animation.addByIndices(clip.anim, clip.name, clip.indices, '', clip.fps, clip.loop);
			var bound = target.animation.getByName(clip.anim);
			if (bound == null || bound.numFrames == 0 || (clip.indices != null && bound.numFrames < clip.indices.length))
				throw 'Missing frames for ' + clip.anim;
		}
	}

	function set_image(v:String):String
	{
		imageError = null;
		try {
			if (animate) throw 'This layer needs an Animate atlas. Keep its original directory and labels.';
			switch(type) {
				case 'sprite':
					var graphic = Paths.image(v, null, false);
					if (graphic == null) throw 'Cannot decode PNG.';
					sprite.loadGraphic(graphic);
				case 'animatedSprite':
					var sheet = Paths.getAtlas(v, null, false);
					if (sheet == null || sheet.frames == null || sheet.frames.length == 0) throw 'Atlas has no frames.';
					var activeClip = sprite.animation.curAnim == null ? firstAnimation : sprite.animation.curAnim.name;
					var probe = new FlxSprite();
					try {
						probe.frames = sheet;
						bindSheetClips(probe);
					} catch (error:Dynamic) {
						probe.destroy();
						throw error;
					}
					sprite.frames = sheet;
					probe.destroy();
					bindSheetClips(sprite);
					if (activeClip != null && hasClip(activeClip)) preview(activeClip,true);
			}
			sprite.updateHitbox();
			return image = v;
		} catch (error:Dynamic) {
			imageError = v + ' / ' + Std.string(error);
			trace('[Stage Editor] ' + imageError);
			return image;
		}
	}

	public var scroll:Array<Float> = [1, 1];
	public function setScrollFactor(scrX:Null<Float> = null, scrY:Null<Float> = null)
	{
		scroll[0] = (scrX != null ? scrX : scroll[0]);
		scroll[1] = (scrY != null ? scrY : scroll[1]);
		sprite.scrollFactor.set(scroll[0], scroll[1]);
	}

	public var scale:Array<Float> = [1, 1];
	public var antialiasing(default, set):Bool = true;
	function set_antialiasing(v:Bool)
	{
		sprite.antialiasing = (v && ClientPrefs.data.antialiasing);
		return (antialiasing = v);
	}

	public function setScale(wid:Null<Float> = null, hei:Null<Float> = null)
	{
		scale[0] = (wid != null ? wid : scale[0]);
		scale[1] = (hei != null ? hei : scale[1]);
		sprite.scale.set(scale[0], scale[1]);
		sprite.updateHitbox();
	}
	
	public var flipX(get, set):Bool;
	public var flipY(get, set):Bool;
	function get_flipX() return sprite.flipX;
	function set_flipX(v:Bool) return (sprite.flipX = (v && type != 'square'));
	function get_flipY() return sprite.flipY;
	function set_flipY(v:Bool) return (sprite.flipY = (v && type != 'square'));

	// "animatedSprite" only variables
	public var firstAnimation:String;
	public var animations:Array<AnimArray>;

	public function new(data:Dynamic, spr:FlxSprite)
	{
		this.sprite = spr;
		if(data == null) return;

		sourceData = Reflect.copy(data);
		this.type = data.type;
		if (StageData.reservedNames.contains(type) && StringTools.endsWith(type,'Group'))
			type = type.substr(0,type.length-5);
		animate = data.atlasType == 'animate';
		this.hideWith3D = data.hideWith3D == true;
		switch(this.type)
		{
			case 'sprite', 'square', 'animatedSprite':
				for (v in ['name', 'image', 'scale', 'scroll', 'color', 'filters', 'antialiasing'])
				{
					var dat:Dynamic = Reflect.field(data, v);
					if(dat != null) Reflect.setField(this, v, dat);
				}

				if(this.type == 'animatedSprite')
				{
					this.animations = data.animations == null ? [] : data.animations;
					this.firstAnimation = data.firstAnimation;
				}
		}
	}

	public function formatToJson()
	{
		var obj:Dynamic = sourceData == null ? {} : Reflect.copy(sourceData);
		obj.type = type;
		switch(type)
		{
			case 'square', 'sprite', 'animatedSprite':
				obj.name = name;
				obj.x = x;
				obj.y = y;
				obj.scale = scale;
				obj.scroll = scroll;
				obj.alpha = alpha;
				obj.angle = angle;
				obj.color = color;
				obj.filters = filters;
				if (hideWith3D) obj.hideWith3D = true; else Reflect.deleteField(obj,'hideWith3D');

				if(type != 'square')
				{
					obj.flipX = flipX;
					obj.flipY = flipY;
					obj.image = image;
					obj.antialiasing = antialiasing;
					if(type == 'animatedSprite')
					{
						obj.animations = animations;
						obj.firstAnimation = firstAnimation;
					}
				}
		}
		return obj;
	}

	public function update(curFilters:LoadFilters, elapsed:Float)
	{
		if((curFilters & filters) != 0 || StageData.reservedNames.contains(type))
			sprite.update(elapsed);
	}

	public function draw(curFilters:LoadFilters)
	{
		if((curFilters & filters) != 0 || StageData.reservedNames.contains(type))
			sprite.draw();
	}
}

class StageEditorAnimationSubstate extends MusicBeatSubstate {
	var bg:FlxSprite;
	var originalZoom:Float;
	var originalCamPoint:FlxPoint;
	var originalPosition:FlxPoint;
	var originalCamTarget:FlxObject;
	var originalAlpha:Float = 1;
	public var target:StageEditorMetaSprite;
	
	var curAnim:Int = 0;
	var animsTxtGroup:FlxTypedGroup<FlxText>;

	var UI_animationbox:PsychUIBox;
	var camHUD:FlxCamera = cast(FlxG.state, StageEditorState).camHUD;
	public function new()
	{
		controls.isInSubstate = true;
		super();

		var grid:FlxBackdrop = new FlxBackdrop(FlxGridOverlay.createGrid(50, 50, 100, 100, true, SereinEditorTheme.PANEL, SereinEditorTheme.BASE));
		add(grid);
		
		animsTxtGroup = new FlxTypedGroup<FlxText>();
		animsTxtGroup.cameras = [camHUD];
		add(animsTxtGroup);
		
		UI_animationbox = new PsychUIBox(FlxG.width - 320, 82, 300, 280, ['Animations']);
		UI_animationbox.cameras = [camHUD];
		UI_animationbox.scrollFactor.set();
		add(UI_animationbox);
		addAnimationsUI();
		SereinEditorTheme.styleBox(UI_animationbox);
		var chrome = new SereinEditorChrome('Stage animation', 'Adjust animation offsets, then return to the stage and save its JSON.');
		chrome.cameras = [camHUD];
		chrome.addAction('Back to stage', close, 128, true);
		add(chrome);

		openCallback = function()
		{
			curAnim = 0;
			originalZoom = FlxG.camera.zoom;
			originalCamPoint = FlxPoint.get(FlxG.camera.scroll.x, FlxG.camera.scroll.y);
			originalPosition = FlxPoint.get(target.x, target.y);
			originalCamTarget = FlxG.camera.target;
			originalAlpha = target.alpha;
			FlxG.camera.target = null;
			FlxG.camera.zoom = 0.5;
			FlxG.camera.scroll.set(0, 0);

			target.alpha = 1;
			target.sprite.screenCenter();
			add(target.sprite);
			reloadAnimList();
			trace('Opened substate');
		};

		closeCallback = function()
		{
			FlxG.camera.zoom = originalZoom;
			FlxG.camera.scroll.set(originalCamPoint.x, originalCamPoint.y);
			FlxG.camera.target = originalCamTarget;

			target.x = originalPosition.x;
			target.y = originalPosition.y;
			target.alpha = originalAlpha;
			remove(target.sprite);

			if(target.animations.length > 0)
			{
				if(target.firstAnimation == null) target.firstAnimation = target.animations[0].anim;
				playAnim(target.firstAnimation);
			}

			if (originalCamPoint != null)
			{
				originalCamPoint.put();
				originalCamPoint = null;
			}
			if (originalPosition != null)
			{
				originalPosition.put();
				originalPosition = null;
			}
		};

		addTouchPad('LEFT_FULL', 'CHARACTER_EDITOR');
		addTouchPadCamera();
	}

	var animationDropDown:PsychUIDropDownMenu;
	var animationInputText:PsychUIInputText;
	var animationNameInputText:PsychUIInputText;
	var animationIndicesInputText:PsychUIInputText;
	var animationFramerate:PsychUINumericStepper;
	var animationLoopCheckBox:PsychUICheckBox;
	var mainAnimTxt:FlxText;
	function addAnimationsUI()
	{
		var tab_group = UI_animationbox.getTab('Animations').menu;

		animationInputText = new PsychUIInputText(15, 85, 80, '', 8);
		animationNameInputText = new PsychUIInputText(animationInputText.x, animationInputText.y + 35, 150, '', 8);
		animationIndicesInputText = new PsychUIInputText(animationNameInputText.x, animationNameInputText.y + 40, 250, '', 8);
		animationFramerate = new PsychUINumericStepper(animationInputText.x + 170, animationInputText.y, 1, 24, 0, 240, 0);
		animationLoopCheckBox = new PsychUICheckBox(animationNameInputText.x + 170, animationNameInputText.y - 1, 'Should it Loop?', 100);

		animationDropDown = new PsychUIDropDownMenu(15, animationInputText.y - 55, [''], function(selectedAnimation:Int, pressed:String) {
			var anim:AnimArray = target.animations[selectedAnimation];
			if(anim == null) return;

			animationInputText.text = anim.anim;
			animationNameInputText.text = anim.name;
			animationLoopCheckBox.checked = anim.loop;
			animationFramerate.value = anim.fps;

			animationIndicesInputText.text = anim.indices == null ? '' : anim.indices.join(',');
			curAnim = selectedAnimation;
			playAnim(anim.anim,true);
			updateTextColors();
		});

		mainAnimTxt = new FlxText(160, animationDropDown.y - 18, 0, 'Main Anim.: ');
		var initAnimButton:PsychUIButton = new PsychUIButton(160, animationDropDown.y, 'Main Animation', function() {
			var anim:AnimArray = target.animations[curAnim];
			if(anim == null) return;

			mainAnimTxt.text = 'Main Anim.: ${anim.anim}';
			target.firstAnimation = anim.anim;
		});
		tab_group.add(mainAnimTxt);
		tab_group.add(initAnimButton);

		var addUpdateButton:PsychUIButton = new PsychUIButton(40, animationIndicesInputText.y + 35, 'Add/Update', function() {
			if(animationInputText.text == '') return;

			var indices:Array<Int> = [];
			var raw = animationIndicesInputText.text.trim();
			if (raw!='') for (part in raw.split(',')) {
				if (!~/^[0-9]+$/.match(part.trim())) { mainAnimTxt.text='Invalid frame index'; return; }
				var index = Std.parseInt(part.trim());
				if (index == null || index<0) { mainAnimTxt.text='Invalid frame index'; return; }
				indices.push(index);
			}
			var label = animationInputText.text.trim();
			var prefix = animationNameInputText.text.trim();
			if (label=='' || prefix=='') return;
			var next = target.animations.copy();
			var slot = next.length;
			for (index => item in next) if (item.anim==label) { slot = index; break; }
			var clip:AnimArray = slot == next.length ? {anim:label,name:prefix,indices:[],offsets:[0,0],fps:24,loop:false}
				: cast Reflect.copy(next[slot]);
			clip.name = prefix;
			clip.indices = indices;
			clip.fps = Std.int(Math.max(1,animationFramerate.value));
			clip.loop = animationLoopCheckBox.checked;
			next[slot] = clip;
			rebuild(next,slot);
		});

		var removeButton:PsychUIButton = new PsychUIButton(160, animationIndicesInputText.y + 35, 'Remove', function()
		{
			var next = target.animations.filter(a -> a.anim != animationInputText.text);
			if (next.length == target.animations.length) return;
			if (next.length == 0 && target.animate) { mainAnimTxt.text = 'Keep one Animate clip'; return; }
			rebuild(next,0);
		});

		tab_group.add(new FlxText(animationDropDown.x, animationDropDown.y - 18, 0, 'Animations:'));
		tab_group.add(new FlxText(animationInputText.x, animationInputText.y - 18, 0, 'Animation name:'));
		tab_group.add(new FlxText(animationFramerate.x, animationFramerate.y - 18, 0, 'Framerate:'));
		tab_group.add(new FlxText(animationNameInputText.x, animationNameInputText.y - 18, 0, 'Animation Symbol Name/Tag:'));
		tab_group.add(new FlxText(animationIndicesInputText.x, animationIndicesInputText.y - 18, 0, 'ADVANCED - Animation Indices:'));

		tab_group.add(animationInputText);
		tab_group.add(animationNameInputText);
		tab_group.add(animationIndicesInputText);
		tab_group.add(animationFramerate);
		tab_group.add(animationLoopCheckBox);
		tab_group.add(addUpdateButton);
		tab_group.add(removeButton);
		tab_group.add(animationDropDown);
	}

	// Validate the replacement before disposing the previous clip or its offsets.
	function rebuild(next:Array<AnimArray>,slot:Int):Void {
		var data:Dynamic = target.formatToJson();
		data.animations = next;
		if (!Lambda.exists(next,a -> a.anim == target.firstAnimation))
			data.firstAnimation = next.length==0 ? null : next[0].anim;
		var candidate = StageData.addObjectsToState([data],null,null,null,null,true).get(data.name);
		if (candidate == null) { mainAnimTxt.text='Could not load atlas'; return; }
		var check = new StageEditorMetaSprite(data,candidate);
		if (next.length>0 && !check.hasClip(next[slot].anim)) {
			candidate.destroy();
			mainAnimTxt.text = 'Clip not found';
			return;
		}
		var old = target.sprite;
		remove(old,true);
		target.sprite = candidate;
		target.animations = next;
		target.firstAnimation = data.firstAnimation;
		add(candidate);
		old.destroy();
		reloadAnimList();
		curAnim = slot;
		if (next.length>0) playAnim(next[slot].anim,true);
		updateTextColors();
	}

	function reloadAnimList()
	{
		if(target.animations == null) target.animations = [];
		else if(target.animations.length > 0) playAnim(target.animations[0].anim, true);
		curAnim = 0;

		for (text in animsTxtGroup)
			text.kill();

		var offsets = target.clipOffsets();
		if(target.animations.length > 0)
		{
			if(target.firstAnimation == null || !target.hasClip(target.firstAnimation))
				target.firstAnimation = target.animations[0].anim;

			mainAnimTxt.text = 'Main Anim.: ${target.firstAnimation}';
		}
		else
		{
			target.firstAnimation = null;
			mainAnimTxt.text = '(No Main Animation)';
		}

		for (num => anim in target.animations)
		{
			var text:FlxText = animsTxtGroup.recycle(FlxText);
			text.x = 10;
			text.y = 32 + (20 * num);
			text.fieldWidth = 400;
			text.fieldHeight = 20;
			if(anim.offsets != null)
				text.text = '${anim.anim}: ${offsets.get(anim.anim)}';
			else
				text.text = '${anim.anim}: No offsets';

			text.setFormat(null, 16, FlxColor.WHITE, LEFT, OUTLINE_FAST, FlxColor.BLACK);
			text.scrollFactor.set();
			text.borderSize = 1;
			animsTxtGroup.add(text);
		}
		updateTextColors();
		reloadAnimationDropDown();
	}
	
	function reloadAnimationDropDown() {
		var animList:Array<String> = [];
		for (anim in target.animations) animList.push(anim.anim);
		if(animList.length < 1) animList.push('NO ANIMATIONS'); //Prevents crash

		animationDropDown.list = animList;
	}

	inline function updateTextColors()
	{
		for (num => text in animsTxtGroup)
		{
			text.color = FlxColor.WHITE;
			if(num == curAnim) text.color = FlxColor.LIME;
		}
	}

	function playAnim(name:String, force:Bool = false)
	{
		target.preview(name,force);
	}
	
	final minZoom = 0.25;
	final maxZoom = 2;
	var holdingArrowsTime:Float = 0;
	var holdingArrowsElapsed:Float = 0;
	var holdingFrameTime:Float = 0;
	var holdingFrameElapsed:Float = 0;
	override function update(elapsed:Float)
	{
		super.update(elapsed);
		
		if(PsychUIInputText.focusOn != null) return;

		// ANIMATION SCROLLING
		if(target.animations.length > 1)
		{
			var changedAnim:Bool = false;
			if(FlxG.keys.justPressed.W || touchPad.buttonUp.justPressed) { curAnim--; changedAnim = true; }
			else if(FlxG.keys.justPressed.S || touchPad.buttonDown.justPressed) { curAnim++; changedAnim = true; }
			else if(FlxG.keys.justPressed.SPACE) changedAnim = true;

			if(changedAnim)
			{
				curAnim = FlxMath.wrap(curAnim, 0, target.animations.length-1);
				playAnim(target.animations[curAnim].anim, true);
				updateTextColors();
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

		// OFFSET
		if(target.animations[curAnim] != null && target.hasClip(target.animations[curAnim].anim))
		{
			var spr = target.sprite;
			var offsets = target.clipOffsets();
			var anim:String = target.animations[curAnim].anim;
			var changedOffset = false;
			var moveKeysP = (controls.mobileC) ? [touchPad.buttonLeft.justPressed, touchPad.buttonRight.justPressed, touchPad.buttonUp.justPressed, touchPad.buttonDown.justPressed] : [FlxG.keys.justPressed.LEFT, FlxG.keys.justPressed.RIGHT, FlxG.keys.justPressed.UP, FlxG.keys.justPressed.DOWN];
			var moveKeys = (controls.mobileC) ? [touchPad.buttonLeft.pressed, touchPad.buttonRight.pressed, touchPad.buttonUp.pressed, touchPad.buttonDown.pressed] : [FlxG.keys.pressed.LEFT, FlxG.keys.pressed.RIGHT, FlxG.keys.pressed.UP, FlxG.keys.pressed.DOWN];
			if(moveKeysP.contains(true) && !touchPad.buttonG.pressed)
			{
				if (offsets.get(anim) == null && !changedOffset) spr.offset.set(0, 0);
				spr.offset.x += ((moveKeysP[0] ? 1 : 0) - (moveKeysP[1] ? 1 : 0)) * shiftMultBig;
				spr.offset.y += ((moveKeysP[2] ? 1 : 0) - (moveKeysP[3] ? 1 : 0)) * shiftMultBig;
				changedOffset = true;
			}
	
			if(moveKeys.contains(true) && !touchPad.buttonG.pressed)
			{
				holdingArrowsTime += elapsed;
				if(holdingArrowsTime > 0.6)
				{
					holdingArrowsElapsed += elapsed;
					while(holdingArrowsElapsed > (1/60))
					{
						if (offsets.get(anim) == null && !changedOffset) spr.offset.set(0, 0);
						spr.offset.x += ((moveKeys[0] ? 1 : 0) - (moveKeys[1] ? 1 : 0)) * shiftMultBig;
						spr.offset.y += ((moveKeys[2] ? 1 : 0) - (moveKeys[3] ? 1 : 0)) * shiftMultBig;
						holdingArrowsElapsed -= (1/60);
						changedOffset = true;
					}
				}
			}
			else holdingArrowsTime = 0;
	
			if(FlxG.mouse.pressedRight && (FlxG.mouse.deltaScreenX != 0 || FlxG.mouse.deltaScreenY != 0))
			{
				spr.offset.x -= FlxG.mouse.deltaScreenX / FlxG.camera.zoom;
				spr.offset.y -= FlxG.mouse.deltaScreenY / FlxG.camera.zoom;
				changedOffset = true;
			}

			if ((FlxG.keys.justPressed.R || touchPad.buttonZ.justPressed) && (FlxG.keys.pressed.CONTROL || touchPad.buttonC.pressed))
			{
				target.animations[curAnim].offsets = null;
				offsets.remove(anim);
				if (target.animate) spr.offset.set(0,0); else spr.updateHitbox();
				changedOffset = false;
				animsTxtGroup.members[curAnim].text = '${anim}: No offsets';
			}
			
			if(changedOffset)
			{
				var offX:Float = spr.offset.x;
				var offY:Float = spr.offset.y;

				offsets.set(anim,[offX,offY]);
				target.animations[curAnim].offsets = [offX, offY];
				animsTxtGroup.members[curAnim].text = '${anim}: ${offsets.get(anim)}';
			}
		}
		else
		{
			holdingArrowsTime = 0;
			holdingArrowsElapsed = 0;
		}

		// CAMERA CONTROLS
		var camX:Float = 0;
		var camY:Float = 0;
		var camMove:Float = elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.J || (touchPad.buttonLeft.pressed && touchPad.buttonG.pressed)) camX -= camMove;
		if (FlxG.keys.pressed.K || (touchPad.buttonDown.pressed && touchPad.buttonG.pressed)) camY += camMove;
		if (FlxG.keys.pressed.L || (touchPad.buttonRight.pressed && touchPad.buttonG.pressed)) camX += camMove;
		if (FlxG.keys.pressed.I || (touchPad.buttonUp.pressed && touchPad.buttonG.pressed)) camY -= camMove;

		if(camX != 0 || camY != 0)
		{
			FlxG.camera.scroll.x += camX;
			FlxG.camera.scroll.y += camY;
		}

		var lastZoom = FlxG.camera.zoom;
		if((FlxG.keys.justPressed.R || touchPad.buttonZ.justPressed) && !FlxG.keys.pressed.CONTROL)
			FlxG.camera.zoom = 0.5;
		else if ((FlxG.keys.pressed.E || touchPad.buttonX.pressed) && FlxG.camera.zoom < maxZoom)
			FlxG.camera.zoom = Math.min(maxZoom, FlxG.camera.zoom + elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);
		else if ((FlxG.keys.pressed.Q || touchPad.buttonY.pressed) && FlxG.camera.zoom > minZoom)
			FlxG.camera.zoom = Math.max(minZoom, FlxG.camera.zoom - elapsed * FlxG.camera.zoom * shiftMult * ctrlMult);

		if(FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justReleased.BACK #end || touchPad.buttonB.justPressed)
		{
			persistentDraw = true;
			controls.isInSubstate = false;
			close();
		}
	}
}
