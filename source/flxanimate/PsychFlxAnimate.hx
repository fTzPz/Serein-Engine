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
		var opacity = CharacterShadowData.opacity(settings);
		var sx = CharacterShadowData.component(settings.scale,0,1,0,10);
		var sy = CharacterShadowData.component(settings.scale,1,0.4,0,10);
		if (opacity <= 0 || alpha <= 0 || sx == 0 || sy == 0) return;
		var oldX = x, oldY = y, oldWidth = width, oldHeight = height;
		var oldFrameWidth = frameWidth, oldFrameHeight = frameHeight;
		var oldRect = _flashRect.clone();
		var oldShader = shader;
		var oldSkipFilters = anim.metadata.skipFilters;
		var projection = new FlxMatrix();
		if(flipX != settings.flipX) {projection.a = -1; projection.tx = width;}
		if(flipY != settings.flipY) {projection.d = -1; projection.ty = height;}
		projection.translate(-origin.x, -origin.y);
		projection.scale(sx, sy);
		projection.concat(new FlxMatrix(1, Math.tan(CharacterShadowData.component(settings.skew,1,0,-89,89) * Math.PI / 180), Math.tan(CharacterShadowData.component(settings.skew,0,0,-89,89) * Math.PI / 180), 1));
		projection.translate(origin.x, origin.y);
		x += CharacterShadowData.component(settings.offset,0,5,-9000,9000);
		y += CharacterShadowData.component(settings.offset,1,240,-9000,9000);
		shader = null;
		anim.metadata.skipFilters = true;
		_flashRect.setEmpty();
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

	/** Keep every page attached to its own graphic. Publish only a complete atlas. */
	public function loadAtlasPages(images:Array<flixel.graphics.FlxGraphic>, pages:Array<String>, animation:String):Void
	{
		if (animation == null || images == null || pages == null || pages.length == 0 || images.length != pages.length)
			throw 'Mismatched Animate atlas pages';
		var timeline:AnimAtlas = cast haxe.Json.parse(_removeBOM(animation));
		var joined = new FlxAnimateFrames();
		for (i in 0...pages.length) {
			if (images[i] == null || pages[i] == null) throw 'Missing Animate page ' + (i + 1);
			var raw:Dynamic = haxe.Json.parse(_removeBOM(pages[i]));
			var part = FlxAnimateFrames.fromSpriteMap(cast raw, images[i]);
			if (part == null || part.frames.length == 0) throw 'Empty Animate page ' + (i + 1);
			joined.addAtlas(part);
		}
		anim._loadAtlas(timeline);
		frames = joined;
		if (anim.curInstance != null && anim.curInstance.symbol != null)
			origin = anim.curInstance.symbol.transformationPoint;
	}

	public function loadAtlasEx(img:FlxGraphicAsset, pathOrStr:String = null, myJson:Dynamic = null)
	{
		if (img == null || pathOrStr == null || myJson == null) throw 'Incomplete Animate page';
		var animJson:AnimAtlas = null;
		if(myJson is String)
		{
			var trimmed:String = StringTools.trim(Std.string(myJson));
			trimmed = trimmed.substr(trimmed.length - 5).toLowerCase();

			if(trimmed == '.json') myJson = sys.io.File.getContent(myJson); //is a path
			animJson = cast haxe.Json.parse(_removeBOM(myJson));
		}
		else animJson = cast myJson;

		var isXml:Null<Bool> = null;
		var myData:Dynamic = pathOrStr;

		var trimmed:String = pathOrStr.trim();
		trimmed = trimmed.substr(trimmed.length - 5).toLowerCase();

		if(trimmed == '.json') //Path is json
		{
			myData = sys.io.File.getContent(pathOrStr);
			isXml = false;
		}
		else if (trimmed.substr(1) == '.xml') //Path is xml
		{
			myData = sys.io.File.getContent(pathOrStr);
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
		if (frames == null || frames.frames.length == 0) throw 'Empty Animate sprite map';
		if (anim.curInstance != null && anim.curInstance.symbol != null)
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