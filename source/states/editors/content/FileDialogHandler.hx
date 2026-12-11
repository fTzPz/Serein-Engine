package states.editors.content;

import openfl.net.FileReference;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import flash.net.FileFilter;
import haxe.Exception;
import lime.ui.*;
import flixel.FlxBasic;
import backend.EditorFilePicker;

/** JSON bridge shared by desktop and Android editors. Owns its poller and
 * exposes the legacy callback API so existing import/export workflows survive. */
class FileDialogHandler extends FlxBasic
{
	var _fileRef:FileReferenceCustom;
	var _picker:EditorFilePicker;
	var _currentEvent:openfl.events.Event->Void;
	public var onComplete:Void->Void;
	public var onCancel:Void->Void;
	public var onError:Void->Void;
	public var onMessage:String->Void;
	public var data:String;
	public var path:String;
	public var errorMessage:String;
	public var completed:Bool = true;

	public function new()
	{
		super();
		_picker = new EditorFilePicker();
		_fileRef = new FileReferenceCustom();
		_fileRef.addEventListener(Event.CANCEL, onCancelFn);
		_fileRef.addEventListener(IOErrorEvent.IO_ERROR, onErrorFn);
	}

	public function save(?fileName:String = '', ?dataToSave:String = '', ?onComplete:Void->Void, ?onCancel:Void->Void, ?onError:Void->Void)
	{
		_startUp(onComplete, onCancel, onError);
		var started = _picker.saveJson(dataToSave, fileName, function(destination) {
			path = destination;
			completed = true;
			if(this.onComplete != null) this.onComplete();
		}, function() onCancelFn(null), fail);
		if(!started && !completed) fail('Could not open the save dialog.');
	}

	public function open(?defaultName:String = null, ?title:String = null, ?filter:Array<FileFilter> = null, ?onComplete:Void->Void, ?onCancel:Void->Void, ?onError:Void->Void)
	{
		_startUp(onComplete, onCancel, onError);
		#if desktop
		if(filter != null)
		{
			// The preload editor selects image/audio paths, not chart JSON.
			// Preserve its explicit filters and native path without a JSON read.
			_currentEvent = onLoadDirectoryComplete;
			_fileRef.addEventListener(Event.SELECT, _currentEvent);
			if(!_fileRef.browseEx(OPEN, defaultName, title, filter)) fail('Could not open the file picker.');
			return;
		}
		#end
		var started = _picker.openJson(function(result) {
			data = result.bytes.toString();
			path = result.path == null || result.path == '' ? result.name : result.path;
			completed = true;
			if(this.onComplete != null) this.onComplete();
		}, function() onCancelFn(null), fail);
		if(!started && !completed) fail('Could not open the JSON picker.');
	}

	public function openDirectory(?title:String = null, ?onComplete:Void->Void, ?onCancel:Void->Void, ?onError:Void->Void)
	{
		_startUp(onComplete, onCancel, onError);
		#if desktop
		_currentEvent = onLoadDirectoryComplete;
		_fileRef.addEventListener(Event.SELECT, _currentEvent);
		if(!_fileRef.browseEx(OPEN_DIRECTORY, null, title)) fail('Could not open the folder picker.');
		#else
		fail('Folder export is available on desktop. Use Save JSON to export a single chart here.');
		#end
	}

	override function update(elapsed:Float):Void
	{
		if(_picker != null) _picker.update(elapsed);
		super.update(elapsed);
	}

	function onLoadDirectoryComplete(_):Void
	{
		@:privateAccess path = _fileRef.__path;
		removeEvents();
		completed = true;
		if(onComplete != null) onComplete();
	}

	function onCancelFn(_):Void
	{
		removeEvents();
		completed = true;
		if(onCancel != null) onCancel();
	}

	function onErrorFn(_):Void fail('The file operation failed.');
	function fail(message:String):Void
	{
		removeEvents();
		errorMessage = message;
		completed = true;
		if(onMessage != null) onMessage(message);
		if(onError != null) onError();
	}

	function _startUp(onComplete:Void->Void, onCancel:Void->Void, onError:Void->Void):Void
	{
		if(!completed) throw new Exception('Finish the previous file operation first.');
		removeEvents();
		this.onComplete = onComplete;
		this.onCancel = onCancel;
		this.onError = onError;
		completed = false;
		data = path = errorMessage = null;
	}

	function removeEvents():Void
	{
		if(_currentEvent == null || _fileRef == null) return;
		_fileRef.removeEventListener(Event.SELECT, _currentEvent);
		_fileRef.removeEventListener(Event.COMPLETE, _currentEvent);
		_currentEvent = null;
	}

	override function destroy():Void
	{
		removeEvents();
		onComplete = onCancel = onError = null;
		onMessage = null;
		if(_picker != null) { _picker.destroy(); _picker = null; }
		if(_fileRef != null)
		{
			_fileRef.removeEventListener(Event.CANCEL, onCancelFn);
			_fileRef.removeEventListener(IOErrorEvent.IO_ERROR, onErrorFn);
			_fileRef = null;
		}
		data = path = errorMessage = null;
		completed = true;
		super.destroy();
	}
}

//Only way I could find to keep the path after saving a file
class FileReferenceCustom extends FileReference
{
	@:allow(states.editors.content.FileDialogHandler)
	var _trackSavedPath:String;
	override function saveFileDialog_onSelect(path:String):Void
	{
		_trackSavedPath = path;
		super.saveFileDialog_onSelect(path);
	}
	
	public function browseEx(browseType:FileDialogType = OPEN, ?defaultName:String, ?title:String = null, ?typeFilter:Array<FileFilter> = null):Bool
	{
		__data = null;
		__path = null;

		#if desktop
		var filter = null;

		if (typeFilter != null)
		{
			var filters = [];

			for (type in typeFilter)
			{
				filters.push(StringTools.replace(StringTools.replace(type.extension, "*.", ""), ";", ","));
			}

			filter = filters.join(";");
		}

		var openFileDialog = new FileDialog();
		openFileDialog.onCancel.add(openFileDialog_onCancel);
		openFileDialog.onSelect.add(openFileDialog_onSelect);
		openFileDialog.browse(browseType, filter, defaultName, title);
		return true;
		#elseif (js && html5)
		var filter = null;
		if (typeFilter != null)
		{
			var filters = [];
			for (type in typeFilter)
			{
				filters.push(StringTools.replace(StringTools.replace(type.extension, "*.", "."), ";", ","));
			}
			filter = filters.join(",");
		}
		if (filter != null)
		{
			__inputControl.setAttribute("accept", filter);
		}
		__inputControl.onchange = function()
		{
			var file = __inputControl.files[0];
			modificationDate = Date.fromTime(file.lastModified);
			creationDate = modificationDate;
			size = file.size;
			type = "." + Path.extension(file.name);
			name = Path.withoutDirectory(file.name);
			__path = file.name;
			dispatchEvent(new Event(Event.SELECT));
		}
		__inputControl.click();
		return true;
		#end

		return false;
	}
}
