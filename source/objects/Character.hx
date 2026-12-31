package objects;

import backend.animation.PsychAnimationController;
import backend.AssetLoader;
import backend.CharacterShadowData;
import backend.CharacterShadowData.CharacterShadowSettings;

import flixel.util.FlxSort;
import flixel.util.FlxDestroyUtil;

import haxe.Json;

import backend.Song;
import states.stages.objects.TankmenBG;

typedef CharacterFile = {
	var animations:Array<AnimArray>;
	var image:String;
	var scale:Float;
	var sing_duration:Float;
	var healthicon:String;

	var position:Array<Float>;
	var camera_position:Array<Float>;

	var flip_x:Bool;
	var no_antialiasing:Bool;
	var healthbar_colors:Array<Int>;
	var vocals_file:String;
	@:optional var _editor_isPlayer:Null<Bool>;
	@:optional var animatedIcon:Bool;
}

typedef AnimArray = {
	var anim:String;
	var name:String;
	var fps:Int;
	var loop:Bool;
	var indices:Array<Int>;
	var offsets:Array<Float>;
	@:optional var atlasPath:String;
	@:optional var atlasAnimType:String;
}

class Character extends backend.codename.CodenameSkewedSprite
{
	/**
	 * In case a character is missing, it will use this on its place
	**/
	public static final DEFAULT_CHARACTER:String = 'bf';

	public var animOffsets:Map<String, Array<Dynamic>>;
	public var debugMode:Bool = false;
	public var extraData:Map<String, Dynamic> = new Map<String, Dynamic>();
	public var extras:Dynamic = {};
	public var name:String = '';
	public function hasAnim(anim:String):Bool return hasAnimation(anim);
	public function getAnimName():String return isAnimationNull() ? '' : getAnimationName();
	@:keep public function getIcon():String return healthIcon;
	@:keep public var iconColor(get,never):FlxColor;
	function get_iconColor():FlxColor return FlxColor.fromRGB(healthColorArray[0],healthColorArray[1],healthColorArray[2]);
	@:keep public var animateAtlas(get,never):Dynamic;
	function get_animateAtlas():Dynamic return #if flxanimate atlas #else null #end;
	public function getCameraPosition():FlxPoint
	{
		var p = backend.codename.CodenameCompat.active && extras.centercam == 'false' ? getPosition() : getGraphicMidpoint();
		p.x += (backend.codename.CodenameCompat.active ? cameraOffset.x : (isPlayer ? -cameraPosition[0] : cameraPosition[0])) + (isPlayer ? -100 : 150);
		p.y += (backend.codename.CodenameCompat.active ? cameraOffset.y : cameraPosition[1]) - 100; return p;
	}
	public function getAnimOffset(anim:String):FlxPoint
	{
		var value = backend.CoordinatePair.read(animOffsets.get(anim));
		return FlxPoint.get(value[0], value[1]);
	}

	public var isPlayer:Bool = false;
	public var curCharacter:String = DEFAULT_CHARACTER;
	public var animatedIcon:Bool = false;

	public var holdTimer:Float = 0;
	public var heyTimer:Float = 0;
	public var specialAnim:Bool = false;
	public var animationNotes:Array<Dynamic> = [];
	public var stunned:Bool = false;
	public var singDuration:Float = 4; //Multiplier of how long a character holds the sing pose
	public var idleSuffix:String = '';
	public var danceIdle:Bool = false; //Character use "danceLeft" and "danceRight" instead of "idle"
	public var skipDance:Bool = false;

	public var healthIcon:String = 'face';
	public var animationsArray:Array<AnimArray> = [];

	public var positionArray:Array<Float> = [0, 0];
	public var cameraPosition:Array<Float> = [0, 0];
	public var cameraOffset:FlxPoint=FlxPoint.get();
	public var healthColorArray:Array<Int> = [255, 0, 0];

	public var missingCharacter:Bool = false;
	public var missingText:FlxText;
	public var hasMissAnimations:Bool = false;
	public var vocalsFile:String = '';

	//Used on Character Editor
	public var imageFile:String = '';
	public var jsonScale:Float = 1;
	public var noAntialiasing:Bool = false;
	public var originalFlipX:Bool = false;
	public var editorIsPlayer:Null<Bool> = null;
	public var shadowSettings:CharacterShadowSettings = CharacterShadowData.defaults();
	var shadowSprite:CharacterShadow;

	var editorPack:Bool = false;
	var gfRole:Bool = false;
	public function new(x:Float, y:Float, ?character:String = 'bf', ?isPlayer:Bool = false, editorPack:Bool = false, gfRole:Bool = false)
	{
		super(x, y);

		animation = new PsychAnimationController(this);

		animOffsets = new Map<String, Array<Dynamic>>();
		this.isPlayer = isPlayer;
		this.editorPack = editorPack;
		this.gfRole = gfRole;
		changeCharacter(character);
		
		switch(curCharacter)
		{
			case 'pico-speaker':
				skipDance = true;
				loadMappedAnims();
				playAnim("shoot1");
			case 'pico-blazin', 'darnell-blazin':
				skipDance = true;
		}
	}

	public function changeCharacter(character:String)
	{
		animationsArray = [];
		animOffsets = [];
		authoredDanceEvery = 0;
		missingCharacter = false;
		missingText = FlxDestroyUtil.destroy(missingText);
		curCharacter = character;
		name = character;
		var codename = backend.codename.CodenameCompat.characterFile(character);
		if(codename != null)
		{
			loadCharacterFile(codename);
			extras = codename.codenameExtras;
			if(codename.codenameInterval > 0) danceEveryNumBeats = codename.codenameInterval;
		}
		else
		{
		var characterPath:String = 'characters/$character.json';

		var nativePath = editorPack ? backend.NativeSong.editorJSON('characters',character)
			: backend.NativeSong.localJSON('characters',character);
		var path:String = nativePath != null ? nativePath : Paths.getPath(characterPath, TEXT);
		if (!AssetLoader.exists(path, TEXT))
		{
			path = Paths.getSharedPath('characters/' + DEFAULT_CHARACTER + '.json'); //If a character couldn't be found, change him to BF just to prevent a crash
			missingCharacter = true;
			missingText = new FlxText(0, 0, 300, 'ERROR:\n$character.json', 16);
			missingText.alignment = CENTER;
		}

		try
		{
			var rawJson:String = AssetLoader.loadText(path);
			if(rawJson == null || rawJson.length == 0)
				throw 'Missing character file: $path';
			var parsed:Dynamic = Json.parse(Paths.stripBOM(rawJson));
			if (nativePath != null) {
				try parsed = backend.NativeSong.character(parsed,character,isPlayer,editorPack,gfRole)
				catch (error:Dynamic) trace('[V-Slice] Character conversion failed: ' + Std.string(error));
			}
			loadCharacterFile(parsed);
		}
		catch(e:Dynamic)
		{
			trace('Error loading character file of "$character": $e');
		}
		}

		skipDance = false;
		hasMissAnimations = hasAnimation('singLEFTmiss') || hasAnimation('singDOWNmiss') || hasAnimation('singUPmiss') || hasAnimation('singRIGHTmiss');
		recalculateDanceIdle();
		if (authoredDanceEvery > 0) danceEveryNumBeats = authoredDanceEvery;
		dance();
	}

	public function loadCharacterFile(json:Dynamic)
	{
		authoredDanceEvery = serein.timing.DanceBeat.interval(json.sereinDanceEvery != null ? json.sereinDanceEvery : json.danceEvery);
		shadowSettings = CharacterShadowData.read(json);

		var isVSlice:Bool = (json.assetPath != null) || (json.animations != null && json.animations.length > 0 && json.animations[0].prefix != null);
		
		if (isVSlice)
		{
			trace('V-Slice character JSON detected and converted');

			if (json.assetPath != null) 
			{
				var cleanPath:String = json.assetPath;
				if (cleanPath.startsWith("shared:"))
					cleanPath = cleanPath.substring(7);
					
				json.image = cleanPath;
			}
			
			if (json.flipX != null) json.flip_x = json.flipX;
			if (json.cameraOffsets != null) json.camera_position = json.cameraOffsets;
			if (json.singTime != null) json.sing_duration = json.singTime;
			if (json.isPixel != null) json.no_antialiasing = json.isPixel;
			
			if (json.healthIcon != null && json.healthIcon.id != null) 
				json.healthicon = json.healthIcon.id;
			
			if (json.offsets != null) json.position = json.offsets;

			if (json.animations != null)
			{
				var anims:Array<Dynamic> = (json.animations : Array<Dynamic>);
				var newAnims:Array<Dynamic> = new Array<Dynamic>();
				
				for (a in anims)
				{
					var na:Dynamic = {
						anim: (a.name != null && a.name != '') ? a.name : (a.anim != null ? a.anim : ''),
						name: (a.prefix != null && a.prefix != '') ? a.prefix : (a.animation != null ? a.animation : ''),
						fps: (a.frameRate != null) ? a.frameRate : (a.fps != null ? a.fps : 24),
						loop: (a.looped != null) ? a.looped : (a.loop != null ? a.loop : false),
						indices: (a.frameIndices != null) ? a.frameIndices : (a.indices != null ? a.indices : []),
						atlasPath: a.assetPath,
						atlasAnimType: a.animType != null ? a.animType : 'framelabel',
						offsets: (a.offsets != null) ? a.offsets : [0, 0]
					};
					
					newAnims.push(na);
				}
				json.animations = newAnims;
			}
		}

		scale.set(1, 1);
		updateHitbox();
		imageFile = json.image;
		animationsArray = json.animations == null ? [] : json.animations;
		animOffsets.clear();
		reloadCharacterArt();
		jsonScale = (Std.isOfType(json.scale, Int) || Std.isOfType(json.scale, Float))
			&& Math.isFinite(json.scale) && json.scale > 0 ? json.scale : 1;
		if(jsonScale != 1) {
			scale.set(jsonScale, jsonScale);
			updateHitbox();
		}

		// positioning
		positionArray = backend.CoordinatePair.read(json.position);
		cameraPosition = backend.CoordinatePair.read(json.camera_position);
		cameraOffset.set(cameraPosition[0],cameraPosition[1]);

		// data
		healthIcon = json.healthicon;
		singDuration = (Std.isOfType(json.sing_duration, Int) || Std.isOfType(json.sing_duration, Float))
			&& Math.isFinite(json.sing_duration) && json.sing_duration >= 0 ? json.sing_duration : 4;
		flipX = ((json.flip_x == true) != isPlayer);
		healthColorArray = (json.healthbar_colors != null && json.healthbar_colors.length > 2) ? json.healthbar_colors : [161, 161, 161];
		vocalsFile = json.vocals_file != null ? json.vocals_file : '';
		animatedIcon = (json.animatedIcon == true);
		originalFlipX = (json.flip_x == true);
		editorIsPlayer = json._editor_isPlayer;		// antialiasing
		noAntialiasing = (json.no_antialiasing == true);
		antialiasing = ClientPrefs.data.antialiasing ? !noAntialiasing : false;

		#if flxanimate
		if(isAnimateAtlas) copyAtlasValues();
		#end
	}

	public function reloadCharacterArt():Void
	{
		frames = null;
		sparrowAtlasPath = null;
		_lastPlayedAnimation = null;
		var primaryPath = animationAtlasPath(null);
		#if flxanimate
		clearCharacterAtlases();
		if (hasAnimateArt(primaryPath))
			atlas = loadCharacterAtlas(primaryPath);
		else
		#end
			loadSparrowArt(primaryPath);
		for (definition in animationsArray)
		{
			if (definition == null) continue;
			animOffsets.remove(definition.anim);
			registerAnimation(definition);
		}
	}

	public function animationAtlasPath(definition:Null<AnimArray>):String
	{
		var path = definition == null ? null : definition.atlasPath;
		if (path == null || path.trim() == '') path = imageFile;
		if (path == null) return '';
		return [for (key in path.split(',')) {
			var trimmed = key.trim();
			trimmed.startsWith('shared:') ? trimmed.substring(7) : trimmed;
		}].join(',');
	}

	var sparrowAtlasPath:String;

	function loadSparrowArt(path:String):Bool
	{
		if (path == '') return false;
		if (sparrowAtlasPath != null) return path == sparrowAtlasPath;
		try
		{
			var sheet = Paths.getMultiAtlas(path.split(','));
			if (sheet == null || sheet.numFrames == 0) return false;
			frames = sheet;
			sparrowAtlasPath = path;
			return true;
		}
		catch (error:Dynamic)
		{
			FlxG.log.warn('Could not load sprite sheet $path: $error');
			return false;
		}
	}

	public function registerAnimation(definition:AnimArray):Bool
	{
		if (definition == null || definition.anim == null || definition.name == null) return false;
		var name = definition.anim;
		var path = animationAtlasPath(definition);
		#if flxanimate
		if (hasAnimateArt(path))
		{
			var selected = loadCharacterAtlas(path);
			if (selected == null || !registerAnimateAnimation(selected, definition, name))
			{
				FlxG.log.warn('Animation not found in $path: $name');
				return false;
			}
			if (animationAtlases.get(name) != selected) removeAnimateAnimation(name);
			animationAtlases.set(name, selected);
			animation.remove(name);
		}
		else
		#end
		{
			var hadSparrowArt = sparrowAtlasPath != null;
			var scopedSheet = hadSparrowArt && path != sparrowAtlasPath && sparrowAtlasPath.split(',').contains(path);
			if (!scopedSheet && !loadSparrowArt(path))
			{
				FlxG.log.warn('Sprite sheet unavailable for animation $name: $path');
				return false;
			}
			var previous = animation.getByName(name);
			var indices = definition.indices;
			if (scopedSheet)
				registerSparrowSheetAnimation(path, definition);
			else if (indices != null && indices.length > 0)
				addIndexedFrames(this, definition);
			else
				animation.addByPrefix(name, definition.name, definition.fps, definition.loop);
			var registered = animation.getByName(name);
			if (registered == null || registered == previous)
			{
				if (!hadSparrowArt)
				{
					frames = null;
					sparrowAtlasPath = null;
				}
				return false;
			}
			#if flxanimate
			removeAnimateAnimation(name);
			#end
		}
		var authored = backend.CoordinatePair.read(definition.offsets);
		addOffset(name, authored[0], authored[1]);
		return true;
	}

	/** Some exports number frames from 1, retain ".png", or insert a space
	 * after the prefix. Resolve literal frame numbers without changing the
	 * authored order or repeated hold frames. Keep Flixel's fallback for mods. */
	static function addIndexedFrames(sprite:FlxSprite, definition:AnimArray):Void
	{
		var prefix = definition.name;
		var suffix = ~/^\s*([0-9]+)(?:\.png)?$/i;
		var numbers:Map<Int, Int> = [];
		var duplicate = false;
		for (position => frame in sprite.frames.frames)
		{
			if (frame == null || frame.name == null || !StringTools.startsWith(frame.name, prefix)
				|| !suffix.match(frame.name.substr(prefix.length))) continue;
			var index = Std.parseInt(suffix.matched(1));
			if (index == null) continue;
			if (numbers.exists(index)) { duplicate = true; break; }
			numbers.set(index, position);
		}
		if (!duplicate)
		{
			var sequence:Array<Int> = [];
			for (index in definition.indices)
			{
				if (!numbers.exists(index)) break;
				sequence.push(numbers.get(index));
			}
			if (sequence.length == definition.indices.length)
			{
				sprite.animation.add(definition.anim, sequence, definition.fps, definition.loop);
				return;
			}
		}
		sprite.animation.addByIndices(definition.anim, prefix, definition.indices, '', definition.fps, definition.loop);
	}

	function registerSparrowSheetAnimation(path:String, definition:AnimArray):Void
	{
		var sheet = Paths.getAtlas(path);
		if (sheet == null || sheet.numFrames == 0) return;
		// Resolve prefixes on the requested sheet before indexing the combined frames.
		var preview = new FlxSprite();
		preview.frames = sheet;
		if (definition.indices != null && definition.indices.length > 0)
			addIndexedFrames(preview, definition);
		else
			preview.animation.addByPrefix(definition.anim, definition.name, definition.fps, definition.loop);
		var clip = preview.animation.getByName(definition.anim);
		var combined = clip == null ? [] : [for (index in clip.frames) frames.frames.indexOf(sheet.frames[index])];
		preview.destroy();
		if (combined.length > 0 && !combined.contains(-1)) animation.add(definition.anim, combined, definition.fps, definition.loop);
	}

	public function removeRegisteredAnimation(name:String):Void
	{
		#if flxanimate
		removeAnimateAnimation(name);
		#end
		animation.remove(name);
		animOffsets.remove(name);
	}

	#if flxanimate
	function removeAnimateAnimation(name:String):Void
	{
		var selected = animationAtlases.get(name);
		if (selected != null) @:privateAccess selected.anim.animsMap.remove(name);
		animationAtlases.remove(name);
	}

	static function hasAnimateArt(path:String):Bool
	{
		return path != '' && AssetLoader.exists(Paths.getPath('images/$path/Animation.json', TEXT), TEXT);
	}

	function loadCharacterAtlas(path:String):FlxAnimate
	{
		var loaded = characterAtlases.get(path);
		if (loaded != null) return loaded;
		loaded = new FlxAnimate();
		loaded.showPivot = false;
		try
		{
			if (mouth == null && !editorPack && (curCharacter == 'sserafim-sakura' || curCharacter == 'sserafim-yunjin')) {
				try mouth = DinerMouth.attach(curCharacter,path,loaded) catch (error:Dynamic) {
					FlxG.log.warn('Using default mouth for $curCharacter: $error');
					loaded.destroy();
					loaded = new FlxAnimate();
					loaded.showPivot = false;
				}
				if (mouth == null) Paths.loadAnimateAtlas(loaded,path);
			} else Paths.loadAnimateAtlas(loaded, path);
			characterAtlases.set(path, loaded);
			return loaded;
		}
		catch (error:Dynamic)
		{
			loaded.destroy();
			FlxG.log.warn('Could not load atlas $path: $error');
			return null;
		}
	}

	public static function registerAnimateAnimation(target:FlxAnimate, definition:AnimArray, name:String):Bool
	{
		var controller = target.anim;
		var previous = controller.getByName(name);
		var indices = definition.indices;
		if (definition.atlasAnimType == 'framelabel')
		{
			var rootName = controller.stageInstance.symbol.name;
			var root = controller.symbolDictionary.get(rootName);
			var label = root == null ? null : root.getFrameLabel(definition.name);
			if (label == null) return false;
			var frames = label.getFrameIndices();
			if (indices != null && indices.length > 0)
				frames = [for (index in indices) if (index >= 0 && index < frames.length) frames[index]];
			if (frames.length == 0) return false;
			controller.addBySymbolIndices(name, rootName, frames, definition.fps, definition.loop);
		}
		else if (indices != null && indices.length > 0)
			controller.addBySymbolIndices(name, definition.name, indices, definition.fps, definition.loop);
		else
			controller.addBySymbol(name, definition.name, definition.fps, definition.loop);
		var registered = controller.getByName(name);
		return registered != null && registered != previous;
	}
	#end

	override function update(elapsed:Float)
	{
		if(isAnimateAtlas) atlas.update(elapsed);

		if(debugMode || (!isAnimateAtlas && animation.curAnim == null) || (isAnimateAtlas && (atlas.anim.curInstance == null || atlas.anim.curSymbol == null)))
		{
			super.update(elapsed);
			return;
		}

		if(heyTimer > 0)
		{
			var rate:Float = (PlayState.instance != null ? PlayState.instance.playbackRate : 1.0);
			heyTimer -= elapsed * rate;
			if(heyTimer <= 0)
			{
				var anim:String = getAnimationName();
				if(specialAnim && (anim == 'hey' || anim == 'cheer'))
				{
					specialAnim = false;
					dance();
				}
				heyTimer = 0;
			}
		}
		else if(specialAnim && isAnimationFinished())
		{
			specialAnim = false;
			dance();
		}
		else if (getAnimationName().endsWith('miss') && isAnimationFinished())
		{
			dance();
			finishAnimation();
		}

		switch(curCharacter)
		{
			case 'pico-speaker':
				if(animationNotes.length > 0 && Conductor.songPosition > animationNotes[0][0])
				{
					var noteData:Int = 1;
					if(animationNotes[0][1] > 2) noteData = 3;

					noteData += FlxG.random.int(0, 1);
					playAnim('shoot' + noteData, true);
					animationNotes.shift();
				}
				if(isAnimationFinished()) replayAnimationTail();
		}

		if (getAnimationName().startsWith('sing')) holdTimer += elapsed;
		else if(isPlayer) holdTimer = 0;

		if (!isPlayer && holdTimer >= Conductor.stepCrochet * (0.0011 #if FLX_PITCH / (FlxG.sound.music != null ? FlxG.sound.music.pitch : 1) #end) * singDuration)
		{
			dance();
			holdTimer = 0;
		}

		var name:String = getAnimationName();
		if(isAnimationFinished() && hasAnimation('$name-loop'))
			playAnim('$name-loop');

		super.update(elapsed);
	}

	inline public function isAnimationNull():Bool
	{
		return !isAnimateAtlas ? (animation.curAnim == null) : (atlas.anim.curInstance == null || atlas.anim.curSymbol == null);
	}

	var _lastPlayedAnimation:String;
	inline public function getAnimationName():String
	{
		if (!isAnimateAtlas && animation.curAnim != null) return animation.curAnim.name;
		return _lastPlayedAnimation == null ? '' : _lastPlayedAnimation;
	}

	public function isAnimationFinished():Bool
	{
		if(isAnimationNull()) return false;
		return !isAnimateAtlas ? animation.curAnim.finished : atlas.anim.finished;
	}

	/** Both Sparrow and Animate characters can replay their final few frames. */
	public function replayAnimationTail(frameCount:Int = 3):Void
	{
		if(isAnimationNull()) return;
		var length = isAnimateAtlas ? atlas.anim.length : animation.curAnim.numFrames;
		if (length <= 0 || frameCount <= 0) return;
		playAnim(getAnimationName(), true, false, Std.int(Math.max(0, length - frameCount)));
	}

	public function finishAnimation():Void
	{
		if(isAnimationNull()) return;

		if(!isAnimateAtlas) animation.curAnim.finish();
		else atlas.anim.curFrame = atlas.anim.length - 1;
	}

	public function hasAnimation(anim:String):Bool
	{
		return animOffsets.exists(anim);
	}

	public var animPaused(get, set):Bool;
	private function get_animPaused():Bool
	{
		if(isAnimationNull()) return false;
		return !isAnimateAtlas ? animation.curAnim.paused : !atlas.anim.isPlaying;
	}
	private function set_animPaused(value:Bool):Bool
	{
		if(isAnimationNull()) return value;
		if(!isAnimateAtlas) animation.curAnim.paused = value;
		else
		{
			if(value) atlas.pauseAnimation();
			else atlas.resumeAnimation();
		}

		return value;
	}

	public var danced:Bool = false;

	/**
	 * FOR GF DANCING SHIT
	 */
	public function dance()
	{
		#if HSCRIPT_ALLOWED
		if(backend.codename.CodenameCompat.active) {
			var event=new backend.codename.CodenameScript.CodenameEvent();
			backend.codename.CodenameScripting.characterEvent(this,'onDance',event);
			if(event.cancelled) return;
		}
		#end
		if (!debugMode && !skipDance && !specialAnim)
		{
			if(danceIdle)
			{
				danced = !danced;

				if (danced)
					playAnim('danceRight' + idleSuffix);
				else
					playAnim('danceLeft' + idleSuffix);
			}
			else if(hasAnimation('idle' + idleSuffix))
				playAnim('idle' + idleSuffix);
		}
	}

	public function playAnim(AnimName:String, Force:Bool = false, Reversed:Bool = false, Frame:Int = 0):Void
	{
		if (AnimName == null || AnimName.length == 0) return;
		if (Frame < 0) Frame = 0;
		#if flxanimate
		var next = animationAtlases.get(AnimName);
		// An Animate script may register animations directly on the active controller.
		if (next == null && animation.getByName(AnimName) == null && atlas != null && atlas.anim.getByName(AnimName) != null)
			next = atlas;
		if (next == null && animation.getByName(AnimName) == null) return;
		Force = Force || next != atlas;
		atlas = next;
		if (atlas != null)
		{
			atlas.anim.play(AnimName, Force, Reversed, Frame);
			atlas.update(0);
		}
		else
		#end
		{
			var clip = animation.getByName(AnimName);
			if (clip == null || clip.numFrames <= 0) return;
			animation.play(AnimName, Force, Reversed, Frame >= clip.numFrames ? clip.numFrames - 1 : Frame);
		}
		specialAnim = false;
		_lastPlayedAnimation = AnimName;

		// Script-added clips without an offset must not inherit the previous pose.
		var daOffset = animOffsets.get(AnimName);
		if (daOffset != null && daOffset.length >= 2 && Std.isOfType(daOffset[0], Float) && Std.isOfType(daOffset[1], Float)
			&& Math.isFinite(daOffset[0]) && Math.isFinite(daOffset[1]))
			offset.set(daOffset[0], daOffset[1]);
		else if (daOffset == null) offset.set(0, 0);
		else {
			var safe = backend.CoordinatePair.read(daOffset);
			offset.set(safe[0], safe[1]);
		}

		if (curCharacter.startsWith('gf-') || curCharacter == 'gf')
		{
			if (AnimName == 'singLEFT')
				danced = true;

			else if (AnimName == 'singRIGHT')
				danced = false;

			if (AnimName == 'singUP' || AnimName == 'singDOWN')
				danced = !danced;
		}
	}

	function loadMappedAnims():Void
	{
		try
		{
			var songData:SwagSong = Song.getChart('picospeaker', Paths.formatToSongPath(Song.loadedSongName));
			if(songData != null)
				for (section in songData.notes)
					for (songNotes in section.sectionNotes)
						animationNotes.push(songNotes);

			TankmenBG.animationNotes = animationNotes;
			animationNotes.sort(sortAnims);
		}
		catch(e:Dynamic) {}
	}

	function sortAnims(Obj1:Array<Dynamic>, Obj2:Array<Dynamic>):Int
	{
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1[0], Obj2[0]);
	}

	public var authoredDanceEvery(default,null):Int = 0;
	public var danceEveryNumBeats:Int = 2;
	private var settingCharacterUp:Bool = true;
	public function recalculateDanceIdle() {
		var lastDanceIdle:Bool = danceIdle;
		danceIdle = (hasAnimation('danceLeft' + idleSuffix) && hasAnimation('danceRight' + idleSuffix));

		if(settingCharacterUp)
		{
			danceEveryNumBeats = (danceIdle ? 1 : 2);
		}
		else if(lastDanceIdle != danceIdle)
		{
			var calc:Float = danceEveryNumBeats;
			if(danceIdle)
				calc /= 2;
			else
				calc *= 2;

			danceEveryNumBeats = Math.round(Math.max(calc, 1));
		}
		settingCharacterUp = false;
	}

	public function addOffset(name:String, x:Float = 0, y:Float = 0)
	{
		animOffsets[name] = [x, y];
	}

	public function quickAnimAdd(name:String, anim:String)
	{
		animation.addByPrefix(name, anim, 24, false);
	}

	// Atlas support
	// special thanks ne_eo for the references, you're the goat!!
	public var isAnimateAtlas(get, never):Bool;
	inline function get_isAnimateAtlas():Bool return #if flxanimate atlas != null #else false #end;
	#if flxanimate
	public var atlas:FlxAnimate;
	public var mouth(default,null):DinerMouth;
	var mouthFailed = false;
	var characterAtlases:Map<String,FlxAnimate>=new Map();
	var animationAtlases:Map<String,FlxAnimate>=new Map();
	function clearCharacterAtlases():Void {
		var disposed:Array<FlxAnimate>=[];
		for(item in characterAtlases)if(item!=null&&!disposed.contains(item)){disposed.push(item);item.destroy();}
		if(atlas!=null&&!disposed.contains(atlas))atlas.destroy();
		if (mouth != null) { mouth.dispose(); mouth = null; }
		mouthFailed = false;
		atlas=null;characterAtlases.clear();animationAtlases.clear();
	}
	#end
	public override function draw()
	{
		var lastAlpha:Float = alpha;
		var lastColor:FlxColor = color;
		if(missingCharacter)
		{
			alpha *= 0.6;
			color = FlxColor.BLACK;
		}

		#if flxanimate
		if(isAnimateAtlas)
		{
			if(atlas != null && atlas.anim != null && atlas.anim.curInstance != null)
			{
				if (mouth != null && !mouthFailed) {
					try mouth.sample(Conductor.songPosition-Conductor.offset,getAnimName()) catch (error:Dynamic) {
						mouthFailed = true;
						FlxG.log.warn('Mouth timeline stopped for $curCharacter: $error');
					}
				}
				copyAtlasValues();
				if(shadowSettings.enabled) atlas.drawShadow(shadowSettings);
				atlas.draw();
				alpha = lastAlpha;
				color = lastColor;
				if(missingCharacter && visible)
				{
					missingText.x = getMidpoint().x - 150;
					missingText.y = getMidpoint().y - 10;
					missingText.draw();
				}
			}
			else {
				alpha = lastAlpha;
				color = lastColor;
			}
			return;
		}
		#end
		if(shadowSettings.enabled && frame != null)
		{
			if(shadowSprite == null) shadowSprite = new CharacterShadow();
			shadowSprite.syncFrom(this, shadowSettings);
			shadowSprite.draw();
		}
		super.draw();
		if(missingCharacter && visible)
		{
			alpha = lastAlpha;
			color = lastColor;
			missingText.x = getMidpoint().x - 150;
			missingText.y = getMidpoint().y - 10;
			missingText.draw();
		}
	}

	#if flxanimate
	public function copyAtlasValues()
	{
		@:privateAccess
		{
			atlas.cameras = cameras;
			atlas.scrollFactor.copyFrom(scrollFactor);
			atlas.scale.copyFrom(scale);
			atlas.offset.copyFrom(offset);
			atlas.origin.copyFrom(origin);
			atlas.x = x;
			atlas.y = y;
			atlas.angle = angle;
			atlas.alpha = alpha;
			atlas.visible = visible;
			atlas.flipX = flipX;
			atlas.flipY = flipY;
			atlas.shader = shader;
			atlas.antialiasing = antialiasing;
			atlas.colorTransform = colorTransform;
			atlas.color = color;
		}
	}
	#end

	public override function destroy()
	{
		if(cameraOffset!=null) {cameraOffset.put();cameraOffset=null;}
		shadowSprite = FlxDestroyUtil.destroy(shadowSprite);
		missingText = FlxDestroyUtil.destroy(missingText);
		#if flxanimate
		clearCharacterAtlases();
		#end
		super.destroy();
	}
}
