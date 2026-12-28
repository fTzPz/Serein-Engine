package serein.scripting;

import serein.converter.VSliceEventPayload;
import serein.play.DinerEvents;

/** Read-only accessors for the public custom event parameter format. */
@:keep
class VSliceCustomEvent {
	public static inline var KIND = 'CustomEvent';
	public static inline var PARAMS_FIELD = 'params';

	static function body(data:Dynamic):Dynamic {
		if (!VSliceEventPayload.object(data)) return null;
		return data.v != null ? data.v : data.value != null ? data.value : data;
	}

	public static function nameOf(data:Dynamic):String return VSliceEventPayload.customName(body(data)) ?? '';

	public static function paramsOf(data:Dynamic):Array<{name:String,value:String}> {
		var raw = body(data);
		if (!VSliceEventPayload.object(raw) || !Std.isOfType(raw.params,Array)) return [];
		var result:Array<{name:String,value:String}> = [];
		for (entry in (cast raw.params:Array<Dynamic>)) {
			if (!VSliceEventPayload.object(entry) || !Std.isOfType(entry.name,String)) continue;
			result.push({name:entry.name,value:entry.value==null ? '' : Std.string(entry.value)});
		}
		return result;
	}

	public static function param(data:Dynamic,key:String):String {
		for (entry in paramsOf(data)) if (entry.name==key) return entry.value;
		return null;
	}
	public static function paramBool(data:Dynamic,key:String,fallback:Bool=false):Bool {
		var value = param(data,key);
		return value == null ? fallback : DinerEvents.truth(value);
	}
	public static function paramFloat(data:Dynamic,key:String,fallback:Float=0):Float {
		var value = param(data,key);
		if (value == null) return fallback;
		var result = Std.parseFloat(value);
		return Math.isFinite(result) ? result : fallback;
	}
	public static function paramInt(data:Dynamic,key:String,fallback:Int=0):Int {
		var value = param(data,key);
		return value == null ? fallback : (Std.parseInt(value) ?? fallback);
	}
	public static function paramList(data:Dynamic,key:String):Array<String> return new DinerEvents(body(data)).list(key);
	public static function paramBoolList(data:Dynamic,key:String):Array<Bool> return new DinerEvents(body(data)).flags(key);
	public static function paramFloatList(data:Dynamic,key:String):Array<Float> return new DinerEvents(body(data)).numbers(key);
}
