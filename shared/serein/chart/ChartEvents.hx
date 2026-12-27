package serein.chart;

/** Psych rows may contain several blocks at one time. Keep every command,
 * including duplicates and typed mod parameters. Only the UI and the script
 * boundary need string values. No source arrays are modified here. */
class ChartEvents
{
	public static function normalize(raw:Dynamic):Array<Dynamic>
	{
		if (raw == null) return [];
		if (!Std.isOfType(raw, Array)) throw 'Expected an array of event rows';
		var result:Array<Dynamic> = [];
		var rows:Array<Dynamic> = raw;
		for (index in 0...rows.length)
		{
			var row:Dynamic = rows[index];
			if (!Std.isOfType(row, Array) || row.length < 2 || !validTime(row[0]))
				throw 'Invalid event row ' + (index + 1);
			var entries:Array<Dynamic> = [];
			var extra:Array<Dynamic> = [];
			var blocks:Array<Dynamic> = row;
			for (i in 1...blocks.length)
			{
				var block:Dynamic = blocks[i];
				// Opaque metadata after the standard block belongs to the row.
				if (i > 1 && (!Std.isOfType(block, Array) || block.length == 0 || !Std.isOfType(block[0], Array)))
				{
					extra.push(block);
					continue;
				}
				if (!Std.isOfType(block, Array)) throw 'Invalid event group in row ' + (index + 1);
				var group:Array<Dynamic> = block;
				for (j in 0...group.length)
				{
					var command:Dynamic = group[j];
					if (!Std.isOfType(command, Array) || command.length == 0 || !Std.isOfType(command[0], String))
						throw 'Invalid event name in row ' + (index + 1);
					entries.push(command);
				}
			}
			if (entries.length == 0) throw 'Empty event row ' + (index + 1);
			var normalized:Array<Dynamic> = [row[0], entries];
			result.push(normalized.concat(extra));
		}
		return result;
	}

	public static function validTime(value:Dynamic):Bool
	{
		return (Std.isOfType(value, Int) || Std.isOfType(value, Float)) && Math.isFinite(value);
	}

	public static function text(value:Dynamic):String
	{
		if (value == null) return '';
		if (Std.isOfType(value, String)) return value;
		if (Std.isOfType(value, Array) || Reflect.isObject(value)) return haxe.Json.stringify(value);
		return Std.string(value);
	}

	public static function copyGroup(group:Array<Array<Dynamic>>):Array<Array<Dynamic>>
	{
		return [for (entry in group) entry.copy()];
	}

	/** Do not round a time, velocity or zoom silently by accepting a numeric prefix. */
	public static function decimal(input:String):Float
	{
		var value = StringTools.trim(input);
		if (!~/^[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$/.match(value)) return Math.NaN;
		return Std.parseFloat(value);
	}
}
