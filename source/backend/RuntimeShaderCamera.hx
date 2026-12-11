package backend;

import flixel.FlxCamera;
import flixel.FlxG;
import openfl.display.BitmapData;
import openfl.display.Shader;
import openfl.display.ShaderParameter;
import openfl.display._internal.ShaderBuffer;
import openfl.filters.ShaderFilter;

/** Codename's camera helpers use a pixel rectangle within the input texture.
 * Camera dimensions deliberately exclude OpenFL's retained cache allocation.
 * Buffered, whole-image sprites use their logical BitmapData dimensions; an
 * explicitly supplied atlas rectangle is preserved. This does not infer an
 * arbitrary FlxSprite's current atlas frame from a shared texture. */
@:access(openfl.display.DisplayObject)
class RuntimeShaderCamera
{
	static function parameter(shader:Shader):ShaderParameter<Float>
		return shader == null ? null : cast Reflect.field(shader.data, '_camSize');

	static function valid(rect:Array<Float>):Bool
		return rect != null && rect.length >= 4 && Math.isFinite(rect[0]) && Math.isFinite(rect[1])
			&& Math.isFinite(rect[2]) && Math.isFinite(rect[3]) && rect[2] > 0 && rect[3] > 0;

	static function sameRect(a:Array<Float>, b:Array<Float>):Bool
	{
		if (a == null || b == null || a.length < 4 || b.length < 4) return false;
		for (i in 0...4) if (a[i] != b[i]) return false;
		return true;
	}

	static function state(shader:Shader):RuntimeShaderCameraState
		return Std.isOfType(shader, RuntimeShaderCameraHost)
			? (cast shader:RuntimeShaderCameraHost).getCameraUniformState() : null;

	static function sameSnapshot(snapshot:Array<Float>, expected:Array<Float>):Bool
	{
		if (snapshot == null || expected == null || snapshot.length < 4 || expected.length < 4) return false;
		// ShaderBuffer stores 32-bit floats; ShaderData uses Haxe's Float.
		for (i in 0...4)
			if (Math.abs(snapshot[i] - expected[i]) > Math.max(1, Math.abs(expected[i])) * 0.0000002) return false;
		return true;
	}

	static function automatic(shader:Shader, field:ShaderParameter<Float>, rect:Array<Float>):Void
	{
		var saved = state(shader);
		if (saved != null)
		{
			// An explicit replacement or in-place edit belongs to the author.
			if (!saved.active || field.value != saved.automatic || !sameRect(field.value, saved.expected))
				saved.authored = field.value;
			saved.active = true;
			saved.automatic = rect;
			saved.expected = rect.copy();
		}
		field.value = rect;
	}

	/** Camera dimensions only belong to the current uniform upload. Leaving
	 * them on ShaderData would make a later sprite buffer mistake an automatic
	 * camera rectangle for an authored atlas rectangle. State lives on the
	 * shader itself, with no global map retaining shaders or cameras. */
	public static function restore(shader:Shader):Void
	{
		var saved = state(shader);
		if (saved == null || !saved.active) return;
		var field = parameter(shader);
		if (field != null && field.value == saved.automatic && sameRect(field.value, saved.expected))
			field.value = saved.authored;
		saved.active = false;
		saved.automatic = saved.expected = saved.authored = null;
	}

	/** Matches cne-flixel's FlxCamera.update/setCamSize contract. initialZoom
	 * determines the viewport; changing the live scene zoom does not resize it. */
	public static function cameraRect(camera:FlxCamera, ?pixelRatio:Float):Array<Float>
	{
		if (camera == null) return null;
		if (pixelRatio == null)
		{
			var stage = FlxG.game == null ? null : FlxG.stage;
			pixelRatio = stage != null && stage.window != null ? stage.window.scale : 1;
		}
		if (!Math.isFinite(pixelRatio) || pixelRatio <= 0) pixelRatio = 1;
		var scale = FlxG.scaleMode == null ? null : FlxG.scaleMode.scale;
		var rect:Array<Float> = [0, 0,
			camera.width * camera.initialZoom * (scale == null ? 1 : scale.x) * pixelRatio,
			camera.height * camera.initialZoom * (scale == null ? 1 : scale.y) * pixelRatio];
		return valid(rect) ? rect : null;
	}

	public static function bindFilter(shader:Shader, camera:FlxCamera):Void
	{
		var field = parameter(shader);
		if (field == null) return;
		var rect = cameraRect(camera);
		if (rect != null) automatic(shader, field, rect);
	}

	static function bitmapRect(bitmap:BitmapData):Array<Float>
		return bitmap != null && bitmap.width > 0 && bitmap.height > 0
			? [0, 0, bitmap.width, bitmap.height] : null;

	static function ownsInput(camera:FlxCamera, bitmap:BitmapData):Bool
	{
		var sprite = camera.flashSprite;
		return bitmap != null && sprite != null && (sprite.__cacheBitmapData == bitmap
			|| sprite.__cacheBitmapData2 == bitmap || sprite.__cacheBitmapData3 == bitmap);
	}

	/** Called after OpenFL binds the actual input and before uniform upload.
	 * Matching the cache object distinguishes a shader reused by two cameras.
	 * A non-camera bitmap must never inherit another camera's rectangle. */
	public static function update(shader:Shader):Void
	{
		var field = parameter(shader);
		if (field == null) return;
		var sampler:Dynamic = Reflect.field(shader.data, 'bitmap');
		var bitmap:BitmapData = sampler == null ? null : sampler.input;
		var soleCamera:FlxCamera = null;
		var cameraCount = 0;
		if (FlxG.cameras != null && FlxG.cameras.list != null)
			for (camera in FlxG.cameras.list)
			{
				if (camera == null || !camera.filtersEnabled || camera.filters == null) continue;
				var attached = false;
				for (filter in camera.filters)
					if (Std.isOfType(filter, ShaderFilter) && (cast filter:ShaderFilter).shader == shader)
					{ attached = true; break; }
				if (!attached) continue;
				soleCamera = camera;
				cameraCount++;
				if (ownsInput(camera, bitmap))
				{
					bindFilter(shader, camera);
					return;
				}
			}
		// An unbound shader can still be initialized before its first render.
		// Once an input exists, its identity is required for camera ownership.
		if (bitmap == null && cameraCount == 1)
		{
			bindFilter(shader, soleCamera);
			return;
		}
		if (!valid(field.value))
		{
			var rect = bitmapRect(bitmap);
			if (rect != null) automatic(shader, field, rect);
		}
	}

	/** Sprite drawing uploads a ShaderBuffer snapshot, not live ShaderData.
	 * Preserve an authored rectangle in that snapshot and add one override for
	 * an otherwise unbound whole-image input. Repeated draws replace the same
	 * override instead of accumulating entries. */
	public static function updateBuffer(shader:Shader, buffer:ShaderBuffer):Void
	{
		if (parameter(shader) == null || buffer == null) return;
		var authored:Array<Float> = null;
		var overrideIndex = -1;
		for (i in 0...buffer.overrideFloatCount)
			if (buffer.overrideFloatNames[i] == '_camSize')
			{
				if (valid(buffer.overrideFloatValues[i])) return;
				overrideIndex = i;
				break;
			}
		for (i in 0...buffer.paramFloatCount)
			if (buffer.paramRefs_Float[i].name == '_camSize')
			{
				var index = buffer.paramBoolCount + i;
				var start = buffer.paramPositions[index];
				if (buffer.paramData != null && buffer.paramLengths[index] >= 4)
				{
					var snapshot:Array<Float> = [buffer.paramData[start], buffer.paramData[start + 1],
						buffer.paramData[start + 2], buffer.paramData[start + 3]];
					if (valid(snapshot))
					{
						var saved = state(shader);
						if (saved == null || !saved.active || !sameSnapshot(snapshot, saved.expected)
							|| parameter(shader).value != saved.automatic) return;
						// Also handle a buffer captured during a still-active filter
						// pass: automatic dimensions must not become sprite bounds.
						if (valid(saved.authored)) authored = saved.authored.copy();
					}
				}
				break;
			}
		var bitmap:BitmapData = null;
		for (i in 0...buffer.inputCount)
			if (buffer.inputRefs[i] != null && buffer.inputRefs[i].name == 'bitmap')
			{ bitmap = buffer.inputs[i]; break; }
		var rect = authored == null ? bitmapRect(bitmap) : authored;
		if (rect == null) return;
		if (overrideIndex >= 0) buffer.overrideFloatValues[overrideIndex] = rect;
		else buffer.addFloatOverride('_camSize', rect);
	}
}

interface RuntimeShaderCameraHost
{
	// A method dispatches through the hxcpp interface vtable. A variable here
	// can be emitted as a field access on the caller's base Shader type.
	public function getCameraUniformState():RuntimeShaderCameraState;
}

class RuntimeShaderCameraState
{
	public var active:Bool = false;
	public var automatic:Array<Float> = null;
	public var expected:Array<Float> = null;
	public var authored:Array<Float> = null;
	public function new() {}
}
