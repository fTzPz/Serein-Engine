package backend;

import backend.AssetLoader;
import openfl.utils.AssetType;
import haxe.Json;

typedef WeekFile =
{
	// JSON variables
	var songs:Array<Dynamic>;
	var weekCharacters:Array<String>;
	var weekBackground:String;
	var weekBefore:String;
	var storyName:String;
	var weekName:String;
	var startUnlocked:Bool;
	var hiddenUntilUnlocked:Bool;
	var hideStoryMode:Bool;
	var hideFreeplay:Bool;
	var difficulties:String;
	@:optional var storySongVariants:Dynamic;
}

class WeekData {
	public static var weeksLoaded:Map<String, WeekData> = new Map<String, WeekData>();
	public static var weeksList:Array<String> = [];
	static var weekFileCache:Map<String, WeekFile> = new Map();
	public var folder:String = '';

	// JSON variables
	public var songs:Array<Dynamic>;
	public var weekCharacters:Array<String>;
	public var weekBackground:String;
	public var weekBefore:String;
	public var storyName:String;
	public var weekName:String;
	public var startUnlocked:Bool;
	public var hiddenUntilUnlocked:Bool;
	public var hideStoryMode:Bool;
	public var hideFreeplay:Bool;
	public var difficulties:String;
	var storySongVariants:Dynamic;

	public var fileName:String;

	public static function createWeekFile():WeekFile {
		var weekFile:WeekFile = {
			songs: [["Bopeebo", "face", [146, 113, 253]], ["Fresh", "face", [146, 113, 253]], ["Dad Battle", "face", [146, 113, 253]]],
			#if BASE_GAME_FILES
			weekCharacters: ['dad', 'bf', 'gf'],
			#else
			weekCharacters: ['bf', 'bf', 'gf'],
			#end
			weekBackground: 'stage',
			weekBefore: 'tutorial',
			storyName: 'Your New Week',
			weekName: 'Custom Week',
			startUnlocked: true,
			hiddenUntilUnlocked: false,
			hideStoryMode: false,
			hideFreeplay: false,
			difficulties: ''
		};
		return weekFile;
	}

	// HELP: Is there any way to convert a WeekFile to WeekData without having to put all variables there manually? I'm kind of a noob in haxe lmao
	public function new(weekFile:WeekFile, fileName:String) {
		var raw:Dynamic=weekFile==null ? {} : weekFile;
		var defaults:Dynamic=createWeekFile();
		for(field in Reflect.fields(defaults)) {
			var fallback:Dynamic=Reflect.field(defaults,field);
			var value:Dynamic=Reflect.field(raw,field);
			if(value==null || !Type.enumEq(Type.typeof(value), Type.typeof(fallback))) value=fallback;
			Reflect.setField(this,field,value);
		}
		weekBefore=Std.isOfType(raw.weekBefore,String) ? raw.weekBefore : '';
		weekCharacters=[];
		var characters:Array<Dynamic>=Std.isOfType(raw.weekCharacters,Array) ? raw.weekCharacters : [];
		for(i in 0...3) weekCharacters.push(Std.isOfType(characters[i],String) ? characters[i] : defaults.weekCharacters[i]);
		songs=[];
		var rows:Array<Dynamic>=Std.isOfType(raw.songs,Array) ? raw.songs : [];
		for(row in rows) {
			var data:Array<Dynamic>=Std.isOfType(row,String) ? [row] : Std.isOfType(row,Array) ? row : [];
			if(data.length==0 || !Std.isOfType(data[0],String) || StringTools.trim(data[0]).length==0) continue;
			var icon:String=Std.isOfType(data[1],String) && data[1].length>0 ? data[1] : 'face';
			var rgb:Array<Int>=[146,113,253];
			if(Std.isOfType(data[2],Array)) for(i in 0...3) {
				var value=Std.parseFloat(Std.string(data[2][i]));
				if(Math.isFinite(value)) rgb[i]=Std.int(Math.max(0,Math.min(255,value)));
			}
			songs.push([data[0],icon,rgb]);
		}
		this.fileName=fileName;
		storySongVariants = raw.storySongVariants;
	}

	/** Resolve imported mixes once before entering gameplay, preserving the order of the week. */
	public function storyPlaylist(difficulty:String):Array<String>
	{
		return [for (entry in songs) {
			var song:String = entry[0];
			var variants = Reflect.isObject(storySongVariants) ? Reflect.field(storySongVariants, song) : null;
			var target = Reflect.isObject(variants) ? Reflect.field(variants, difficulty) : null;
			Std.isOfType(target, String) && ~/^[a-z0-9_-]+$/.match(target) ? (cast target : String) : song;
		}];
	}

	public function remainingStoryPlaylist(playlist:Array<String>, difficulty:String, nextDifficulty:String):Null<Array<String>>
	{
		if (storySongVariants == null || playlist.length == 0 || playlist.length > songs.length) return null;

		var start = songs.length - playlist.length;
		var current = storyPlaylist(difficulty);
		for (i in 0...playlist.length)
			if (playlist[i] != current[start + i]) return null;

		return storyPlaylist(nextDifficulty).slice(start);
	}

	// Null requests all weeks (for tools/editors). A non-null default would
	// replace an explicitly passed null on Haxe targets and lose that mode.
	public static function reloadWeekFiles(isStoryMode:Null<Bool> = null)
	{
		weeksList = [];
		weeksLoaded.clear();
		#if MODS_ALLOWED
		var directories:Array<String> = [Paths.mods(), Paths.getSharedPath()];
		var owners = ['', ''];
		var originalLength:Int = directories.length;

		for (campaign in Paths.getInstalledCampaigns()) {
			var directory = Paths.mods(campaign + '/weeks/');
			for (id in CoolUtil.coolTextFile(directory + 'weekList.txt')) {
				if (id == null || !StringTools.startsWith(id, campaign + '-') || !~/^[a-zA-Z0-9_-]+$/.match(id)) continue;
				addWeek(id, directory + id + '.json', campaign, isStoryMode);
			}
		}
		var importedCampaign = weeksList.length > 0 && isStoryMode != null;

		for (mod in Mods.parseList().enabled)
		{
			directories.push(Paths.mods(mod + '/'));
			owners.push(mod);
		}
		#else
		var directories:Array<String> = [Paths.getSharedPath()];
		var owners = [''];
		#end

		var builtInOrder = CoolUtil.coolTextFile(Paths.getSharedPath('weeks/weekList.txt'));
		for (id in builtInOrder) {
			if (id == null || id.length == 0) continue;
			for (j in 0...directories.length) {
				#if MODS_ALLOWED
				if (importedCampaign && j < originalLength) continue;
				#end
				addWeek(id, directories[j] + 'weeks/' + id + '.json', owners[j], isStoryMode);
			}
		}

		#if MODS_ALLOWED
		for (i in 0...directories.length) {
			if (importedCampaign && directories[i] == Paths.getSharedPath()) continue;
			var directory:String = resolveWeekPath(directories[i] + 'weeks/');
			if(Paths.safeModIsDirectory(directory)) {
				var listOfWeeks:Array<String> = CoolUtil.coolTextFile(directory + 'weekList.txt');
				for (daWeek in listOfWeeks)
				{
					if(daWeek == null || daWeek.length == 0) continue;
					var path:String = directory + daWeek + '.json';
					if(AssetLoader.exists(resolveWeekPath(path), TEXT))
					{
						addWeek(daWeek, path, owners[i], isStoryMode);
					}
				}

				for (file in Paths.readDirectory(directory))
				{
					var path = haxe.io.Path.join([directory, file]);
					if (!Paths.safeModIsDirectory(path) && file.toLowerCase().endsWith('.json'))
					{
						addWeek(file.substr(0, file.length - 5), path, owners[i], isStoryMode);
					}
				}
			}
		}
		#end
	}

	private static function addWeek(weekToCheck:String, path:String, owner:String, isStoryMode:Null<Bool>)
	{
		if(!weeksLoaded.exists(weekToCheck))
		{
			var week:WeekFile = getWeekFile(path);
			if(week != null)
			{
				var weekFile:WeekData = new WeekData(week, weekToCheck);
				weekFile.folder = owner;
				if(isStoryMode == null || (isStoryMode && !weekFile.hideStoryMode) || (!isStoryMode && !weekFile.hideFreeplay))
				{
					weeksLoaded.set(weekToCheck, weekFile);
					weeksList.push(weekToCheck);
				}
			}
		}
	}

	private static function resolveWeekPath(path:String):String {
        #if MODS_ALLOWED
        if(path != null && !FileSystem.exists(path)) {
            var resolved = StringTools.startsWith(path,'/') ? AssetFile.find('/',path.substr(1)) : AssetFile.find('.',path);
            if(resolved != null) return resolved;
        }
        #end
        return path;
    }
    private static function getWeekFile(path:String):WeekFile {
        if(weekFileCache.exists(path)) return weekFileCache.get(path);
        try {
            var rawJson=AssetLoader.loadText(resolveWeekPath(path));
            if(rawJson!=null && rawJson.length>0) {
                var raw:Dynamic=tjson.TJSON.parse(rawJson);
                var normalized=new WeekData(cast raw,'');
                if(normalized.songs.length>0) {weekFileCache.set(path,cast normalized);return cast normalized;}
                Startup.mark('Ignoring week with no usable songs: '+path);
            }
        } catch(e:Dynamic) {Startup.mark('Ignoring unreadable week '+path+': '+Std.string(e));}
        return null;
    }

	public static function clearCache():Void
	{
		weekFileCache.clear();
	}

	//   FUNCTIONS YOU WILL PROBABLY NEVER NEED TO USE

	//To use on PlayState.hx or Highscore stuff
	public static function getWeekFileName():String {
		return weeksList[PlayState.storyWeek];
	}

	//Used on LoadingState, nothing really too relevant
	public static function getCurrentWeek():WeekData {
		return weeksLoaded.get(weeksList[PlayState.storyWeek]);
	}

	public static function setDirectoryFromWeek(?data:WeekData = null) {
		Mods.currentModDirectory = '';
		if(data != null && data.folder != null && data.folder.length > 0) {
			Mods.currentModDirectory = data.folder;
		}
	}
}
