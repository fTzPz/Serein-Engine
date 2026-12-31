package serein.play;

using StringTools;

/** Parameter decoding for the local stage. Never evaluate text from a chart. */
class DinerEvents {
	public static final names = [
		'sserafimGuitarVibration','sserafimShow','sserafimSing','sserafimDark','sserafimLights',
		'sserafimCover','sserafimFlash','sserafimPulseLights','sserafimKick','sserafimBeautiful','sserafimEnd'
	];

	final values = new Map<String,String>();

	public function new(data:Dynamic) {
		if (data == null || !Std.isOfType(data.params,Array)) return;
		for (entry in (cast data.params:Array<Dynamic>)) {
			if (!serein.converter.VSliceEventPayload.object(entry) || !Std.isOfType(entry.name,String)
				|| values.exists(entry.name)) continue;
			values.set(entry.name,entry.value == null ? '' : Std.string(entry.value));
		}
	}

	public static function truth(s:String):Bool
		return s != null && ['yes','true','1','on'].contains(s.trim().toLowerCase());

	public function flag(key:String):Bool return truth(values.get(key));

	static function safeFloat(s:String):Float {
		if (s == null) return 0;
		var number = Std.parseFloat(s);
		return Math.isFinite(number) ? number : 0;
	}

	public function number(key:String):Float return safeFloat(values.get(key));
	public function list(key:String):Array<String> {
		var s = values.get(key);
		return s == null || s.trim() == '' ? [] : [for (v in s.split(',')) v.trim()];
	}
	public function flags(key:String):Array<Bool> return list(key).map(truth);
	public function numbers(key:String):Array<Float> return list(key).map(safeFloat);
}
