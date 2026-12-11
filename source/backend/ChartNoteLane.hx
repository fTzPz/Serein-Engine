package backend;

/** Psych v1 columns: player 0..3, opponent 4..7, independent GF 8..11. */
class ChartNoteLane
{
	public static var middleStart:Int = 8;
	public static inline var GF_START:Int = 8;
	public static inline var COLUMN_COUNT:Int = 12;
	public static inline function isGf(data:Int):Bool return data >= GF_START && data < COLUMN_COUNT;
	public static inline function isPlayer(data:Int):Bool return data >= 0 && data < 4;
	/** Editor order is Opponent | GF | BF Player; saved column IDs stay stable. */
	public static inline function toVisual(data:Int):Int
		return data < 0 ? data : data < 4 ? data + 8 : data < 8 ? data - 4 : data >= middleStart && data < middleStart+4 ? data-middleStart+4 : 1000;
	public static inline function fromVisual(column:Int):Int
		return column < 0 ? column : column < 4 ? column + 4 : column < 8 ? column + middleStart-4 : column < 12 ? column - 8 : column;
	public static inline function isShown(data:Int):Bool return data < 8 || (data >= middleStart && data < middleStart+4);
	/** A clipboard spanning hidden pages must retain its saved columns when pasted. */
	public static function canMoveClipboard(notes:Array<Dynamic>):Bool
	{
		for (note in notes)
			if (note != null && !isShown(Std.int(note[1]))) return false;
		return true;
	}
	public static inline function sameStream(aPlayer:Bool, aGf:Bool, aNative:Int, bPlayer:Bool, bGf:Bool, bNative:Int):Bool
		return aPlayer == bPlayer && aGf == bGf && aNative == bNative;
	/** Swap the two playable sides without moving the independent GF lane. */
	public static inline function swapSides(data:Int):Int return data >= 8 ? data : (data + 4) % 8;
}
