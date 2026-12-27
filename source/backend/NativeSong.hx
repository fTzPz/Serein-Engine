package backend;

import backend.Song.SwagSong;
import backend.SongAudioResolver.SongAudioSelection;
import serein.play.PackLayout;
import serein.play.VSliceLibrary;
import serein.play.VSliceLibrary.NativeMix;
import states.PlayState;
import sys.FileSystem;
import sys.io.File;
import haxe.io.Path;

/** Only trust paths produced by the scanner. Never open paths from a Psych chart. */
class NativeSong {
	static var current:SwagSong;
	static var mix:NativeMix;

	public static function active(song:SwagSong):Bool return song != null && song == current;
	public static function clear():Void { current = null; mix = null; }

	/** Both Freeplay menus discover the same pack-local rows in the same order. */
	public static function catalog():Array<serein.play.VSliceLibrary.NativeSongRow> {
		var library = new VSliceLibrary();
		#if (MODS_ALLOWED && sys)
		var seen = new Map<String, Bool>();
		for (owner in Mods.parseList().enabled) {
			var root = Paths.getModDirectory(owner);
			if (seen.exists(root)) continue;
			seen.set(root, true);
			library.scan(root, owner);
		}
		for (issue in library.issues) trace('[V-Slice] ' + issue);
		#end
		return library.songs;
	}

	public static function load(selected:NativeMix, difficulty:Int):SwagSong {
		if (difficulty < 0 || difficulty >= selected.difficulties.length) throw 'Invalid mix difficulty';
		var next:SwagSong = VSliceLibrary.open(selected,selected.difficulties[difficulty]);
		var previous = current;
		var oldMix = mix;
		current = next;
		mix = selected;
		try StageData.loadDirectory(next) catch (error:Dynamic) {
			current = previous;
			mix = oldMix;
			throw error;
		}
		PlayState.customAudioPath = null;
		PlayState.SONG = next;
		// The editor saves Psych JSON. Always require Save As for an imported mix.
		Song.chartPath = null;
		Song.loadedSongName = selected.id;
		return next;
	}

	public static function reload(difficulty:Int):SwagSong return load(mix,difficulty);

	public static function scoreName():String
		return active(PlayState.SONG) ? VSliceLibrary.key(mix) : Song.loadedSongName;

	#if (HSCRIPT_ALLOWED && MODS_ALLOWED)
	/** Load exactly one class belonging to the selected native variation. */
	public static function loadSongClass(game:PlayState):serein.scripting.SongClassAdapter {
		if (!ClientPrefs.data.trustedSongClasses || !ScriptRuntimeProfile.allowHaxe()
			|| !active(PlayState.SONG) || mix == null || Mods.currentModDirectory != mix.owner
			|| backend.codename.CodenameCompat.active || PlayState.chartingMode || game.stagePreviewMode) return null;
		var file = VSliceLibrary.songScript(mix);
		if (file == null) return null;
		try {
			if (!FileSystem.exists(file) || FileSystem.isDirectory(file)) return null;
			if (FileSystem.stat(file).size > 1024 * 1024) throw 'Song class exceeds 1 MiB';
			var code = Paths.stripBOM(File.getContent(file));
			var bindings:Map<String,Dynamic> = [];
			bindings.set('game',game);
			bindings.set('funkin.play.PlayState',PlayState);
			bindings.set('funkin.Conductor',Conductor);
			bindings.set('flixel.FlxG',flixel.FlxG);
			bindings.set('flixel.FlxSprite',flixel.FlxSprite);
			bindings.set('flixel.tweens.FlxTween',flixel.tweens.FlxTween);
			bindings.set('flixel.math.FlxMath',flixel.math.FlxMath);
			bindings.set('flixel.util.FlxTimer',flixel.util.FlxTimer);
			return serein.scripting.SongClassAdapter.bind(game.vsliceEvents,file,code,mix.id,bindings);
		} catch (error:Dynamic) {
			var message = '[HXC] ' + file + ' / ' + Std.string(error);
			trace(message);
			game.addTextToDebug(message,flixel.util.FlxColor.RED);
			return null;
		}
	}
	#end

	public static function tankIntro(song:String,cursing:Bool):String {
		if (mix != null && active(PlayState.SONG))
			return serein.play.PackVideos.tankIntro(mix.id,mix.variation,cursing);
		return serein.play.PackVideos.tankIntro(song,'',cursing);
	}

	public static function freeplayMovie(key:String):Bool {
		#if VIDEOS_ALLOWED
		return !PlayState.isStoryMode && ClientPrefs.data.freeplayPackVideos && localVideo(key) != null;
		#else
		return false;
		#end
	}

	/** Resolve only the authored movie for this variation inside the selected pack. */
	public static function localVideo(key:String):String {
		if (mix == null || !active(PlayState.SONG)) return null;
		var relative = serein.play.PackVideos.relative(mix.id,mix.variation,key);
		if (relative == null) return null;
		var path = Path.join([Path.directory(mix.chartPath), relative]);
		return FileSystem.exists(path) && !FileSystem.isDirectory(path) ? path : null;
	}

	public static function localJSON(kind:String,id:String):String {
		#if MODS_ALLOWED
		if (mix == null || mix.owner != Mods.currentModDirectory || id == null ||
			!~/^[a-zA-Z0-9][a-zA-Z0-9_.-]*$/.match(id) || id.indexOf('..') >= 0) return null;
		return PackLayout.definition(Paths.getModDirectory(mix.owner),kind,id);
		#else
		return null;
		#end
	}

	/** Use the same offset conversion for pack-local characters as the converter. */
	public static function character(raw:Dynamic,id:String,asPlayer:Bool):Dynamic {
		#if MODS_ALLOWED
		if (mix == null || raw == null || raw.assetPath == null || mix.owner != Mods.currentModDirectory) return raw;
		var root = Paths.getModDirectory(mix.owner);
		var warnings:Array<String> = [];
		function art(key:String):String return PackLayout.art(root,mix.owner,'characters',id,key);
		var image = art(serein.converter.ModContent.image(raw.assetPath));
		var atlas:String = null;
		if (!serein.converter.ModContent.usesAnimate(raw)) {
			var ext = raw.renderType == 'packer' ? '.txt' : '.xml';
			atlas = Paths.getTextFromFile('images/'+image+ext);
			if (atlas != null) atlas = Paths.stripBOM(atlas);
		}
		var role = asPlayer ? 'player' : (current != null && current.gfVersion == id ? 'gf' : 'opponent');
		var converted = serein.converter.ModContent.character(raw,role,atlas,warnings);
		converted.image = image;
		for (entry in (cast converted.animations:Array<Dynamic>))
			if (entry.atlasPath != null) entry.atlasPath = art(entry.atlasPath);
		for (key in ['shadow','shadows','reflection','sereinShadow','sereinReflection',
			'shadow_offset','shadow_scale','shadow_skew','shadow_flip_x','shadow_flip_y',
			'shadow_alpha','shadow_reflection'])
			if (Reflect.hasField(raw,key)) Reflect.setField(converted,key,Reflect.field(raw,key));
		for (warning in warnings) trace('[V-Slice] ' + id + ' / ' + warning);
		return converted;
		#else
		return raw;
		#end
	}

	public static function stage(id:String):Dynamic {
		if (mix == null) return null;
		var authored:String = mix.metadata.playData.stage;
		if (id != current.stage && id != authored) return null;
		var file = localJSON('stages',authored);
		if (file == null) return null;
		var warnings:Array<String> = [];
		var raw = serein.converter.ChartConverter.parse(File.getContent(file));
		var stage = serein.converter.ModContent.stage(raw,warnings);
		#if MODS_ALLOWED
		var root = Paths.getModDirectory(mix.owner);
		var artCount = 0;
		for (prop in (cast stage.objects:Array<Dynamic>)) {
			if (prop.image == null) continue;
			prop.image = PackLayout.art(root,mix.owner,'stages',authored,prop.image);
			artCount++;
		}
		// Avoid drawing two full backgrounds. Keep the scripted Tank and Weekend
		// stages in control of their built-in video/intro sequences.
		if (artCount > 0) {
			switch(id) {
				case 'phillyStreets','phillyStreetsErect','phillyBlazin','tank','tankmanBattlefieldErect':
					stage.objects = [];
				default: Reflect.setField(stage,'sereinNativeLayout',true);
			}
		}
		#end
		for (warning in warnings) trace('[V-Slice] ' + warning);
		return stage;
	}

	public static function audio():SongAudioSelection {
		var result = new SongAudioSelection();
		result.instrumental = mix.instrumental;
		result.player = mix.playerVoices[0];
		result.opponent = mix.opponentVoices[0];
		result.extraPlayer = mix.playerVoices.slice(1);
		result.extraOpponent = mix.opponentVoices.slice(1);
		result.mixed = mix.mixed;
		result.mode = mix.mixed == null ? 'split' : 'mixed';
		result.namespace = 'vslice:' + mix.owner;
		result.directory = haxe.io.Path.directory(mix.instrumental);
		return result;
	}
}
