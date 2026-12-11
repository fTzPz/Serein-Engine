package backend.ui;

import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.geom.Matrix;

/** Original J-slice cut-corner panels. Hit areas remain stable in both frames. */
class JSliceMenuArt
{
	public static function touchCursor():BitmapData
	{
		var shape=new Shape(), g=shape.graphics;
		g.lineStyle(1.5,0x201922);
		g.beginFill(0xFFF5EB);
		g.moveTo(2,2);g.lineTo(2,21);g.lineTo(7,16);g.lineTo(12,26);
		g.lineTo(16,24);g.lineTo(10,15);g.lineTo(18,15);g.lineTo(2,2);g.endFill();
		var bitmap=new BitmapData(21,29,true,0);bitmap.draw(shape);return bitmap;
	}
	public static function panelSheet(width:Int, height:Int, white:Bool = false):BitmapData
	{
		var bitmap = new BitmapData(width * 2, height, true, 0);
		for (frame in 0...2)
		{
			var focused = frame == 1;
			var shape = new Shape();
			var g = shape.graphics;
			g.lineStyle(2, focused ? 0xFF4964 : white ? 0xF4EADB : 0x4B3541);
			g.beginFill(white ? 0xF4EADB : focused ? 0x691F35 : 0x1D1B25, 1);
			g.moveTo(1, 1);
			g.lineTo(width - 18, 1);
			g.lineTo(width - 1, 18);
			g.lineTo(width - 1, height - 1);
			g.lineTo(18, height - 1);
			g.lineTo(1, height - 18);
			g.lineTo(1, 1);
			g.endFill();
			g.lineStyle();
			g.beginFill(focused ? 0xFF4964 : white ? 0xC62745 : 0xA62944);
			g.drawRect(1, 17, focused ? 6 : 3, height - 35);
			g.endFill();
			var transform = new Matrix();
			transform.translate(frame * width, 0);
			bitmap.draw(shape, transform);
		}
		return bitmap;
	}
}
