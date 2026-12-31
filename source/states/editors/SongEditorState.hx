package states.editors;

import backend.EditorFilePicker;
import backend.Song;
import serein.editor.SongAuthoringDocument;
import options.OptionsMenuTheme;
import states.editors.content.Prompt;

class SongEditorState extends MusicBeatState
{
	@:keep public var directMenuTouch:Bool = true;
	final inputs:Map<String, PsychUIInputText> = [];
	var document = new SongAuthoringDocument();
	var sourceName:String;
	var picker:EditorFilePicker;
	var voices:PsychUICheckBox;
	var notice:FlxText;
	var preview:FlxSound;
	var savedForm:String;

	override function create():Void
	{
		super.create();
		#if desktop FlxG.mouse.visible = true; #end
		FlxG.camera.bgColor = OptionsMenuTheme.panelSurfaceColor();
		picker = new EditorFilePicker();
		add(picker);
		add(EditorTheme.label(40, 30, FlxG.width - 80, 'Song Editor', 32));
		var columnWidth = Std.int((FlxG.width - 112) / 2);
		var labels = ['Song name', 'Base BPM', 'Scroll speed', 'Audio offset (ms)', 'Stage ID', 'Player ID', 'Opponent ID', 'Companion ID'];
		for (i => key in SongAuthoringDocument.fields)
		{
			var x = 40 + (i % 2) * (columnWidth + 32);
			var y = 100 + Std.int(i / 2) * 80;
			add(EditorTheme.label(x, y, columnWidth, labels[i]));
			var input = new PsychUIInputText(x, y + 24, columnWidth, '', 20);
			inputs.set(key, input);
			add(input);
		}
		voices = new PsychUICheckBox(40, 430, 'Use vocal tracks', 220);
		add(voices);
		button(40, 496, 'Open chart', () -> afterDiscard(openChart));
		button(208, 496, 'Save chart', saveChart);
		button(376, 496, 'Open in Chart Editor', openInChartEditor);
		button(544, 496, 'Preview instrumental', previewSong);
		button(712, 496, 'Stop preview', stopPreview);
		button(880, 496, 'Back', () -> afterDiscard(() -> MusicBeatState.switchState(new MasterEditorMenu())));
		notice = EditorTheme.label(40, 558, FlxG.width - 80, 'Open a chart or fill in the settings for a new song.', 16);
		add(notice);
		loadForm();
	}

	function button(x:Int, y:Int, label:String, action:Void->Void):Void
		add(new PsychUIButton(x, y, label, action, 156, 44));

	function form():Map<String, String>
		return [for (key in SongAuthoringDocument.fields) key => inputs.get(key).text];

	function fingerprint():String
		return haxe.Json.stringify([for (key in SongAuthoringDocument.fields) inputs.get(key).text].concat([Std.string(voices.checked)]));

	function afterDiscard(action:Void->Void):Void
	{
		if (picker.busy) return;
		PsychUIInputText.focusOn = null;
		if (fingerprint() == savedForm) action();
		else openSubState(new Prompt('Discard unsaved song settings?', action, null, 'Discard'));
	}

	function loadForm():Void
	{
		for (key => input in inputs) input.text = document.value(key);
		voices.checked = document.needsVoices();
		savedForm = fingerprint();
	}

	function openChart():Void
	{
		picker.openJson(file -> {
			try
			{
				var opened = new SongAuthoringDocument(file.bytes.toString());
				stopPreview();
				document = opened;
				sourceName = file.name;
				loadForm();
				notice.text = 'Opened ' + file.name;
			}
			catch (error:Dynamic) report(error);
		}, null, report);
	}

	function saveChart():Void
	{
		if (picker.busy) return;
		try
		{
			document.apply(form(), voices.checked);
			var snapshot = fingerprint();
			var slug = Paths.formatToSongPath(document.value('song'));
			var name = sourceName == null ? (slug == '' ? 'song' : slug) + '.json' : sourceName;
			picker.saveJson(document.json(), name, _ -> { savedForm = snapshot; notice.text = 'Saved ' + name; }, null, report);
		}
		catch (error:Dynamic) report(error);
	}

	function openInChartEditor():Void
	{
		if (picker.busy) return;
		try
		{
			document.apply(form(), voices.checked);
			var chart = Song.parseJSON(document.json(), document.value('song'));
			if (chart == null) throw 'The chart could not be loaded.';
			stopPreview();
			PlayState.SONG = chart;
			Song.chartPath = null;
			MusicBeatState.switchState(new ChartingState());
		}
		catch (error:Dynamic) report(error);
	}

	function previewSong():Void
	{
		try
		{
			document.apply(form(), voices.checked);
			stopPreview();
			var sound = Paths.inst(document.value('song'));
			if (sound == null) throw 'No instrumental found in the current song or mod folder.';
			preview = FlxG.sound.load(sound, 0.8, false, null, false);
			preview.play();
			notice.text = 'Playing instrumental';
		}
		catch (error:Dynamic) { stopPreview(); report(error); }
	}

	function stopPreview():Void
	{
		if (preview == null) return;
		FlxG.sound.list.remove(preview, true);
		preview = FlxDestroyUtil.destroy(preview);
		notice.text = 'Preview stopped';
	}

	function report(error:Dynamic):Void notice.text = Std.string(error);

	override function destroy():Void
	{
		stopPreview();
		#if desktop FlxG.mouse.visible = false; #end
		super.destroy();
	}
}
