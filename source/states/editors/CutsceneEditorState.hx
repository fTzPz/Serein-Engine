package states.editors;

import backend.AssetLoader;
import backend.EditorFilePicker;
import serein.editor.SereinCutsceneIntro;
import serein.editor.SereinCutsceneIntro.SereinIntroVideo;
import objects.VideoSprite;
import openfl.utils.AssetType;
import options.OptionsMenuTheme;
import states.editors.content.Prompt;

class CutsceneEditorState extends MusicBeatState
{
	@:keep public var directMenuTouch:Bool = true;
	var picker:EditorFilePicker;
	var clip:PsychUIInputText;
	var skippable:PsychUICheckBox;
	var storyOnly:PsychUICheckBox;
	var ending:PsychUICheckBox;
	var notice:FlxText;
	var savedForm:String;
	var available:Array<String> = [];
	var preview:VideoSprite;
	var stopButton:PsychUIButton;

	override function create():Void
	{
		super.create();
		FlxG.mouse.visible = true;
		FlxG.camera.bgColor = OptionsMenuTheme.panelSurfaceColor();
		picker = new EditorFilePicker();
		add(picker);
		add(EditorTheme.label(40, 30, FlxG.width - 80, 'Cutscene Editor', 32));
		add(EditorTheme.label(40, 102, FlxG.width - 80, 'Video asset ID (MP4, MKV or WebM)'));
		clip = new PsychUIInputText(40, 128, 520, '', 22);
		add(clip);
		skippable = new PsychUICheckBox(40, 194, 'Allow skipping', 220);
		skippable.checked = true;
		add(skippable);
		storyOnly = new PsychUICheckBox(40, 248, 'Story mode only', 220);
		add(storyOnly);
		ending = new PsychUICheckBox(310, 248, 'Play after the song', 240);
		add(ending);
		button(40, 322, 'Open config', () -> afterDiscard(openIntro));
		button(208, 322, 'Save config', saveIntro);
		button(376, 322, 'Preview video', previewIntro);
		button(544, 322, 'Back', () -> afterDiscard(() -> MusicBeatState.switchState(new MasterEditorMenu())));
		notice = EditorTheme.label(40, 398, FlxG.width - 80, 'Save the configuration beside the song chart in data/<song-id>/.', 16);
		add(notice);
		#if VIDEOS_ALLOWED
		button(40, 454, 'Previous clip', () -> selectClip(-1));
		button(208, 454, 'Next clip', () -> selectClip(1));
		button(376, 454, 'Refresh list', () -> scanClips(true));
		add(EditorTheme.label(40, 524, FlxG.width - 80, 'Choose a clip or type a path inside videos/. Preview, then save the JSON beside your chart.', 16));
		add(EditorTheme.label(40, 554, FlxG.width - 80, 'Play after the song saves ending-video.json. Leave it off for intro-video.json.', 16));
		scanClips(false);
		#end
		savedForm = fingerprint();
	}

	#if VIDEOS_ALLOWED
	function scanClips(showCount:Bool):Void {
		if (picker.busy || preview != null) return;
		var folders = ['assets/videos'];
		#if MODS_ALLOWED
		if (Mods.currentModDirectory != null && Mods.currentModDirectory != '')
			folders.push(Paths.mods(Mods.currentModDirectory + '/videos'));
		for (mod in Mods.getGlobalMods()) folders.push(Paths.mods(mod + '/videos'));
		folders.push(Paths.mods('videos'));
		#end
		available.resize(0);
		for (folder in folders) for (name in Paths.readDirectory(folder)) {
			if (!~/\.(mp4|mkv|webm)$/i.match(name) || available.contains(name)) continue;
			try {
				var key = SereinCutsceneIntro.make(name,true,false).clip;
				if (AssetLoader.exists(Paths.video(key), BINARY)) available.push(key);
			} catch (_:Dynamic) {}
		}
		available.sort((a,b) -> Reflect.compare(a.toLowerCase(),b.toLowerCase()));
		if (showCount) notice.text = available.length + ' clips found in videos/. Enter a nested path manually.';
	}

	function selectClip(step:Int):Void {
		if (picker.busy || preview != null) return;
		PsychUIInputText.focusOn = null;
		if (available.length == 0) {
			notice.text = 'No clips found. Add an MP4, MKV or WebM to videos/ and refresh the list.';
			return;
		}
		var index = available.indexOf(SereinCutsceneIntro.fileName(clip.text));
		if (index < 0) index = step < 0 ? available.length - 1 : 0;
		else index = (index + step + available.length) % available.length;
		clip.text = available[index];
		notice.text = 'Clip ' + (index + 1) + ' / ' + available.length + '   ' + clip.text;
	}
	#end

	function button(x:Int, y:Int, label:String, action:Void->Void):PsychUIButton
	{
		var control = new PsychUIButton(x, y, label, action, 156, 44);
		add(control);
		return control;
	}

	function value():SereinIntroVideo return SereinCutsceneIntro.make(clip.text, skippable.checked, storyOnly.checked);

	function fingerprint():String return haxe.Json.stringify([clip.text, Std.string(skippable.checked), Std.string(storyOnly.checked), Std.string(ending.checked)]);

	function afterDiscard(action:Void->Void):Void
	{
		if (picker.busy || preview != null) return;
		PsychUIInputText.focusOn = null;
		if (fingerprint() == savedForm) action();
		else openSubState(new Prompt('Discard unsaved cutscene settings?', action, null, 'Discard'));
	}

	function openIntro():Void
	{
		picker.openJson(file -> {
			try
			{
				var opened = SereinCutsceneIntro.read(Paths.stripBOM(file.bytes.toString()));
				clip.text = opened.clip;
				skippable.checked = opened.skippable;
				storyOnly.checked = opened.storyOnly;
				ending.checked = file.name == SereinCutsceneIntro.ENDING_FILE_NAME;
				savedForm = fingerprint();
				notice.text = 'Opened ' + file.name;
			}
			catch (error:Dynamic) report(error);
		}, null, report);
	}

	function saveIntro():Void
	{
		if (picker.busy || preview != null) return;
		try
		{
			var snapshot = fingerprint();
			var name = ending.checked ? SereinCutsceneIntro.ENDING_FILE_NAME : SereinCutsceneIntro.FILE_NAME;
			picker.saveJson(SereinCutsceneIntro.write(value()), name, _ -> { savedForm = snapshot; notice.text = 'Saved ' + name; }, null, report);
		}
		catch (error:Dynamic) report(error);
	}

	function previewIntro():Void
	{
		#if VIDEOS_ALLOWED
		if (picker.busy || preview != null) return;
		try
		{
			var intro = value();
			var file = Paths.video(intro.clip);
			if (!(#if sys sys.FileSystem.exists(file) || #end AssetLoader.exists(file, BINARY)))
				throw 'Video asset not found: ' + intro.clip;
			preview = new VideoSprite(file, false, intro.skippable);
			add(preview);
			preview.finishCallback = closePreview;
			preview.onSkip = closePreview;
			stopButton = button(FlxG.width - 196, 30, 'Stop preview', stopPreview);
			if (!preview.loaded || !preview.play()) throw 'Could not play the video.';
		}
		catch (error:Dynamic) { stopPreview(); report(error); }
		#else
		notice.text = 'Video decoding is unavailable in this build.';
		#end
	}

	function closePreview():Void
	{
		preview = null;
		if (stopButton != null)
		{
			remove(stopButton, true);
			stopButton = FlxDestroyUtil.destroy(stopButton);
		}
	}

	function stopPreview():Void
	{
		var video = preview;
		closePreview();
		if (video != null) video.destroy();
	}

	function report(error:Dynamic):Void notice.text = Std.string(error);

	override function destroy():Void
	{
		stopPreview();
		FlxG.mouse.visible = false;
		super.destroy();
	}
}
