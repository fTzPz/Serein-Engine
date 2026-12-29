package states;

import lime.app.Future;
import sys.thread.FixedThreadPool;
import haxe.Json;
import lime.utils.Assets;
import openfl.display.BitmapData;
import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;

import flixel.system.FlxAssets;
import flixel.FlxState;

import flash.media.Sound;

import backend.Song;
import backend.StageData;
import backend.AssetLoader;

import sys.thread.Mutex;

import objects.GlobalLoadingOverlay;
import objects.Note;
import objects.NoteSplash;

#if HSCRIPT_ALLOWED
import psychlua.HScript;
import crowplexus.iris.Iris;
import crowplexus.hscript.Expr.Error as IrisError;
import crowplexus.hscript.Printer;
#end

class LoadingState extends MusicBeatState
{
	public static var loaded:Int = 0;
	public static var loadMax:Int = 0;

	static var requestedBitmaps:Map<String, BitmapData> = [];
	static var cachedAtStart:Map<String,BitmapData> = [];
	static final mutex = new Mutex();
	static var threadPool:FixedThreadPool = null;
	
	// Timeout system
	public static var returnState:FlxState = null; // Estado al que volver si falla la carga
	public var loadingTimer:Float = 0; // Contador de tiempo de carga
	public var timeoutWarning:FlxText; // Mensaje de advertencia
	public var canEscape:Bool = false; // Si se puede presionar ESC para salir
	static final TIMEOUT_DURATION:Float = 5.0; // 5 segundos

	function new(target:FlxState, stopMusic:Bool)
	{
		this.target = target;
		this.stopMusic = stopMusic;
		
		super();
	}

	inline static public function loadAndSwitchState(target:FlxState, stopMusic = false, intrusive:Bool = true)
		MusicBeatState.switchState(getNextState(target, stopMusic, intrusive));
	
	public var target:FlxState = null;
	public var stopMusic:Bool = false;
	public var dontUpdate:Bool = false;

	public var barGroup:FlxSpriteGroup;
	public var bar:FlxSprite;
	public var barWidth:Int = 0;
	public var intendedPercent:Float = 0;
	public var curPercent:Float = 0;
	public var stateChangeDelay:Float = 0;

	public var sereinView:objects.SereinLoadingView;

	#if HSCRIPT_ALLOWED
	public var hscript:HScript;
	#end
	override function create()
	{
		persistentUpdate = true;
		barGroup = new FlxSpriteGroup();
		add(barGroup);

		var barBack:FlxSprite = new FlxSprite(FlxG.width * 0.08, FlxG.height * 0.78).makeGraphic(1, 1, objects.SereinLoadingView.TRACK);
		barBack.scale.set(FlxG.width * 0.50, 4);
		barBack.updateHitbox();
		
		barGroup.add(barBack);

		bar = new FlxSprite(barBack.x, barBack.y).makeGraphic(1, 1, objects.SereinLoadingView.BLUE);
		bar.scale.set(0, 4);
		bar.updateHitbox();
		barGroup.add(bar);
		barWidth = Std.int(barBack.width);

		#if HSCRIPT_ALLOWED
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.trim().length > 0)
		{
			var scriptPath:String = 'mods/${Mods.currentModDirectory}/data/LoadingScreen.hx'; //mods/My-Mod/data/LoadingScreen.hx
			if(FileSystem.exists(scriptPath))
			{
				try
				{
					hscript = psychlua.SereinScriptRuntime.create(scriptPath);
					hscript.set('getLoaded', function() return loaded);
					hscript.set('getLoadMax', function() return loadMax);
					hscript.set('barBack', barBack);
					hscript.set('bar', bar);
	
					if(hscript.exists('onCreate'))
					{
						hscript.call('onCreate');
						trace('HScript (Psych 1.0.x) file loaded successfully: $scriptPath');
						return super.create();
					}
					else
					{
						trace('"$scriptPath" contains no \"onCreate" function, stopping script.');
					}
				}
				catch(e:IrisError)
				{
					var pos:HScriptInfos = cast {fileName: scriptPath, showLine: false};
					Iris.error(Printer.errorToString(e, false), pos);
					var hscript:HScript = cast (Iris.instances.get(scriptPath), HScript);
				}
				if(hscript != null) hscript.destroy();
				hscript = null;
			}
		}
		#end

		sereinView = new objects.SereinLoadingView(FlxG.width, FlxG.height);
		addBehindBar(sereinView);

		// Timeout warning message
		timeoutWarning = new FlxText(0, FlxG.height * 0.82, FlxG.width, "", 18);
		timeoutWarning.setFormat(Paths.font("Inconsolata-Bold.ttf"), 18, 0xFFB9DEFA, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		timeoutWarning.borderSize = 2;
		timeoutWarning.visible = false;
		add(timeoutWarning);
		
		// Añadir touchpad para Android
		addTouchPad('NONE', 'B');
		
		super.create();
		GlobalLoadingOverlay.hide(true);

		if (stateChangeDelay <= 0 && checkLoaded())
		{
			dontUpdate = true;
			onLoad();
		}
	}

	function addBehindBar(obj:flixel.FlxBasic)
	{
		insert(members.indexOf(barGroup), obj);
	}

	var transitioning:Bool = false;
	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (dontUpdate) return;
		GlobalLoadingOverlay.hide(true);
		
		// Timeout system - incrementar el temporizador
		if (!transitioning && !finishedLoading)
		{
			loadingTimer += elapsed;
			
			// Si pasan más de 10 segundos, mostrar mensaje de escape
			if (loadingTimer >= TIMEOUT_DURATION && !canEscape)
			{
				canEscape = true;
				timeoutWarning.text = Language.getPhrase('loading_timeout', 'Loading is taking too long...\nPress ESC to return', []);
				timeoutWarning.visible = true;
				FlxG.sound.play(Paths.sound('cancelMenu'));
			}
			
			// Si se puede escapar y se presiona ESC o botón B del touchpad, volver al estado anterior
			if (canEscape && (FlxG.keys.justPressed.ESCAPE || (touchPad != null && touchPad.buttonB.justPressed)))
			{
				transitioning = true;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				
				// Limpiar recursos
				if (threadPool != null)
				{
					threadPool.shutdown();
					threadPool = null;
				}
				
				// Volver al estado de retorno si existe, sino a MainMenuState
				var targetState:FlxState = (returnState != null) ? returnState : new MainMenuState();
				
				if (stopMusic && FlxG.sound.music != null)
					FlxG.sound.music.stop();
				
				FlxG.camera.fade(FlxColor.BLACK, 0.3, false, function() {
					MusicBeatState.switchState(targetState);
				});
				return;
			}
		}

		if (!transitioning)
		{
			if (!finishedLoading && checkLoaded())
			{
				if(stateChangeDelay <= 0)
				{
					transitioning = true;
					onLoad();
					return;
				}
				else stateChangeDelay = Math.max(0, stateChangeDelay - elapsed);
			}
			intendedPercent = loadMax > 0 ? FlxMath.bound(loaded / loadMax, 0, 1) : 0;
		}

		if (curPercent != intendedPercent)
		{
			if (Math.abs(curPercent - intendedPercent) < 0.001) curPercent = intendedPercent;
			else curPercent = FlxMath.lerp(intendedPercent, curPercent, Math.exp(-elapsed * 15));

			bar.scale.x = barWidth * curPercent;
			bar.updateHitbox();
		}
		
		#if HSCRIPT_ALLOWED
		if(hscript != null)
		{
			if(hscript.exists('onUpdate')) hscript.call('onUpdate', [elapsed]);
			return;
		}
		#end

		if (sereinView != null) sereinView.setProgress(loaded, loadMax);

	}

	#if HSCRIPT_ALLOWED
	override function destroy()
	{
		if(hscript != null)
		{
			if(hscript.exists('onDestroy')) hscript.call('onDestroy');
			hscript.destroy();
		}
		hscript = null;
		super.destroy();
	}
	#end
	
	var finishedLoading:Bool = false;
	function onLoad()
	{
		_loaded();
		GlobalLoadingOverlay.showPersistent();

		if (stopMusic && FlxG.sound.music != null)
			FlxG.sound.music.stop();

		FlxG.camera.visible = false;
		MusicBeatState.switchState(target);
		transitioning = true;
		finishedLoading = true;
	}

	static function _loaded()
	{
		loaded = 0;
		loadMax = 0;
		initialThreadCompleted = true;
		isIntrusive = false;

		cachedAtStart.clear();
		FlxTransitionableState.skipNextTransIn = true;
		if (threadPool != null) threadPool.shutdown(); // kill all workers safely
		threadPool = null;
	}

	public static function checkLoaded():Bool
	{
		// Detach a consistent batch. Upload on the render thread without blocking file reads.
		mutex.acquire();
		var batch = requestedBitmaps;
		var done = initialThreadCompleted && loaded >= loadMax;
		if (batch.keys().hasNext()) {
			requestedBitmaps = [];
		} else {
			mutex.release();
			return done;
		}
		mutex.release();
		for (key => bitmap in batch)
		{
			if (bitmap == null || Paths.cacheBitmap(key, null, bitmap) == null)
				trace('failed to cache image $key');
		}
		return done;
	}

	public static function loadNextDirectory()
	{
		var directory:String = 'shared';
		var weekDir:String = StageData.forceNextDirectory;
		StageData.forceNextDirectory = null;

		if (weekDir != null && weekDir.length > 0 && weekDir != '') directory = weekDir;

		Paths.setCurrentLevel(directory);
		trace('Setting asset folder to ' + directory);
	}

	static var isIntrusive:Bool = false;
	static function getNextState(target:FlxState, stopMusic = false, intrusive:Bool = true):FlxState
	{
		#if !SHOW_LOADING_SCREEN
		intrusive = false;
		#end

		LoadingState.isIntrusive = intrusive;
		loadNextDirectory();

		if(intrusive)
			return new LoadingState(target, stopMusic);
		
		if (stopMusic && FlxG.sound.music != null)
			FlxG.sound.music.stop();

		while(true)
		{
			if(checkLoaded())
			{
				_loaded();
				break;
			}
			else Sys.sleep(0.001);
		}
		return target;
	}

	static var imagesToPrepare:Array<String> = [];
	static var soundsToPrepare:Array<String> = [];
	static var musicToPrepare:Array<String> = [];
	static var songsToPrepare:Array<String> = [];
	public static function prepare(images:Array<String> = null, sounds:Array<String> = null, music:Array<String> = null)
	{
		if (images != null) imagesToPrepare = imagesToPrepare.concat(images);
		if (sounds != null) soundsToPrepare = soundsToPrepare.concat(sounds);
		if (music != null) musicToPrepare = musicToPrepare.concat(music);
	}

	static var initialThreadCompleted:Bool = true;
	static var dontPreloadDefaultVoices:Bool = false;
	static function _startPool()
	{
		if (threadPool != null) return;
		#if MULTITHREADED_LOADING
		// Due to the Main thread and Discord thread, we decrease it by 2.
		var threadCount:Int = Std.int(Math.max(1, CoolUtil.getCPUThreadsCount() - #if DISCORD_ALLOWED 2 #else 1 #end));
		#else
		var threadCount:Int = 1;
		#end
		threadPool = new FixedThreadPool(threadCount);
	}

	public static function prepareToSong()
	{
		if(PlayState.SONG == null)
		{
			imagesToPrepare = [];
			soundsToPrepare = [];
			musicToPrepare = [];
			songsToPrepare = [];
			loaded = 0;
			loadMax = 0;
			initialThreadCompleted = true;
			isIntrusive = false;
			return;
		}

		imagesToPrepare = [];
		soundsToPrepare = [];
		musicToPrepare = [];
		songsToPrepare = [];

		cachedAtStart = [];
		for (file => graphic in Paths.currentTrackedAssets)
			if (graphic != null && graphic.bitmap != null) cachedAtStart.set(file,graphic.bitmap);
		initialThreadCompleted = false;
		var song:SwagSong = PlayState.SONG;
		var folder = Song.resourceFolder(song);
		var nativePack = backend.NativeSong.active(song);
		var preloadAudio = !nativePack && PlayState.customAudioPath == null;
		#if (lime_miniaudio && sys)
		if (ClientPrefs.data.streamSongAudio) preloadAudio = false;
		#end
		new Future<Bool>(() -> {
			song.stage = StageData.resolveSongStage(song);
			var stageData:StageFile = StageData.getStageFile(song.stage);
			var style = StageData.interfaceStyle(stageData);
			var pixel = style == 'pixel' || style.endsWith('-pixel');
			// LOAD NOTE IMAGE
			var noteSkin:String = Note.getDefaultNoteSkinPath(pixel);
			if(PlayState.SONG.arrowSkin != null && PlayState.SONG.arrowSkin.length > 1) noteSkin = PlayState.SONG.arrowSkin;
			noteSkin = Note.resolveNoteSkinPath(noteSkin, pixel);
			imagesToPrepare.push(noteSkin);
			//

			// LOAD NOTE SPLASH IMAGE
			var noteSplash:String = NoteSplash.getDefaultNoteSplashPath();
			if(PlayState.SONG.splashSkin != null && PlayState.SONG.splashSkin.length > 0) noteSplash = PlayState.SONG.splashSkin;
			else noteSplash += NoteSplash.getSplashSkinPostfix();
			imagesToPrepare.push(noteSplash);

			try
			{
				var path = Paths.json('$folder/preload');
				var raw = nativePack ? null : AssetLoader.loadText(path);
				var json:Dynamic = raw == null ? null : Json.parse(Paths.stripBOM(raw));
				if(json != null)
				{
					var imgs:Array<String> = [];
					var snds:Array<String> = [];
					var mscs:Array<String> = [];
					for (asset in Reflect.fields(json))
					{
						var filters:Int = Reflect.field(json, asset);
						var asset:String = asset.trim();

						if(filters < 0 || StageData.validateVisibility(filters))
						{
							if(asset.startsWith('images/'))
								imgs.push(asset.substr('images/'.length));
							else if(asset.startsWith('sounds/'))
								snds.push(asset.substr('sounds/'.length));
							else if(asset.startsWith('music/'))
								mscs.push(asset.substr('music/'.length));
						}
					}
					prepare(imgs, snds, mscs);
				}
			}
			catch(e:Dynamic) {}

			if (stageData != null)
			{
				var imgs:Array<String> = [];
				var snds:Array<String> = [];
				var mscs:Array<String> = [];
				if(stageData.preload != null)
				{
					for (asset in Reflect.fields(stageData.preload))
					{
						var filters:Int = Reflect.field(stageData.preload, asset);
						var asset:String = asset.trim();

						if(filters < 0 || StageData.validateVisibility(filters))
						{
							if(asset.startsWith('images/'))
								imgs.push(asset.substr('images/'.length));
							else if(asset.startsWith('sounds/'))
								snds.push(asset.substr('sounds/'.length));
							else if(asset.startsWith('music/'))
								mscs.push(asset.substr('music/'.length));
						}
					}
				}
				
				if (stageData.objects != null)
				{
					for (sprite in stageData.objects)
					{
						if(sprite.type == 'sprite' || sprite.type == 'animatedSprite')
							if((sprite.filters < 0 || StageData.validateVisibility(sprite.filters)) && !imgs.contains(sprite.image))
								imgs.push(sprite.image);
					}
				}
				prepare(imgs, snds, mscs);
			}

			if (preloadAudio) songsToPrepare.push('$folder/Inst');

			var player1:String = song.player1;
			var player2:String = song.player2;
			var gfVersion:String = song.gfVersion;
			var prefixVocals:String = preloadAudio && song.needsVoices ? '$folder/Voices' : null;
			if (gfVersion == null) gfVersion = 'gf';

			dontPreloadDefaultVoices = false;
			preloadCharacter(player1, prefixVocals);
			if (!dontPreloadDefaultVoices && prefixVocals != null)
			{
				if(Paths.fileExists('$prefixVocals-Player.${Paths.SOUND_EXT}', SOUND, false, 'songs') && Paths.fileExists('$prefixVocals-Opponent.${Paths.SOUND_EXT}', SOUND, false, 'songs'))
				{
					songsToPrepare.push('$prefixVocals-Player');
					songsToPrepare.push('$prefixVocals-Opponent');
				}
				else if(Paths.fileExists('$prefixVocals.${Paths.SOUND_EXT}', SOUND, false, 'songs'))
					songsToPrepare.push(prefixVocals);
			}

			// Collect into the shared queues once. Only the actual asset loads fan out.
			if (player2 != player1) preloadCharacter(player2, prefixVocals);
			if ((stageData == null || !stageData.hide_girlfriend) && gfVersion != player2 && gfVersion != player1)
				preloadCharacter(gfVersion);
			clearInvalids();
			startThreads();
			initialThreadCompleted = true;
			return true;
		}, isIntrusive)
		.onError((err:Dynamic) -> {
			trace('ERROR! while preparing song: $err');
			// Preloading is optional. A bad preload entry must not trap the user on this screen.
			loadMax = loaded;
			initialThreadCompleted = true;
		});
	}

	public static function clearInvalids()
	{
		dedupe(imagesToPrepare);
		dedupe(soundsToPrepare);
		dedupe(musicToPrepare);
		dedupe(songsToPrepare);

		clearInvalidFrom(imagesToPrepare, 'images', '.png', IMAGE);
		clearInvalidFrom(soundsToPrepare, 'sounds', '.${Paths.SOUND_EXT}', SOUND);
		clearInvalidFrom(musicToPrepare, 'music', '.${Paths.SOUND_EXT}', SOUND);
		clearInvalidFrom(songsToPrepare, 'songs', '.${Paths.SOUND_EXT}', SOUND, 'songs');

		for (arr in [imagesToPrepare, soundsToPrepare, musicToPrepare, songsToPrepare])
			while (arr.contains(null))
				arr.remove(null);
	}

	static function dedupe(arr:Array<String>):Void
	{
		var seen:Map<String, Bool> = [];
		var i:Int = 0;
		while (i < arr.length)
		{
			var item:String = arr[i];
			var key:String = item == null ? null : item.trim();
			if (key == null || seen.exists(key))
			{
				arr.splice(i, 1);
				continue;
			}

			seen.set(key, true);
			if (key != item) arr[i] = key;
			i++;
		}
	}

	static function clearInvalidFrom(arr:Array<String>, prefix:String, ext:String, type:AssetType, ?parentFolder:String = null)
	{
		for (folder in arr.copy())
		{
			var nam:String = folder.trim();
			if(nam.endsWith('/'))
			{
				for (subfolder in Mods.directoriesWithFile(Paths.getSharedPath(), '$prefix/$nam'))
				{
					for (file in Paths.readDirectory(subfolder))
					{
						if(file.endsWith(ext))
						{
							var toAdd:String = nam + haxe.io.Path.withoutExtension(file);
							if(!arr.contains(toAdd)) arr.push(toAdd);
						}
					}
				}

				//trace('Folder detected! ' + folder);
			}
		}

		var i:Int = 0;
		while(i < arr.length)
		{

			var member:String = arr[i];
			var myKey = '$prefix/$member$ext';
			if(parentFolder == 'songs') myKey = '$member$ext';

			//trace('attempting on $prefix: $myKey');
			var doTrace:Bool = false;
			if(member.endsWith('/') || (!Paths.fileExists(myKey, type, false, parentFolder) && (doTrace = true)))
			{
				arr.remove(member);
				if(doTrace) trace('Removed invalid $prefix: $member');
			}
			else i++;
		}
	}

	public static function startThreads()
	{
		loadMax = imagesToPrepare.length + soundsToPrepare.length + musicToPrepare.length + songsToPrepare.length;
		loaded = 0;

		//then start threads
		_threadFunc();
	}

	static function _threadFunc()
	{
		_startPool();
		for (sound in soundsToPrepare) initThread(() -> preloadSound('sounds/$sound'), 'sound $sound');
		for (music in musicToPrepare) initThread(() -> preloadSound('music/$music'), 'music $music');
		for (song in songsToPrepare) initThread(() -> preloadSound(song, 'songs', true, false), 'song $song');

		// for images, they get to have their own thread
		for (image in imagesToPrepare) initThread(() -> preloadGraphic(image), 'image $image');
	}

	static function initThread(func:Void->Dynamic, traceData:String)
	{
		// trace('scheduled $func in threadPool');
		#if debug
		var threadSchedule = Sys.time();
		#end
		threadPool.run(() -> {
			#if debug
			var threadStart = Sys.time();
			trace('$traceData took ${threadStart - threadSchedule}s to start preloading');
			#end

			try {
				if (func() != null) {
					#if debug
					var diff = Sys.time() - threadStart;
					trace('finished preloading $traceData in ${diff}s');
					#end
				} else trace('ERROR! fail on preloading $traceData ');
			}
			catch(e:Dynamic) {
				trace('ERROR! fail on preloading $traceData: $e');
			}
			mutex.acquire();
			loaded++;
			mutex.release();
		});
	}

	inline private static function preloadCharacter(char:String, ?prefixVocals:String)
	{
		try
		{
			var nativePath = backend.NativeSong.active(PlayState.SONG) ? backend.NativeSong.localJSON('characters',char) : null;
			var path = nativePath ?? Paths.getPath('characters/$char.json', TEXT);
			var raw = AssetLoader.loadText(path);
			if (raw == null) throw 'Missing character definition: $path';
			var character:Dynamic = Json.parse(Paths.stripBOM(raw));
			if (nativePath != null) character = backend.NativeSong.character(character,char,char == PlayState.SONG.player1);

			var isAnimateAtlas:Bool = false;
			var img:String = character.image;
			img = img.trim();
			#if flxanimate
			var animToFind:String = Paths.getPath('images/$img/Animation.json', TEXT);
			if (#if MODS_ALLOWED FileSystem.exists(animToFind) || #end Assets.exists(animToFind))
				isAnimateAtlas = true;
			#end

			if(!isAnimateAtlas)
			{
				var split:Array<String> = img.split(',');
				for (file in split)
				{
					imagesToPrepare.push(file.trim());
				}
			}
			#if flxanimate
			else
			{
				for (i in 0...10)
				{
					var st:String = '$i';
					if(i == 0) st = '';
	
					if(Paths.fileExists('images/$img/spritemap$st.png', IMAGE))
					{
						imagesToPrepare.push('$img/spritemap$st');
					}
				}
			}
			#end
	
			if (prefixVocals != null && character.vocals_file != null && character.vocals_file.length > 0)
			{
				songsToPrepare.push(prefixVocals + "-" + character.vocals_file);
				if(char == PlayState.SONG.player1) dontPreloadDefaultVoices = true;
			}
		}
		catch(e:haxe.Exception)
		{
			trace(e.details());
		}
	}

	// thread safe sound loader
	static function preloadSound(key:String, ?path:String, ?modsAllowed:Bool = true, ?beepOnNull:Bool = true):Null<Sound>
	{
		var file:String = Paths.getPath(Language.getFileTranslation(key) + '.${Paths.SOUND_EXT}', SOUND, path, modsAllowed);

		//trace('precaching sound: $file');
		if(!Paths.currentTrackedSounds.exists(file))
		{
			if (#if sys FileSystem.exists(file) || #end OpenFlAssets.exists(file, SOUND))
			{
				var sound = AssetLoader.loadSound(file);
				if (sound == null) return null;
				mutex.acquire();
				Paths.currentTrackedSounds.set(file, sound);
				mutex.release();
			}
			else if (beepOnNull)
			{
				trace('SOUND NOT FOUND: $key, PATH: $path');
				FlxG.log.error('SOUND NOT FOUND: $key, PATH: $path');
				return FlxAssets.getSound('flixel/sounds/beep');
			}
		}
		mutex.acquire();
		Paths.localTrackedAssets.push(file);
		mutex.release();

		return Paths.currentTrackedSounds.get(file);
	}

	// thread safe sound loader
	static function preloadGraphic(key:String):Null<BitmapData>
	{
		try {
			var requestKey:String = 'images/$key';
			#if TRANSLATIONS_ALLOWED requestKey = Language.getFileTranslation(requestKey); #end
			if(requestKey.lastIndexOf('.') < 0) requestKey += '.png';

			var file:String = Paths.getPath(requestKey, IMAGE);
			// Workers only decode. Access the render cache on the main thread.
			if (!cachedAtStart.exists(file))
			{
				if (#if sys FileSystem.exists(file) || #end OpenFlAssets.exists(file, IMAGE))
				{
					var bitmap = AssetLoader.loadBitmap(file);
					if (bitmap == null) return null;
					mutex.acquire();
					requestedBitmaps.set(file, bitmap);
					mutex.release();
					return bitmap;
				}
				else trace('no such image $key exists');
			}

			mutex.acquire();
			Paths.localTrackedAssets.push(file);
			mutex.release();
			return cachedAtStart.get(file);
		}
		catch(e:haxe.Exception)
		{
			trace('ERROR! fail on preloading image $key');
		}

		return null;
	}
}
