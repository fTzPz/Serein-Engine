package backend;

/** Selection rules shared by menus; independent of graphics and input devices. */
class MenuSelection
{
	public static function difficulty(choices:Array<String>, saved:String, previous:String, defaultName:String):Int
	{
		if(choices == null || choices.length == 0) return -1;
		for(name in [saved, previous, defaultName]) {
			if (name == null) continue;
			var exact = choices.indexOf(name);
			if (exact >= 0) return exact;
			// Native packs often use lower-case keys. Preserve the actual chart ID.
			var key = name.toLowerCase();
			var match = -1;
			for (i in 0...choices.length) if (choices[i] != null && choices[i].toLowerCase() == key) {
				if (match != -1) { match = -1; break; }
				match = i;
			}
			if (match >= 0) return match;
		}
		return 0;
	}

	public static function nextSelectable(index:Int, change:Int, count:Int, selectable:Int->Bool):Int
	{
		if(count <= 0) return -1;
		var candidate = ((index + change) % count + count) % count;
		var step = change < 0 ? -1 : 1;
		for(attempt in 0...count)
		{
			if(selectable(candidate)) return candidate;
			candidate = (candidate + step + count) % count;
		}
		return -1;
	}
}
