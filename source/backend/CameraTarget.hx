package backend;

import flixel.math.FlxPoint;
import objects.Character;

/** Shared Psych camera anchors. Roles match the chart event IDs. Caller returns the point to the pool. */
class CameraTarget
{
	public static inline var PLAYER = 0;
	public static inline var OPPONENT = 1;
	public static inline var GIRLFRIEND = 2;

	public static function point(actor:Character, role:Int, ?stageOffset:Array<Float>):FlxPoint
	{
		var p = actor.getMidpoint();
		var local = CoordinatePair.read(actor.cameraPosition);
		var stage = CoordinatePair.read(stageOffset);
		switch (role)
		{
			case CameraTarget.PLAYER: p.add(-100 - local[0], -100 + local[1]);
			case CameraTarget.OPPONENT: p.add(150 + local[0], -100 + local[1]);
			default: p.add(local[0], local[1]);
		}
		return p.add(stage[0], stage[1]);
	}
}
