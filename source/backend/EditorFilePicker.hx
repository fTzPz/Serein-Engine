package backend;

import flixel.FlxBasic;
import haxe.io.Bytes;
import haxe.io.Path;
import lime.ui.FileDialog;
import lime.ui.FileDialogType;
import sys.FileSystem;
import sys.io.File;
#if android
import lime.system.JNI;
import mobile.backend.StorageUtil;
#end

typedef EditorPickedFile =
{
	var name:String;
	var path:String;
	var bytes:Bytes;
}

/** State-owned binary/JSON picker. Add it to the state, or forward update and
 * destroy from the owning editor. Android results are polled on that update,
 * so callbacks never run on the Android document worker or a destroyed state. */
class EditorFilePicker extends FlxBasic
{
	public var busy(default, null):Bool = false;
	var disposed:Bool = false;
	var request:String;
	static var sequence:Int = 0;
	var dialog:FileDialog;
	var selected:EditorPickedFile->Void;
	var saved:String->Void;
	var cancelled:Void->Void;
	var failed:String->Void;
	var temporaryFiles:Array<String> = [];
	var limit:Int = 0;
	#if android
	static inline var BRIDGE = 'org/serein/engine/ChartFileActivity';
	var takeResult:Dynamic;
	var cancelRequest:Dynamic;
	#end

	public function new()
	{
		super();
		visible = false;
		#if android
		takeResult = JNI.createStaticMethod(BRIDGE, 'takeRequestResult', '(Ljava/lang/String;)Ljava/lang/String;');
		cancelRequest = JNI.createStaticMethod(BRIDGE, 'cancelRequest', '(Ljava/lang/String;)V');
		#end
	}

	function begin(onCancel:Void->Void, onError:String->Void):Bool
	{
		if (disposed || busy) return false;
		busy = true;
		request = Std.string(Date.now().getTime()) + '-' + (++sequence);
		cancelled = onCancel;
		failed = onError;
		return true;
	}

	inline function current(id:String):Bool return !disposed && busy && request == id;

	public function openAudio(onSelect:EditorPickedFile->Void, ?onCancel:Void->Void, ?onError:String->Void):Bool
		return open("audio", onSelect, onCancel, onError);

	public function openJson(onSelect:EditorPickedFile->Void, ?onCancel:Void->Void, ?onError:String->Void):Bool
		return open("json", onSelect, onCancel, onError);

	public function openImage(onSelect:EditorPickedFile->Void, ?onCancel:Void->Void, ?onError:String->Void):Bool
		return open("png", onSelect, onCancel, onError);

	public function openAtlas(onSelect:EditorPickedFile->Void, ?onCancel:Void->Void, ?onError:String->Void):Bool
		return open("atlas", onSelect, onCancel, onError);

	function open(kind:String, onSelect:EditorPickedFile->Void, onCancel:Void->Void, onError:String->Void):Bool
	{
		if (!begin(onCancel, onError)) return false;
		selected = onSelect;
		limit = (kind == 'audio' ? 256 : kind == 'atlas' ? 16 : 64) * 1024 * 1024;
		var id = request;
		try
		{
			#if android
			var method = switch (kind) {
				case 'audio': 'openAudioFile';
				case 'png': 'openPngFile';
				case 'atlas': 'openAtlasFile';
				default: 'openJsonFile';
			};
			JNI.createStaticMethod(BRIDGE, method, '(Ljava/lang/String;)V')(id);
			#else
			dialog = new FileDialog();
			dialog.onSelect.add(function(path:String)
			{
				if (current(id)) readSelection(path, Path.withoutDirectory(path), false);
			});
			dialog.onCancel.add(function() { if (current(id)) finishCancel(); });
			var filter = switch(kind) {
				case 'audio': '*.ogg';
				case 'png': '*.png';
				case 'atlas': '*.xml;*.json;*.txt';
				default: '*.json';
			};
			if (!dialog.browse(FileDialogType.OPEN, filter, null, 'Choose ' + kind + ' file'))
				if (current(id)) finishError('File selection is unavailable on this platform.');
			#end
		}
		catch (error:Dynamic) { if (current(id)) finishError(Std.string(error)); }
		return busy;
	}

	public function saveJson(text:String, name:String, onSaved:String->Void, ?onCancel:Void->Void, ?onError:String->Void):Bool
		return saveBytes(Bytes.ofString(text == null ? '' : text), name, onSaved, onCancel, onError);

	public function saveBytes(bytes:Bytes, name:String, onSaved:String->Void, ?onCancel:Void->Void, ?onError:String->Void):Bool
	{
		if (!begin(onCancel, onError)) return false;
		saved = onSaved;
		var id = request;
		try
		{
			if (bytes == null) throw 'There is no file data to save.';
			name = name == null || name == '' ? 'Serein-file.bin' : Path.withoutDirectory(StringTools.replace(name, '\\', '/'));
			if (name == '' || name == '.' || name == '..') name = 'Serein-file.bin';
			var extension = Path.extension(name).toLowerCase();
			#if android
			var directory = StorageUtil.getStorageDirectory();
			FileSystem.createDirectory(directory);
			var path = directory + '/.serein-export-' + id + '.tmp';
			File.saveBytes(path, bytes);
			temporaryFiles.push(path);
			var mime = switch (extension) { case 'json': 'application/json'; case 'ogg': 'audio/ogg'; case 'zip': 'application/zip'; default: 'application/octet-stream'; };
			JNI.createStaticMethod(BRIDGE, 'saveFile', '(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)V')(path, name, mime, id);
			#else
			dialog = new FileDialog();
			dialog.onSave.add(function(path:String) { if (current(id)) finishSaved(path); });
			dialog.onCancel.add(function() { if (current(id)) finishCancel(); });
			if (!dialog.save(bytes, extension, name, 'Save Serein file'))
				if (current(id)) finishError('File saving is unavailable on this platform.');
			#end
		}
		catch (error:Dynamic) { if (current(id)) finishError(Std.string(error)); }
		return busy;
	}

	function readSelection(path:String, name:String, temporary:Bool):Void
	{
		var value:EditorPickedFile;
		try
		{
			if (path == null || path == '') throw 'The selected file has no readable path.';
			if (temporary && !temporaryFiles.contains(path)) temporaryFiles.push(path);
			if (!FileSystem.exists(path) || FileSystem.isDirectory(path)) throw 'Cannot read selected file.';
			if (FileSystem.stat(path).size > limit) throw 'The selected file exceeds ' + Std.int(limit / 1024 / 1024) + ' MiB.';
			value = {name:name == null ? Path.withoutDirectory(path) : name, path:path, bytes:File.getBytes(path)};
		}
		catch (error:Dynamic) { finishError(Std.string(error)); return; }
		var callback = selected;
		clearRequest();
		if (!disposed && callback != null) callback(value);
	}

	function clearRequest():Void
	{
		busy = false;
		request = null;
		selected = null;
		saved = null;
		cancelled = null;
		failed = null;
		if (dialog != null)
		{
			dialog.onSelect.removeAll();
			dialog.onSave.removeAll();
			dialog.onCancel.removeAll();
			dialog = null;
		}
	}

	function finishSaved(path:String):Void
	{
		var callback = saved;
		clearRequest();
		if (!disposed && callback != null) callback(path);
	}

	function finishCancel():Void
	{
		var callback = cancelled;
		clearRequest();
		if (!disposed && callback != null) callback();
	}

	function finishError(message:String):Void
	{
		var callback = failed;
		clearRequest();
		if (!disposed && callback != null) callback(message);
	}

	public function cancel():Void
	{
		if (!busy) return;
		#if android
		try cancelRequest(request) catch (_:Dynamic) {}
		#end
		finishCancel();
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);
		#if android
		if (!busy || disposed) return;
		var value:Dynamic;
		try
		{
			var response:String = takeResult(request);
			if (response == null || response == '') return;
			value = haxe.Json.parse(response);
		}
		catch (error:Dynamic) { finishError(Std.string(error)); return; }
		if (value.cancelled == true) finishCancel();
		else if (value.error != null) finishError(Std.string(value.error));
		else if (value.saved == true) finishSaved(value.path == null ? '' : Std.string(value.path));
		else if (value.path != null) readSelection(Std.string(value.path), value.name, value.temporary == true);
		else finishError('The document picker returned an incomplete result.');
		#end
	}

	override public function destroy():Void
	{
		disposed = true;
		#if android
		if (busy) try cancelRequest(request) catch (_:Dynamic) {}
		#end
		clearRequest();
		for (path in temporaryFiles) try { if (FileSystem.exists(path)) FileSystem.deleteFile(path); } catch (_:Dynamic) {}
		temporaryFiles = [];
		super.destroy();
	}
}
