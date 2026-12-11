package mobile.backend;

/** A held key is released only after every touch mapped to it has released. */
class VirtualKeyboard
{
	var pressed:Map<Int,Bool> = [];
	public function new() {}
	public static function combine(desired:Map<Int,Bool>, key:Int, down:Bool):Void
	{
		if(key >= 0) desired.set(key, down || desired.get(key) == true);
	}
	public function sync(desired:Map<Int,Bool>, send:Int->Bool->Void):Void
	{
		for(key in [for(k in pressed.keys()) k])
			if(desired.get(key) != true) { pressed.remove(key); send(key, false); }
		for(key in desired.keys())
			if(key >= 0 && desired.get(key) == true && !pressed.exists(key)) { pressed.set(key, true); send(key, true); }
	}
	public function releaseAll(send:Int->Bool->Void):Void
	{
		for(key in pressed.keys()) send(key, false);
		pressed.clear();
	}
}
