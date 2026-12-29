package states;

import backend.WeekData;
import backend.Highscore;
import backend.Song;

import flixel.group.FlxGroup;
import flixel.graphics.FlxGraphic;

import objects.MenuItem;
import objects.MenuCharacter;

import options.GameplayChangersSubstate;
import substates.ResetScoreSubState;

import backend.StageData;

#if mobile
import mobile.backend.MobileScaleMode;
#end

class StoryMenuState extends MusicBeatState
{
	#if mobile
	@:keep public var directMenuTouch:Bool = true;
	var finger = new backend.ui.StoryTouchInput();
	var fingerCursor:FlxSprite;
	var fingerPoint = new FlxPoint();
	var fingerDifficulty:FlxText;
	#end
	public static var weekCompleted:Map<String, Bool> = new Map<String, Bool>();

	public var scoreText:FlxText;

	public static var lastDifficultyName:String = '';
	public var curDifficulty:Int = 1;

	public var txtWeekTitle:FlxText;
	public var bgSprite:FlxSprite;

	public static var curWeek:Int = 0;

	public var txtTracklist:FlxText;

	public var grpWeekText:FlxTypedGroup<MenuItem>;
	public var grpWeekCharacters:FlxTypedGroup<MenuCharacter>;

	public var grpLocks:FlxTypedGroup<FlxSprite>;

	public var difficultySelectors:FlxGroup;
	public var sprDifficulty:FlxSprite;
	var difficultyText:FlxText;
	public var leftArrow:FlxSprite;
	public var rightArrow:FlxSprite;

	public var loadedWeeks:Array<WeekData> = [];

	inline function safeX(x:Float):Float
	{
		#if mobile
		return MobileScaleMode.getHorizontalOffset() + x;
		#else
		return x;
		#end
	}

	inline function safeWidth():Float
	{
		#if mobile
		return MobileScaleMode.getSafeWidth();
		#else
		return FlxG.width;
		#end
	}

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		persistentUpdate = persistentDraw = true;
		PlayState.isStoryMode = true;
		WeekData.reloadWeekFiles(true);
		backend.NativeStory.register();

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("In the Menus", null);
		#end

		final accept:String = (controls.mobileC) ? "A" : "ACCEPT";
		final reject:String = (controls.mobileC) ? "B" : "BACK";

		if(WeekData.weeksList.length < 1)
		{
			FlxTransitionableState.skipNextTransIn = true;
			persistentUpdate = false;
			MusicBeatState.switchState(backend.ScriptableState.tryCreate('ErrorState', new states.ErrorState("NO WEEKS ADDED FOR STORY MODE\n\nPress " + accept + " to go to the Week Editor Menu.\nPress " + reject + " to return to Main Menu.",
				function() MusicBeatState.switchState(new states.editors.WeekEditorState()),
				function() MusicBeatState.switchState(backend.ScriptableState.tryCreate('MainMenuState', new states.MainMenuState())))));
			return;
		}

		if(curWeek < 0 || curWeek >= WeekData.weeksList.length) curWeek = 0;

		scoreText = new FlxText(safeX(10), 10, 0, Language.getPhrase('week_score', 'WEEK SCORE: {1}', [lerpScore]), 36);
		scoreText.setFormat(Paths.font("vcr.ttf"), 32);

		txtWeekTitle = new FlxText(safeX(safeWidth() * 0.7), 10, 0, "", 32);
		txtWeekTitle.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, RIGHT);
		txtWeekTitle.alpha = 0.7;

		var ui_tex = Paths.getSparrowAtlas('campaign_menu_UI_assets');
		var bgYellow:FlxSprite = new FlxSprite(0, 56).makeGraphic(FlxG.width, 386, 0xFFF9CF51);
		bgSprite = new FlxSprite(0, 56);

		grpWeekText = new FlxTypedGroup<MenuItem>();
		add(grpWeekText);

		var blackBarThingie:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 56, FlxColor.BLACK);
		add(blackBarThingie);

		grpWeekCharacters = new FlxTypedGroup<MenuCharacter>();

		grpLocks = new FlxTypedGroup<FlxSprite>();
		add(grpLocks);

		var num:Int = 0;
		var itemTargetY:Float = 0;
		for (i in 0...WeekData.weeksList.length)
		{
			var weekFile:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[i]);
			if (weekFile == null)
				continue;
			var isLocked:Bool = weekIsLocked(WeekData.weeksList[i]);
			if(!isLocked || !weekFile.hiddenUntilUnlocked)
			{
				loadedWeeks.push(weekFile);
				WeekData.setDirectoryFromWeek(weekFile);
				var weekThing:MenuItem = new MenuItem(0, bgSprite.y + 396, WeekData.weeksList[i], backend.NativeStory.caption(weekFile), backend.NativeStory.artwork(weekFile));
				weekThing.y += ((weekThing.height + 20) * num);
				weekThing.ID = num;
				weekThing.targetY = itemTargetY;
				itemTargetY += Math.max(weekThing.height, 110) + 10;
				grpWeekText.add(weekThing);

				weekThing.screenCenter(X);
				// weekThing.updateHitbox();

				// Needs an offset thingie
				if (isLocked)
				{
					var lock:FlxSprite = new FlxSprite(weekThing.width + 10 + weekThing.x);
					lock.antialiasing = ClientPrefs.data.antialiasing;
					lock.frames = ui_tex;
					lock.animation.addByPrefix('lock', 'lock');
					lock.animation.play('lock');
					lock.ID = weekThing.ID;
					grpLocks.add(lock);
				}
				num++;
			}
		}

		if (loadedWeeks.length < 1)
		{
			FlxTransitionableState.skipNextTransIn = true;
			persistentUpdate = false;
			MusicBeatState.switchState(backend.ScriptableState.tryCreate('ErrorState', new states.ErrorState("NO VISIBLE WEEKS AVAILABLE FOR STORY MODE\n\nPress " + reject + " to return to Main Menu.",
				null,
				function() MusicBeatState.switchState(backend.ScriptableState.tryCreate('MainMenuState', new states.MainMenuState())))));
			return;
		}

		if (curWeek < 0 || curWeek >= loadedWeeks.length) curWeek = 0;
		WeekData.setDirectoryFromWeek(loadedWeeks[curWeek]);
		var charArray:Array<String> = loadedWeeks[curWeek].weekCharacters;
		for (char in 0...3)
		{
			var weekCharacterThing:MenuCharacter = new MenuCharacter(safeX((safeWidth() * 0.25) * (1 + char) - 150), charArray[char]);
			weekCharacterThing.y += 70;
			grpWeekCharacters.add(weekCharacterThing);
		}

		difficultySelectors = new FlxGroup();
		add(difficultySelectors);

		leftArrow = new FlxSprite(850, grpWeekText.members[0].y + 10);
		leftArrow.antialiasing = ClientPrefs.data.antialiasing;
		leftArrow.frames = ui_tex;
		leftArrow.animation.addByPrefix('idle', "arrow left");
		leftArrow.animation.addByPrefix('press', "arrow push left");
		leftArrow.animation.play('idle');
		difficultySelectors.add(leftArrow);

		Difficulty.resetList();
		if(lastDifficultyName == '')
		{
			lastDifficultyName = Difficulty.getDefault();
		}
		curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(lastDifficultyName)));
		
		sprDifficulty = new FlxSprite(0, leftArrow.y);
		sprDifficulty.antialiasing = ClientPrefs.data.antialiasing;
		difficultySelectors.add(sprDifficulty);
		difficultyText = new FlxText(leftArrow.x + 60,leftArrow.y,308,'',24);
		difficultyText.setFormat(Paths.font("vcr.ttf"),24,FlxColor.WHITE,CENTER,FlxTextBorderStyle.OUTLINE,FlxColor.BLACK);
		difficultyText.visible = false;
		difficultySelectors.add(difficultyText);

		rightArrow = new FlxSprite(leftArrow.x + 376, leftArrow.y);
		rightArrow.antialiasing = ClientPrefs.data.antialiasing;
		rightArrow.frames = ui_tex;
		rightArrow.animation.addByPrefix('idle', 'arrow right');
		rightArrow.animation.addByPrefix('press', "arrow push right", 24, false);
		rightArrow.animation.play('idle');
		difficultySelectors.add(rightArrow);

		add(bgYellow);
		add(bgSprite);
		add(grpWeekCharacters);

		var tracksSprite:FlxSprite = new FlxSprite(safeX(safeWidth() * 0.07 + 100), bgSprite.y + 425).loadGraphic(Paths.image('Menu_Tracks'));
		tracksSprite.antialiasing = ClientPrefs.data.antialiasing;
		tracksSprite.x -= tracksSprite.width/2;
		add(tracksSprite);

		txtTracklist = new FlxText(safeX(safeWidth() * 0.05), tracksSprite.y + 60, 0, "", 32);
		txtTracklist.alignment = CENTER;
		txtTracklist.font = Paths.font("vcr.ttf");
		txtTracklist.color = 0xFFe55777;
		add(txtTracklist);
		add(scoreText);
		add(txtWeekTitle);

		changeWeek();
		changeDifficulty();

		super.create();
		#if mobile
		createFingerControls();
		#end
	}

	override function closeSubState() {
		persistentUpdate = true;
		changeWeek();
		super.closeSubState();
		removeTouchPad();
		#if mobile
		finger.cancel();
		#end
	}

	#if mobile
	function createFingerControls():Void
	{
		FlxG.mouse.visible=false;
		leftArrow.visible=rightArrow.visible=sprDifficulty.visible=difficultyText.visible=false;
		var bar=new FlxSprite(0,FlxG.height-76).makeGraphic(FlxG.width,76,0xF21D1B25);
		bar.scrollFactor.set();add(bar);
		for (button in backend.ui.StoryTouchInput.buttons(safeWidth(),FlxG.height))
		{
			var panel=new FlxSprite(safeX(button.x),button.y);
			panel.loadGraphic(backend.ui.JSliceMenuArt.panelSheet(Std.int(button.width),52,button.action=='play'),true,Std.int(button.width),52);
			panel.scrollFactor.set();add(panel);
			var label=new FlxText(panel.x+6,panel.y+16,button.width-12,button.action=='back' ? 'BACK' : button.action=='play' ? 'PLAY' : '',18);
			label.setFormat(Paths.font('vcr.ttf'),18,button.action=='play' ? 0xFF201922 : FlxColor.WHITE,CENTER);
			label.scrollFactor.set();add(label);
			if(button.action=='difficulty') fingerDifficulty=label;
		}
		fingerCursor=new FlxSprite().loadGraphic(backend.ui.JSliceMenuArt.touchCursor());
		fingerCursor.scrollFactor.set();fingerCursor.alpha=0;add(fingerCursor);
	}

	function updateFingerControls(elapsed:Float):Void
	{
		if(fingerCursor==null) return;
		var caption=Difficulty.list.length == 0 ? 'NO CHART' : 'DIFFICULTY: '+Difficulty.getString(curDifficulty,false);
		if(fingerDifficulty.text!=caption) fingerDifficulty.text=caption;
		if(subState!=null || movedBack || selectedWeek) {
			finger.cancel();fingerCursor.alpha=0;return;
		}
		var found=false;
		for(touch in FlxG.touches.list)
		{
			touch.getScreenPosition(FlxG.camera,fingerPoint);
			var area=backend.ui.StoryTouchInput.hit(fingerPoint.x-safeX(0),fingerPoint.y,safeWidth(),FlxG.height);
			if(touch.justPressed) finger.begin(touch.touchPointID,fingerPoint.x,fingerPoint.y,area);
			if(touch.touchPointID!=finger.pointer) continue;
			found=true;fingerCursor.setPosition(fingerPoint.x-2,fingerPoint.y-2);fingerCursor.alpha=1;
			var movement=finger.move(touch.touchPointID,fingerPoint.x,fingerPoint.y);
			if(movement.weeks!=0) {
				for(i in 0...Std.int(Math.abs(movement.weeks))) changeWeek(movement.weeks>0 ? 1 : -1);
				changeDifficulty();FlxG.sound.play(Paths.sound('scrollMenu'),0.4);
			}
			if(movement.difficulty!=0 && difficultySelectors.visible) {
				for(i in 0...Std.int(Math.abs(movement.difficulty))) changeDifficulty(movement.difficulty>0 ? 1 : -1);
				FlxG.sound.play(Paths.sound('scrollMenu'),0.4);
			}
			if(touch.justReleased) {
				var action=finger.release(touch.touchPointID,fingerPoint.x,fingerPoint.y,area);
				switch(action) {
					case 'back':
						movedBack=true;FlxG.sound.play(Paths.sound('cancelMenu'));
						MusicBeatState.switchState(backend.ScriptableState.tryCreate('MainMenuState',new MainMenuState()));
					case 'play': selectWeek();
					case 'difficulty': if(difficultySelectors.visible) changeDifficulty(1);
					case 'week':
						for(i in 0...grpWeekText.members.length) {
							var item=grpWeekText.members[i];
							if(item!=null && fingerPoint.x>=item.x && fingerPoint.x<item.x+item.width && fingerPoint.y>=item.y && fingerPoint.y<item.y+item.height) {
								changeWeek(i-curWeek);changeDifficulty();break;
							}
						}
					default:
				}
			}
		}
		if(!found) {finger.cancel();fingerCursor.alpha=Math.max(0,fingerCursor.alpha-elapsed*3);}
	}
	#end

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		#if mobile
		updateFingerControls(elapsed);
		#end

		if(loadedWeeks.length < 1)
		{
			if ((controls.BACK || (touchPad != null && touchPad.buttonB.justPressed)) && !movedBack && !selectedWeek)
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				movedBack = true;
				MusicBeatState.switchState(backend.ScriptableState.tryCreate('MainMenuState', new MainMenuState()));
			}
			return;
		}		
		// scoreText.setFormat(Paths.font("vcr.ttf"), 32);
		if(intendedScore != lerpScore)
		{
			lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 30)));
			if(Math.abs(intendedScore - lerpScore) < 10) lerpScore = intendedScore;

			scoreText.text = Language.getPhrase('week_score', 'WEEK SCORE: {1}', [lerpScore]);
		}

		// FlxG.watch.addQuick('font', scoreText.font);

		if (!movedBack && !selectedWeek)
		{
			var changeDiff = false;
			if (controls.UI_UP_P || (touchPad != null && touchPad.buttonUp.justPressed))
			{
				changeWeek(-1);
				FlxG.sound.play(Paths.sound('scrollMenu'));
				changeDiff = true;
			}

			if (controls.UI_DOWN_P || (touchPad != null && touchPad.buttonDown.justPressed))
			{
				changeWeek(1);
				FlxG.sound.play(Paths.sound('scrollMenu'));
				changeDiff = true;
			}

			if(FlxG.mouse.wheel != 0)
			{
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
				changeWeek(-FlxG.mouse.wheel);
				changeDifficulty();
			}

			if (controls.UI_RIGHT || (touchPad != null && touchPad.buttonRight.pressed))
				rightArrow.animation.play('press')
			else
				rightArrow.animation.play('idle');

			if (controls.UI_LEFT || (touchPad != null && touchPad.buttonLeft.pressed))
				leftArrow.animation.play('press');
			else
				leftArrow.animation.play('idle');

			if (controls.UI_RIGHT_P || (touchPad != null && touchPad.buttonRight.justPressed))
				changeDifficulty(1);
			else if (controls.UI_LEFT_P || (touchPad != null && touchPad.buttonLeft.justPressed))
				changeDifficulty(-1);
			else if (changeDiff)
				changeDifficulty();

			if(FlxG.keys.justPressed.CONTROL || (touchPad != null && touchPad.buttonX.justPressed))
			{
				persistentUpdate = false;
				openSubState(backend.ScriptableSubstate.tryCreate('GameplayChangersSubstate', new GameplayChangersSubstate()));
				removeTouchPad();
			}
			else if(curDifficulty >= 0 && (controls.RESET || (touchPad != null && touchPad.buttonY.justPressed)))
			{
				persistentUpdate = false;
				openSubState(backend.ScriptableSubstate.tryCreate('ResetScoreSubState', new ResetScoreSubState('', curDifficulty, '', PlayState.storyWeek)));
				removeTouchPad();
			}
			else if (controls.ACCEPT || (touchPad != null && touchPad.buttonA.justPressed))
				selectWeek();
		}

		if ((controls.BACK || (touchPad != null && touchPad.buttonB.justPressed)) && !movedBack && !selectedWeek)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			movedBack = true;
			MusicBeatState.switchState(backend.ScriptableState.tryCreate('MainMenuState', new MainMenuState()));
		}

		var selectedItem:MenuItem = grpWeekText.members[curWeek];
		if (selectedItem == null)
			return;

		var offY:Float = selectedItem.targetY;
		for (num => item in grpWeekText.members)
		{
			if (item != null)
				item.y = FlxMath.lerp(item.targetY - offY + 480, item.y, Math.exp(-elapsed * 10.2));
		}

		for (num => lock in grpLocks.members)
		{
			if (lock == null || lock.ID < 0 || lock.ID >= grpWeekText.members.length)
				continue;

			var weekItem:MenuItem = grpWeekText.members[lock.ID];
			if (weekItem != null)
				lock.y = weekItem.y + weekItem.height/2 - lock.height/2;
		}
	}

	var movedBack:Bool = false;
	var selectedWeek:Bool = false;
	var stopspamming:Bool = false;

	function selectWeek()
	{
		if(selectedWeek || movedBack || loadedWeeks.length == 0 || curWeek < 0 || curWeek >= loadedWeeks.length) return;
		if (!weekIsLocked(loadedWeeks[curWeek].fileName))
		{
			try
			{
				if(Difficulty.list.length == 0) throw 'No difficulty has a chart for every song in this week.';
				var songArray = loadedWeeks[curWeek].storyPlaylist(Difficulty.getString(curDifficulty, false));
				if(songArray.length == 0) throw 'This week has no songs.';
				PlayState.storyPlaylist = songArray;
				PlayState.isStoryMode = true;
				selectedWeek = true;
	
				var diffic = Difficulty.getFilePath(curDifficulty);
				if(diffic == null) diffic = '';
	
				PlayState.storyDifficulty = curDifficulty;
	
				if(backend.NativeStory.caption(loadedWeeks[curWeek]) != null)
					backend.NativeStory.load(loadedWeeks[curWeek],songArray[0],curDifficulty);
				else {
					backend.NativeSong.clear();
					if (Song.loadFromJson(songArray[0].toLowerCase() + diffic, songArray[0].toLowerCase()) == null)
						throw 'No chart is available for ' + PlayState.storyPlaylist[0] + ' (' + Difficulty.getString(curDifficulty, false) + ').';
				}
				PlayState.customAudioPath = null;
				PlayState.campaignScore = 0;
				PlayState.campaignMisses = 0;			
			// Resetear estadísticas de la semana
			PlayState.campaignFlawlesss = 0;
			PlayState.campaignSicks = 0;
			PlayState.campaignGoods = 0;
			PlayState.campaignBads = 0;
			PlayState.campaignShits = 0;
			PlayState.campaignMaxCombo = 0;
			PlayState.campaignTotalNotes = 0;
			PlayState.campaignSongsPlayed = [];
			PlayState.campaignAccuracySum = 0;
			PlayState.campaignSongsCount = 0;			}
			catch(e:Dynamic)
			{
				trace('ERROR! $e');
				selectedWeek = false;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				MusicBeatState.switchState(new states.ErrorState('COULD NOT OPEN THIS WEEK\n\n' + Std.string(e),
					function() MusicBeatState.switchState(new StoryMenuState()),
					function() MusicBeatState.switchState(new StoryMenuState())));
				return;
			}
			
			if (stopspamming == false)
			{
				FlxG.sound.play(Paths.sound('confirmMenu'));

				grpWeekText.members[curWeek].isFlashing = true;
				for (char in grpWeekCharacters.members)
				{
					if (char.character != '' && char.hasConfirmAnimation)
					{
						char.animation.play('confirm');
					}
				}
				stopspamming = true;
			}

			var directory = StageData.forceNextDirectory;
			LoadingState.loadNextDirectory();
			StageData.forceNextDirectory = directory;

		@:privateAccess
		if(PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
		{
			trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
			Paths.freeGraphicsFromMemory();
		}
		LoadingState.prepareToSong();
		new FlxTimer().start(1, function(tmr:FlxTimer)
		{
			#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
			LoadingState.returnState = new StoryMenuState(); // Establecer estado de retorno
			LoadingState.loadAndSwitchState(new PlayState(), true);
			FreeplayState.destroyFreeplayVocals();
		});			#if (MODS_ALLOWED && DISCORD_ALLOWED)
			DiscordClient.loadModRPC();
			#end
		}
		else FlxG.sound.play(Paths.sound('cancelMenu'));
	}

	function changeDifficulty(change:Int = 0):Void
	{
		if (Difficulty.list.length == 0) {
			curDifficulty = -1;
			intendedScore = 0;
			return;
		}
		curDifficulty += change;

		if (curDifficulty < 0)
			curDifficulty = Difficulty.list.length-1;
		if (curDifficulty >= Difficulty.list.length)
			curDifficulty = 0;

		WeekData.setDirectoryFromWeek(loadedWeeks[curWeek]);

		var diff:String = Difficulty.getString(curDifficulty, false);
		var key = 'menudifficulties/' + Paths.formatToSongPath(diff);
		var newImage:FlxGraphic = Paths.fileExists('images/' + key + '.png', IMAGE) ? Paths.image(key) : null;
		#if !mobile
		sprDifficulty.visible = newImage != null;
		difficultyText.visible = newImage == null;
		if (newImage == null) {
			difficultyText.text = Difficulty.getString(curDifficulty).toUpperCase();
			difficultyText.y = leftArrow.y + (leftArrow.height - difficultyText.height) / 2;
		}
		#end
		if(newImage != null && sprDifficulty.graphic != newImage)
		{
			sprDifficulty.loadGraphic(newImage);
			sprDifficulty.x = leftArrow.x + 60;
			sprDifficulty.x += (308 - sprDifficulty.width) / 3;
			sprDifficulty.alpha = 0;
			sprDifficulty.y = leftArrow.y - sprDifficulty.height + 50;

			FlxTween.cancelTweensOf(sprDifficulty);
			FlxTween.tween(sprDifficulty, {y: sprDifficulty.y + 30, alpha: 1}, 0.07);
		}
		lastDifficultyName = diff;

		#if !switch
		intendedScore = curDifficulty < 0 ? 0 : Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}

	var lerpScore:Int = 49324858;
	var intendedScore:Int = 0;

	function changeWeek(change:Int = 0):Void
	{
		curWeek += change;

		if (curWeek >= loadedWeeks.length)
			curWeek = 0;
		if (curWeek < 0)
			curWeek = loadedWeeks.length - 1;

		var leWeek:WeekData = loadedWeeks[curWeek];
		WeekData.setDirectoryFromWeek(leWeek);

		var leName:String = Language.getPhrase('storyname_${leWeek.fileName}', leWeek.storyName);
		txtWeekTitle.text = leName.toUpperCase();
		txtWeekTitle.x = safeX(safeWidth() - (txtWeekTitle.width + 10));

		var unlocked:Bool = !weekIsLocked(leWeek.fileName);
		for (num => item in grpWeekText.members)
		{
			item.alpha = 0.6;
			if (num - curWeek == 0 && unlocked)
				item.alpha = 1;
		}

		bgSprite.visible = true;
		var assetName:String = leWeek.weekBackground;
		if(assetName == null || assetName.length < 1) {
			bgSprite.visible = false;
		} else {
			bgSprite.loadGraphic(Paths.image('menubackgrounds/menu_' + assetName));
		}
		// Hidden locked weeks are absent from loadedWeeks, so its UI index can
		// differ from the canonical index used by scores, assets and gameplay.
		PlayState.storyWeek = WeekData.weeksList.indexOf(leWeek.fileName);

		Difficulty.loadFromWeek(leWeek);
		difficultySelectors.visible = unlocked && Difficulty.list.length > 0;

		curDifficulty = backend.MenuSelection.difficulty(Difficulty.list, null, lastDifficultyName, Difficulty.getDefault());
		updateText();
	}

	function weekIsLocked(name:String):Bool {
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		if (leWeek == null)
			return true;
		return (!leWeek.startUnlocked && leWeek.weekBefore.length > 0 && (!weekCompleted.exists(leWeek.weekBefore) || !weekCompleted.get(leWeek.weekBefore)));
	}

	function updateText()
	{
		var weekArray:Array<String> = loadedWeeks[curWeek].weekCharacters;
		for (i in 0...grpWeekCharacters.length) {
			grpWeekCharacters.members[i].changeCharacter(weekArray[i]);
		}

		var leWeek:WeekData = loadedWeeks[curWeek];
		var stringThing:Array<String> = [];
		for (i in 0...leWeek.songs.length) {
			stringThing.push(leWeek.songs[i][0]);
		}

		txtTracklist.text = '';
		for (i in 0...stringThing.length)
		{
			txtTracklist.text += stringThing[i] + '\n';
		}

		txtTracklist.text = txtTracklist.text.toUpperCase();

		txtTracklist.x = safeX((safeWidth() - txtTracklist.width) / 2 - safeWidth() * 0.35);

		#if !switch
		intendedScore = curDifficulty < 0 ? 0 : Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}
}
