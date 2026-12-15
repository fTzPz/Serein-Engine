package flxanimate;

import flixel.util.FlxDestroyUtil;
import flixel.system.FlxAssets.FlxGraphicAsset;
import flxanimate.frames.FlxAnimateFrames;
import flxanimate.data.AnimationData;
import flxanimate.FlxAnimate as OriginalFlxAnimate;

import backend.CharacterShadowData;
import backend.CharacterShadowData.CharacterShadowSettings;
import flixel.math.FlxMatrix;
import openfl.geom.ColorTransform;
@:access(flxanimate.FlxAnimate)
class PsychFlxAnimate extends OriginalFlxAnimate
{
	/** Project the same live atlas instance, then restore it for its normal draw. */
	public function drawShadow(settings:CharacterShadowSettings):Void
	{
		if(!settings.enabled || anim.curInstance == null || anim.curSymbol == null) return;
		var oldX = x, oldY = y, oldWidth = width, oldHeight = height;
		var oldFrameWidth = frameWidth, oldFrameHeight = frameHeight;
		var oldRect = _flashRect.clone();
		var oldShader = shader;
		var oldSkipFilters = anim.metadata.skipFilters;
		var projection = new FlxMatrix();
		if(flipX != settings.flipX) {projection.a = -1; projection.tx = width;}
		if(flipY != settings.flipY) {projection.d = -1; projection.ty = height;}
		projection.translate(-origin.x, -origin.y);
		projection.scale(settings.scale[0], settings.scale[1]);
		projection.concat(new FlxMatrix(1, Math.tan(settings.skew[1] * Math.PI / 180), Math.tan(settings.skew[0] * Math.PI / 180), 1));
		projection.translate(origin.x, origin.y);
		x += settings.offset[0];
		y += settings.offset[1];
		shader = null;
		anim.metadata.skipFilters = true;
		_flashRect.setEmpty();
		var opacity = CharacterShadowData.opacity(settings);
		var tint = new ColorTransform(0, 0, 0, alpha * opacity);
		if(settings.reflection == true)
		{
			// Use a separate transform: the regular atlas draw must retain its tint.
			var base = colorTransform;
			tint = base == null ? new ColorTransform(1, 1, 1, alpha * opacity)
				: new ColorTransform(base.redMultiplier, base.greenMultiplier, base.blueMultiplier,
					base.alphaMultiplier * opacity, base.redOffset, base.greenOffset, base.blueOffset,
					base.alphaOffset * opacity);
		}
		var error:Dynamic = null;
		var failed = false;
		try parseElement(anim.curInstance, projection, tint, null, cameras, scrollFactor) catch(e:Dynamic) {error = e; failed = true;}
		x = oldX; y = oldY; width = oldWidth; height = oldHeight;
		frameWidth = oldFrameWidth; frameHeight = oldFrameHeight;
		_flashRect.copyFrom(oldRect);
		shader = oldShader;
		anim.metadata.skipFilters = oldSkipFilters;
		if(failed) throw error;
	}

	public function loadAtlasEx(img:FlxGraphicAsset, pathOrStr:String = null, myJson:Dynamic = null)
	{
		var animJson:AnimAtlas = null;
		if(myJson is String)
		{
			var trimmed:String = pathOrStr.trim();
			trimmed = trimmed.substr(trimmed.length - 5).toLowerCase();

			if(trimmed == '.json') myJson = File.getContent(myJson); //is a path
			animJson = cast haxe.Json.parse(_removeBOM(myJson));
		}
		else animJson = cast myJson;

		var isXml:Null<Bool> = null;
		var myData:Dynamic = pathOrStr;

		var trimmed:String = pathOrStr.trim();
		trimmed = trimmed.substr(trimmed.length - 5).toLowerCase();

		if(trimmed == '.json') //Path is json
		{
			myData = File.getContent(pathOrStr);
			isXml = false;
		}
		else if (trimmed.substr(1) == '.xml') //Path is xml
		{
			myData = File.getContent(pathOrStr);
			isXml = true;
		}
		myData = _removeBOM(myData);

		// Automatic if everything else fails
		switch(isXml)
		{
			case true:
				myData = Xml.parse(myData);
			case false:
				myData = haxe.Json.parse(myData);
			case null:
				try
				{
					myData = haxe.Json.parse(myData);
					isXml = false;
					//trace('JSON parsed successfully!');
				}
				catch(e)
				{
					myData = Xml.parse(myData);
					isXml = true;
					//trace('XML parsed successfully!');
				}
		}

		anim._loadAtlas(animJson);
		if(!isXml) frames = FlxAnimateFrames.fromSpriteMap(cast myData, img);
		else frames = FlxAnimateFrames.fromSparrow(cast myData, img);
		origin = anim.curInstance.symbol.transformationPoint;
	}

	override function draw()
	{
		if(anim.curInstance == null || anim.curSymbol == null) return;
		super.draw();
	}

	override function destroy()
	{
		try
		{
			super.destroy();
		}
		catch(e:haxe.Exception)
		{
			anim.curInstance = FlxDestroyUtil.destroy(anim.curInstance);
			anim.stageInstance = FlxDestroyUtil.destroy(anim.stageInstance);
			//anim.metadata = FlxDestroyUtil.destroy(anim.metadata);
			anim.metadata.destroy();
			anim.symbolDictionary = null;
		}
	}

	function _removeBOM(str:String) //Removes BOM byte order indicator
	{
		if (str.charCodeAt(0) == 0xFEFF) str = str.substr(1); //myData = myData.substr(2);
		return str;
	}

	public function pauseAnimation()
	{
		if(anim.curInstance == null || anim.curSymbol == null) return;
		anim.pause();
	}
	public function resumeAnimation()
	{
		if(anim.curInstance == null || anim.curSymbol == null) return;
		anim.play();
	}
}