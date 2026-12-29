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
	var pending:Array<SereinIntroVideo> = [];
	var entries:Array<SereinIntroVideo> = [];
	var selected:Int = 0;
	var queueTitle:FlxText;
	var queueList:FlxText;
	var formControls:Array<flixel.FlxBasic> = [];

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
		queueTitle = EditorTheme.label(620, 98, 600, '', 22);
		queueList = EditorTheme.label(620, 144, 600, '', 16);
		add(queueTitle);
		add(queueList);
		button(40, 302, 'Previous file', () -> selectClip(-1));
		button(208, 302, 'Next file', () -> selectClip(1));
		button(376, 302, 'Refresh files', () -> scanClips(true));
		button(40, 366, 'Previous item', () -> navigate(-1));
		button(208, 366, 'Next item', () -> navigate(1));
		button(376, 366, 'Insert after', insertEntry);
		button(40, 422, 'Move earlier', () -> moveEntry(-1));
		button(208, 422, 'Move later', () -> moveEntry(1));
		button(376, 422, 'Remove item', removeEntry);
		button(620, 422, 'Play item', () -> previewIntro('item'));
		button(788, 422, 'Play Story', () -> previewIntro('story'));
		button(956, 422, 'Play Freeplay', () -> previewIntro('freeplay'));
		button(40, 508, 'Open config', () -> afterDiscard(openIntro));
		button(208, 508, 'Save config', saveIntro);
		button(376, 508, 'Back', () -> afterDiscard(() -> MusicBeatState.switchState(new MasterEditorMenu())));
		notice = EditorTheme.label(40, 580, FlxG.width - 80, 'Enter a path inside videos/. Insert after adds another clip.', 16);
		add(notice);
		add(EditorTheme.label(40, 640, FlxG.width - 80, 'Save beside the song chart. Play after the song applies to the whole queue. Other settings apply to the selected clip.', 15));
		entries.push(draft());
		clip.onChange = (previous,current) -> refreshQueue();
		skippable.onClick = storyOnly.onClick = refreshQueue;
		for (control in members) if (control != null && control != picker) formControls.push(control);
		scanClips(false);
		refreshQueue();
		savedForm = fingerprint();
	}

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
		refreshQueue();
		notice.text = 'Clip ' + (index + 1) + ' / ' + available.length + '   ' + clip.text;
	}

	function button(x:Int, y:Int, label:String, action:Void->Void):PsychUIButton
	{
		var control = new PsychUIButton(x, y, label, action, 156, 44);
		add(control);
		return control;
	}

	// Drafts may be incomplete while navigating. Validate the entire queue on save.
	function draft():SereinIntroVideo
		return {version:1, clip:clip.text, skippable:skippable.checked, storyOnly:storyOnly.checked};

	function snapshot():Array<SereinIntroVideo> {
		var result = entries.copy();
		result[selected] = draft();
		return result;
	}

	function fingerprint():String {
		var clips = [for (row in snapshot()) {clip:row.clip, skippable:row.skippable, storyOnly:row.storyOnly}];
		return haxe.Json.stringify({ending:ending.checked,clips:clips});
	}

	function refreshQueue():Void {
		var rows = snapshot();
		var start = Std.int(selected / 8) * 8;
		var lines:Array<String> = [];
		queueTitle.text = 'Queue   ' + (selected + 1) + ' / ' + rows.length;
		for (i in start...Std.int(Math.min(start + 8,rows.length))) {
			var row = rows[i];
			var id = row.clip.length == 0 ? '(empty)' : row.clip;
			if (id.length > 33) id = id.substr(0,30) + '...';
			lines.push((i == selected ? '> ' : '  ') + (i+1) + '  ' + id
				+ (row.storyOnly ? '  [Story]' : '') + (row.skippable ? '' : '  [Lock]'));
		}
		queueList.text = lines.join('\n');
	}

	function showEntry(index:Int):Void {
		selected = index;
		var current = entries[index];
		clip.text = current.clip;
		skippable.checked = current.skippable;
		storyOnly.checked = current.storyOnly;
		refreshQueue();
	}

	function beginEdit():Bool {
		if (picker.busy || preview != null) return false;
		PsychUIInputText.focusOn = null;
		entries[selected] = draft();
		return true;
	}

	function navigate(step:Int):Void {
		if (beginEdit()) showEntry((selected + step + entries.length) % entries.length);
	}

	function insertEntry():Void {
		if (!beginEdit()) return;
		if (entries.length >= SereinCutsceneIntro.MAX_CLIPS) {
			notice.text = 'A queue can contain at most 64 items.';
			return;
		}
		entries.insert(selected+1,{version:1,clip:'',skippable:true,storyOnly:false});
		showEntry(selected+1);
	}

	function moveEntry(step:Int):Void {
		if (!beginEdit()) return;
		var to = selected+step;
		if (to < 0 || to >= entries.length) return;
		var item = entries[selected];
		entries[selected] = entries[to];
		entries[to] = item;
		showEntry(to);
	}

	function removeEntry():Void {
		if (!beginEdit()) return;
		function removeSelected():Void {
			entries.splice(selected,1);
			if (entries.length == 0) entries.push({version:1,clip:'',skippable:true,storyOnly:false});
			showEntry(Std.int(Math.min(selected,entries.length-1)));
		}
		if (clip.text.length == 0) removeSelected();
		else openSubState(new Prompt('Remove item ' + (selected+1) + ' from the queue?', removeSelected, null, 'Remove'));
	}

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
				var opened = SereinCutsceneIntro.readQueue(Paths.stripBOM(file.bytes.toString()));
				entries = opened;
				showEntry(0);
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
			var saved = fingerprint();
			var name = ending.checked ? SereinCutsceneIntro.ENDING_FILE_NAME : SereinCutsceneIntro.FILE_NAME;
			picker.saveJson(SereinCutsceneIntro.writeQueue(snapshot()), name, _ -> { savedForm = saved; notice.text = 'Saved ' + name; }, null, report);
		}
		catch (error:Dynamic) report(error);
	}

	function previewIntro(mode:String):Void
	{
		#if VIDEOS_ALLOWED
		if (!beginEdit()) return;
		try {
			var rows = mode == 'item' ? [draft()] : snapshot();
			var valid = SereinCutsceneIntro.readQueue(SereinCutsceneIntro.writeQueue(rows));
			pending = SereinCutsceneIntro.forMode(valid,mode != 'freeplay');
			if (pending.length == 0) { notice.text = 'All items are Story only.'; return; }
			for (item in pending) if (!AssetLoader.exists(Paths.video(item.clip), BINARY))
				throw 'Video asset not found: ' + item.clip;
			for (control in formControls) control.active = false;
			nextPreview();
		}
		catch (error:Dynamic) { stopPreview(); report(error); }
		#else
		notice.text = 'Video decoding is unavailable in this build.';
		#end
	}

	#if VIDEOS_ALLOWED
	function nextPreview():Void
	{
		if (pending.length == 0) {
			closePreview();
			notice.text = 'Preview finished.';
			return;
		}
		try {
			var item = pending.shift();
			var video = new VideoSprite(Paths.video(item.clip),false,item.skippable);
			preview = video;
			if (!video.loaded) throw 'Could not load ' + item.clip;
			add(video);
			function complete():Void {
				if (preview != video) return;
				preview = null;
				removeStopButton();
				nextPreview();
			}
			video.finishCallback = complete;
			video.onSkip = complete;
			stopButton = button(FlxG.width - 196, 30, 'Stop preview', stopPreview);
			if (!video.play() && preview == video) throw 'Could not play ' + item.clip;
		}
		catch (error:Dynamic) { stopPreview(); report(error); }
	}
	#end

	function closePreview():Void
	{
		preview = null;
		pending.resize(0);
		for (control in formControls) control.active = true;
		removeStopButton();
	}

	function removeStopButton():Void
	{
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
