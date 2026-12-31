package backend;

import backend.AssetLoader;
import backend.Song;
import psychlua.ModchartSprite;

typedef StageFile = {
	var directory:String;
	var defaultZoom:Float;
	@:optional var isPixelStage:Null<Bool>;
	var stageUI:String;

	var boyfriend:Array<Dynamic>;
	var girlfriend:Array<Dynamic>;
	var opponent:Array<Dynamic>;
	var hide_girlfriend:Bool;

	var camera_boyfriend:Array<Float>;
	var camera_opponent:Array<Float>;
	var camera_girlfriend:Array<Float>;
	var camera_speed:Null<Float>;

	@:optional var preload:Dynamic;
	@:optional var objects:Array<Dynamic>;
	@:optional var scene3D:String;
	@:optional var perspectiveFloor:Bool;
	@:optional var stageCues:Dynamic;
	@:optional var _editorMeta:Dynamic;
}

enum abstract LoadFilters(Int) from Int from UInt to Int to UInt
{
	var LOW_QUALITY:Int = (1 << 0);
	var HIGH_QUALITY:Int = (1 << 1);

	var STORY_MODE:Int = (1 << 2);
	var FREEPLAY:Int = (1 << 3);
}

class StageData {
	public static function dummy():StageFile
	{
		return {
			directory: "",
			defaultZoom: 0.9,
			stageUI: "normal",

			boyfriend: [770, 100],
			girlfriend: [400, 130],
			opponent: [100, 100],
			hide_girlfriend: false,

			camera_boyfriend: [0, 0],
			camera_opponent: [0, 0],
			camera_girlfriend: [0, 0],
			camera_speed: 1,

			_editorMeta: {
				gf: "gf",
				dad: "dad",
				boyfriend: "bf"
			}
		};
	}

	public static var forceNextDirectory:String = null;
	public static function resolveSongStage(song:SwagSong):String
	{
		if (song.stage != null && StringTools.trim(song.stage).length > 0) return song.stage;
		return vanillaSongStage(Song.resourceFolder(song));
	}

	public static function interfaceStyle(data:StageFile):String
	{
		if (data == null) return 'normal';
		if (data.stageUI != null && StringTools.trim(data.stageUI).length > 0) return StringTools.trim(data.stageUI);
		return data.isPixelStage == true ? 'pixel' : 'normal';
	}

	public static function loadDirectory(SONG:SwagSong) {
		var stage = resolveSongStage(SONG);
		var stageFile:StageFile = getStageFile(stage);
		forceNextDirectory = (stageFile != null) ? stageFile.directory : ''; //preventing crashes
	}

	public static function getStageFile(stage:String):StageFile {
		var data:StageFile = normalize(readStageFile(stage));
		if(backend.codename.CodenameCompat.active && backend.codename.CodenameData.nativeChart(backend.codename.CodenameCompat.chart))
		{
			var lines = backend.codename.CodenameData.list(backend.codename.CodenameCompat.chart.strumLines);
			var hasGF = false;
			for(line in lines) if(backend.codename.CodenameData.number(line.type) == 2 && backend.codename.CodenameData.list(line.characters).length > 0) hasGF = true;
			data.hide_girlfriend = !hasGF;
		}
		return data;
	}

	// Apply the same defaults to JSON, native packs and Codename adapters.
	public static function normalize(parsed:StageFile):StageFile {
		// Preserve authored coordinates component by component. Incomplete
		// stage JSON must not send null/NaN positions into the camera.
		var defaults = dummy();
		parsed.boyfriend = CoordinatePair.read(parsed.boyfriend, defaults.boyfriend[0], defaults.boyfriend[1]);
		parsed.opponent = CoordinatePair.read(parsed.opponent, defaults.opponent[0], defaults.opponent[1]);
		parsed.girlfriend = CoordinatePair.read(parsed.girlfriend, defaults.girlfriend[0], defaults.girlfriend[1]);
		// Read nullable JSON scalars before converting to native Float:
		// C++ does not allow a statically non-null Float == null check.
		var rawZoom:Dynamic = Reflect.field(parsed, 'defaultZoom');
		parsed.defaultZoom = (Std.isOfType(rawZoom, Int) || Std.isOfType(rawZoom, Float))
			&& Math.isFinite(rawZoom) && rawZoom > 0 ? rawZoom : defaults.defaultZoom;
		var rawSpeed:Dynamic = Reflect.field(parsed, 'camera_speed');
		parsed.camera_speed = (Std.isOfType(rawSpeed, Int) || Std.isOfType(rawSpeed, Float))
			&& Math.isFinite(rawSpeed) && rawSpeed >= 0 ? rawSpeed : defaults.camera_speed;
		parsed.camera_boyfriend = CoordinatePair.read(parsed.camera_boyfriend);
		parsed.camera_opponent = CoordinatePair.read(parsed.camera_opponent);
		parsed.camera_girlfriend = CoordinatePair.read(parsed.camera_girlfriend);
		return parsed;
	}

	static function readStageFile(stage:String):StageFile {
		if(backend.codename.CodenameCompat.active)
		{
			var codename = backend.codename.CodenameCompat.stageFile(stage);
			if(codename != null) return codename;
		}
		try
		{
			var adapted = NativeSong.stage(stage);
			if (adapted != null) return cast adapted;
			var path:String = Paths.getPath('stages/' + stage + '.json', TEXT, null, true);
			var rawJson:String = AssetLoader.loadText(path);
			if(rawJson != null && rawJson.length > 0)
			{
				var parsed:StageFile = cast tjson.TJSON.parse(rawJson);
				if(parsed != null)
				{
					return parsed;
				}
			}
		}
		catch (e:Dynamic)
		{
			trace('StageData error on "$stage": $e');
		}
		return dummy();
	}

	public static function vanillaSongStage(songName):String
	{
		var song:String = Std.string(songName).toLowerCase();
		if (StringTools.endsWith(song, '-nightmare')) song = song.substr(0, song.length - '-nightmare'.length);
		if (song == 'stress-(pico-mix)') return 'tankmanBattlefieldErect';
		if (song == 'senpai-(pico-mix)' || song == 'roses-(pico-mix)') return 'schoolPico';
		for (suffix in ['-(pico-mix)', '-(bf-mix)'])
			if (StringTools.endsWith(song, suffix)) song = song.substr(0, song.length - suffix.length);
		var erect:Bool = StringTools.endsWith(song, '-erect');
		if (erect) song = song.substr(0, song.length - '-erect'.length);
		if (erect) switch (song)
		{
			case 'bopeebo' | 'fresh' | 'dad-battle' | 'dadbattle': return 'mainStageErect';
			case 'spookeez' | 'south': return 'spookyMansionErect';
			case 'pico' | 'blammed' | 'philly-nice': return 'phillyTrainErect';
			case 'high' | 'satin-panties': return 'limoRideErect';
			case 'cocoa' | 'eggnog': return 'mallXmasErect';
			case 'senpai' | 'roses': return 'schoolErect';
			case 'thorns': return 'schoolEvilErect';
			case 'ugh', 'stress': return 'tankmanBattlefieldErect';
			case 'darnell': return 'phillyStreetsErect';
			default:
		}
		switch (song)
		{
			case 'spookeez' | 'south' | 'monster':
				return 'spooky';
			case 'pico' | 'blammed' | 'philly' | 'philly-nice':
				return 'philly';
			case 'milf' | 'satin-panties' | 'high':
				return 'limo';
			case 'cocoa' | 'eggnog':
				return 'mall';
			case 'winter-horrorland':
				return 'mallEvil';
			case 'senpai' | 'roses':
				return 'school';
			case 'thorns':
				return 'schoolEvil';
			case 'ugh' | 'guns' | 'stress':
				return 'tank';
			case 'darnell' | 'lit-up' | '2hot':
				return 'phillyStreets';
			case 'blazin':
				return 'phillyBlazin';
			case 'stress-pico','stress-pico-mix':
				return 'tankmanBattlefieldErect';
			case 'spaghetti':
				return 'sserafim';
		}
		return 'stage';
	}

	public static var reservedNames:Array<String> = ['gf', 'gfGroup', 'dad', 'dadGroup', 'boyfriend', 'boyfriendGroup']; //blocks these names from being used on stage editor's name input text
	public static function addObjectsToState(objectList:Array<Dynamic>, gf:FlxSprite, dad:FlxSprite, boyfriend:FlxSprite, ?group:Dynamic = null, ?ignoreFilters:Bool = false)
	{
		var addedObjects:Map<String, FlxSprite> = [];
		for (num => data in objectList)
		{
			if (data == null || data.type == null) continue;
			if (data.name != null && !reservedNames.contains(data.type) && addedObjects.exists(data.name)) continue;

			switch(data.type)
			{
				case 'gf', 'gfGroup':
					if(gf != null)
					{
						gf.ID = num;
						if (group != null) group.add(gf);
						addedObjects.set('gf', gf);
					}
				case 'dad', 'dadGroup':
					if(dad != null)
					{
						dad.ID = num;
						if (group != null) group.add(dad);
						addedObjects.set('dad', dad);
					}
				case 'boyfriend', 'boyfriendGroup':
					if(boyfriend != null)
					{
						boyfriend.ID = num;
						if (group != null) group.add(boyfriend);
						addedObjects.set('boyfriend', boyfriend);
					}

				#if flxanimate
				case 'animatedSprite' if (data.atlasType == 'animate'):
					if (!ignoreFilters && !validateVisibility(data.filters)) continue;
					var atlas = createAnimateProp(data);
					if (atlas == null) continue;
					atlas.ID = num;
					if (group != null) group.add(atlas);
					addedObjects.set(data.name, atlas);
				#end

				case 'square', 'sprite', 'animatedSprite':
					if(!ignoreFilters && !validateVisibility(data.filters)) continue;

					var spr:ModchartSprite = data.codename==true ? new backend.codename.CodenamePaths.CodenameSprite(data.x,data.y) : new ModchartSprite(data.x, data.y);
					spr.ID = num;
					if(data.type != 'square')
					{
						try {
							if(data.type == 'sprite') {
								var graphic = Paths.image(data.image);
								if (graphic == null) throw 'Missing texture';
								spr.loadGraphic(graphic);
							} else {
								var sheet = Paths.getAtlas(data.image);
								if (sheet == null || sheet.frames == null || sheet.frames.length==0) throw 'Missing atlas';
								spr.frames = sheet;
							}
						} catch (error:Dynamic) {
							spr.destroy();
							FlxG.log.warn('Stage layer ' + data.name + ' / ' + Std.string(error));
							continue;
						}

						if(data.type == 'animatedSprite' && data.animations != null)
						{
							var anims:Array<objects.Character.AnimArray> = cast data.animations;
							for (key => anim in anims)
							{
								if(anim.indices == null || anim.indices.length < 1)
									spr.animation.addByPrefix(anim.anim, anim.name, anim.fps, anim.loop);
								else
									spr.animation.addByIndices(anim.anim, anim.name, anim.indices, '', anim.fps, anim.loop);

								if(anim.offsets != null)
									spr.addOffset(anim.anim, anim.offsets[0], anim.offsets[1]);

								if(spr.animation.curAnim == null || data.firstAnimation == anim.anim)
									spr.playAnim(anim.anim, true);
							}
						}
						for (varName in ['antialiasing', 'flipX', 'flipY'])
						{
							var dat:Dynamic = Reflect.getProperty(data, varName);
							if(dat != null) Reflect.setProperty(spr, varName, dat);
						}
						if(!ClientPrefs.data.antialiasing) spr.antialiasing = false;
					}
					else
					{
						spr.makeGraphic(1, 1, FlxColor.WHITE);
						spr.antialiasing = false;
					}

					if(data.scale != null && (data.scale[0] != 1.0 || data.scale[1] != 1.0))
					{
						spr.scale.set(data.scale[0], data.scale[1]);
						if(data.codename!=true || data.codenameUpdateHitbox==true || data.type=='square') spr.updateHitbox();
					}
					var scroll = CoordinatePair.read(data.scroll,1,1);
					spr.scrollFactor.set(scroll[0],scroll[1]);
					spr.color = CoolUtil.colorFromString(data.color);

					for (varName in ['alpha', 'angle'])
					{
						var dat:Dynamic = Reflect.getProperty(data, varName);
						if(dat != null) Reflect.setProperty(spr, varName, dat);
					}

					// updateHitbox can change the offset. Restore the authored animation origin last.
					if (spr.animation.curAnim != null && spr.animOffsets.exists(spr.animation.curAnim.name)) {
						var off = spr.animOffsets.get(spr.animation.curAnim.name);
						spr.offset.set(off[0],off[1]);
					}
					if(data.codename==true) {
						var native:backend.codename.CodenamePaths.CodenameSprite=cast spr;
						native.name=data.name;native.zoomFactor=data.codenameZoomFactor;
						native.beatInterval=data.codenameBeatInterval;native.beatOffset=data.codenameBeatOffset;
						if(data.codenameMode=='onbeat' || data.codenameMode=='beat') for(anim in (cast data.animations:Array<Dynamic>)) native.beatAnims.push(anim.anim);
						for(key in Reflect.fields(data.codenameExtras)) native.extra.set(key,Reflect.field(data.codenameExtras,key));
						native.applyProperties(data.codenameProperties);
					}
					if (group != null) group.add(spr);
					addedObjects.set(data.name, spr);

				default:
					var err = '[Stage .JSON file] Unknown sprite type detected: ${data.type}';
					trace(err);
					FlxG.log.error(err);
			}
		}
		return addedObjects;
	}

	#if flxanimate
	static function createAnimateProp(data:Dynamic):psychlua.ModchartAnimateSprite
	{
		var sprite = new psychlua.ModchartAnimateSprite(data.x, data.y);
		try
		{
			if (!Paths.hasAnimateAtlas(data.image)) throw 'Missing Animate atlas: ' + data.image;
			Paths.loadAnimateAtlas(sprite, data.image);
			var root = sprite.anim.stageInstance.symbol.name;
			var first:String = null;
			for (clip in (cast data.animations:Array<objects.Character.AnimArray>))
			{
				var label = sprite.anim.getFrameLabel(clip.name);
				if (label != null)
				{
					var indices = clip.indices == null || clip.indices.length == 0 ? label.getFrameIndices()
						: [for (index in clip.indices) if (index >= 0 && index < label.duration) label.index + index];
					if (indices.length > 0) sprite.anim.addBySymbolIndices(clip.anim, root, indices, clip.fps, clip.loop);
				}
				else if (sprite.anim.symbolDictionary.exists(clip.name))
				{
					if (clip.indices == null || clip.indices.length == 0)
						sprite.anim.addBySymbol(clip.anim, clip.name, clip.fps, clip.loop);
					else sprite.anim.addBySymbolIndices(clip.anim, clip.name, clip.indices, clip.fps, clip.loop);
				}
				if (sprite.anim.getByName(clip.anim) == null) continue;
				var offsets = CoordinatePair.read(clip.offsets);
				sprite.addOffset(clip.anim, offsets[0], offsets[1]);
				if (first == null || data.firstAnimation == clip.anim) first = clip.anim;
			}
			if (first == null) throw 'No playable animations in stage prop: ' + data.name;
			var scale = CoordinatePair.read(data.scale, 1, 1);
			var scroll = CoordinatePair.read(data.scroll, 1, 1);
			sprite.scale.set(scale[0], scale[1]);
			sprite.scrollFactor.set(scroll[0], scroll[1]);
			sprite.color = CoolUtil.colorFromString(data.color);
			sprite.antialiasing = ClientPrefs.data.antialiasing && data.antialiasing != false;
			sprite.flipX = data.flipX == true;
			sprite.flipY = data.flipY == true;
			if (data.alpha != null) sprite.alpha = data.alpha;
			if (data.angle != null) sprite.angle = data.angle;
			sprite.autoDeactivateOnFinish = false;
			sprite.playAnim(first, true);
			return sprite;
		}
		catch (error:Dynamic)
		{
			FlxG.log.warn('Stage Animate prop "' + data.name + '": ' + Std.string(error));
			sprite.destroy();
			return null;
		}
	}
	#end

	public static function validateVisibility(filters:LoadFilters)
	{
		return StageVisibility.allows(filters, PlayState.isStoryMode, ClientPrefs.data.lowQuality);
	}
}
