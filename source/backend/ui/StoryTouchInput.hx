package backend.ui;

/** Finger navigation without virtual arrow keys or emulated mouse clicks. */
class StoryTouchInput
{
	public var pointer(default, null):Int = -1;
	var region:String;
	var startX:Float;
	var startY:Float;
	var lastX:Float;
	var lastY:Float;
	var distance:Float = 0;

	public function new() {}
	public static function buttons(width:Float, height:Float):Array<Dynamic>
	{
		var side = Math.min(148, width * 0.2);
		var middle = Math.min(420, width - 2*side - 72);
		return [
			{action:'back', x:12.0, y:height-64, width:side, height:52.0},
			{action:'difficulty', x:(width-middle)/2, y:height-64, width:middle, height:52.0},
			{action:'play', x:width-side-12, y:height-64, width:side, height:52.0}
		];
	}
	public static function hit(x:Float, y:Float, width:Float, height:Float):String
	{
		for (button in buttons(width, height))
			if (x >= button.x && x < button.x+button.width && y >= button.y && y < button.y+button.height)
				return button.action;
		return 'week';
	}
	public function begin(id:Int, x:Float, y:Float, area:String):Bool
	{
		if (pointer != -1) return false;
		pointer=id;region=area;startX=lastX=x;startY=lastY=y;distance=0;
		return true;
	}
	function observe(x:Float, y:Float):Void
	{
		var dx=x-startX, dy=y-startY;
		distance=Math.max(distance, dx*dx+dy*dy);
	}
	public function move(id:Int, x:Float, y:Float):{weeks:Int, difficulty:Int}
	{
		var result={weeks:0, difficulty:0};
		if (id != pointer) return result;
		observe(x,y);
		if (region == 'week') {
			result.weeks=Std.int((lastY-y)/64);
			lastY-=result.weeks*64;
		} else if (region == 'difficulty') {
			result.difficulty=Std.int((lastX-x)/64);
			lastX-=result.difficulty*64;
		}
		return result;
	}
	public function release(id:Int, x:Float, y:Float, area:String):String
	{
		if (id != pointer) return null;
		observe(x,y);
		var action=distance <= 196 && region == area ? region : null;
		cancel();
		return action;
	}
	public function cancel():Void {pointer=-1;region=null;distance=0;}
}
