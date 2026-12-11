package backend.ui;

typedef MainMenuBounds = {
	var x:Float;
	var y:Float;
	var width:Float;
	var height:Float;
}

/** Button layout and input in the game's 1280x720 coordinates. */
class MainMenuModel
{
	public final entries:Array<String>;
	public var selected(default, null):String;

	static final legacyOrder = ['story_mode', 'freeplay', 'mods', 'mods', 'editors', 'options', 'credits', 'achievements'];
	final left:Array<String> = ['story_mode', 'freeplay', 'options', 'editors'];
	final right:Array<String>;

	public function new(achievements:Bool, initialIndex:Int)
	{
		// Preserve the selection indices shared with older states and scripts.
		entries = ['story_mode', 'freeplay', 'mods', 'editors', 'options', 'credits'];
		right = ['credits', 'mods'];
		if (achievements)
		{
			entries.push('achievements');
			right.unshift('achievements');
		}
		if (!select(legacyOrder[initialIndex])) select(entries[0]);
	}

	public function selectionIndex():Int return legacyOrder.indexOf(selected);

	public function select(name:String):Bool
	{
		if (!entries.contains(name)) return false;
		selected = name;
		return true;
	}

	public function move(direction:String):Bool
	{
		var previous = selected;
		switch (direction)
		{
			case 'up', 'down':
				var column = left.contains(selected) ? left : right;
				var step = direction == 'up' ? -1 : 1;
				select(column[(column.indexOf(selected) + step + column.length) % column.length]);
			case 'left':
				switch (selected)
				{
					case 'achievements': select('story_mode');
					case 'credits': select('freeplay');
					case 'mods': select('options');
				}
			case 'right':
				switch (selected)
				{
					case 'story_mode': select(right[0]);
					case 'freeplay': select('credits');
					case 'options', 'editors': select('mods');
				}
		}
		return selected != previous;
	}

	public function hit(x:Float, y:Float):String
	{
		for (name in entries)
		{
			var rect = bounds(name);
			if (x >= rect.x && x < rect.x + rect.width && y >= rect.y && y < rect.y + rect.height)
				return name;
		}
		return null;
	}

	public static function bounds(name:String):MainMenuBounds
	{
		return switch (name)
		{
			case 'story_mode':   {x: 56,  y: 160, width: 440, height: 88};
			case 'freeplay':     {x: 56,  y: 260, width: 440, height: 88};
			case 'options':      {x: 56,  y: 452, width: 440, height: 88};
			case 'editors':      {x: 56,  y: 594, width: 306, height: 76};
			case 'achievements': {x: 776, y: 160, width: 440, height: 88};
			case 'credits':      {x: 776, y: 260, width: 440, height: 88};
			case 'mods':         {x: 776, y: 452, width: 440, height: 88};
			default:             {x: 0,   y: 0,   width: 0,   height: 0};
		};
	}
}
