package backend;

import flixel.FlxCamera;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectRenderer;
import openfl.display.Shader;
import openfl.filters.BitmapFilter;
import openfl.filters.ShaderFilter;

/** Refresh the viewport at the actual filter pass, including OpenFL clones.
 * The same shader may be attached to cameras with different dimensions. */
class RuntimeShaderFilter extends ShaderFilter
{
	public var camera(default, null):FlxCamera;

	public function new(shader:Shader, camera:FlxCamera)
	{
		super(shader);
		this.camera = camera;
	}

	override public function clone():BitmapFilter
	{
		var filter = new RuntimeShaderFilter(shader, camera);
		filter.bottomExtension = bottomExtension;
		filter.leftExtension = leftExtension;
		filter.rightExtension = rightExtension;
		filter.topExtension = topExtension;
		filter.blendMode = blendMode;
		return filter;
	}

	override function __initShader(renderer:DisplayObjectRenderer, pass:Int, sourceBitmapData:BitmapData):Shader
	{
		RuntimeShaderCamera.bindFilter(shader, camera);
		return super.__initShader(renderer, pass, sourceBitmapData);
	}
}
