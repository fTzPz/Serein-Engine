package objects;

#if flxanimate
import backend.NativeSong;
import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import haxe.Json;

/**
 * Attach a small private atlas page to the existing mouth symbol. Its parent
 * retains the pose transform, masks, player flip and stage shader. Only this
 * page changes during playback; source bitmaps and cached JSON stay untouched.
 */
@:access(backend.Paths)
class DinerMouth {
	static inline var SIZE = 80;
	final sakura:Bool;
	final cues:Array<Dynamic>;
	final shapes:Array<Dynamic>;
	final symbols:Map<String,Dynamic> = [];
	final crops:Map<String,BitmapData> = [];
	final page:FlxGraphic;
	final surface:BitmapData;
	var previous:Int = -1;
	var previousPose:String;
	public var singing = false;

	static function list(value:Dynamic):Array<Dynamic> {
		if (!Std.isOfType(value,Array)) throw 'Missing mouth timeline';
		return cast value;
	}

	static function frames(symbol:Dynamic):Array<Dynamic>
		return list(symbol.TL.L[0].FR);

	static function transform(values:Array<Float>):Matrix {
		if (values == null || values.length != 6) throw 'Missing mouth matrix';
		for (v in values) if (!Math.isFinite(v)) throw 'Invalid mouth matrix';
		return new Matrix(values[0],values[1],values[2],values[3],values[4],values[5]);
	}

	public static function attach(actor:String, path:String, target:FlxAnimate):DinerMouth {
		if ((actor != 'sserafim-sakura' && actor != 'sserafim-yunjin')
			|| !path.endsWith('/characters/' + actor + '/' + actor)) return null;
		var sakura = actor == 'sserafim-sakura';
		var lip = NativeSong.stageAtlas('sserafim',sakura ? 'sserafim-lipsync' : 'sserafim-lipsync-yunjin');
		if (lip == null) return null;
		return new DinerMouth(path,lip,target,sakura);
	}

	function new(path:String,lip:String,target:FlxAnimate,sakura:Bool) {
		this.sakura = sakura;
		var data:Dynamic = Json.parse(Paths.stripBOM(Paths.getAnimateAtlasAnimationJson(lip)));
		for (item in list(data.SD.S)) symbols.set(item.SN,item);
		cues = frames(symbols.get('lip sync all'));
		shapes = frames(symbols.get('all mouths LSFM'));
		var keys = Paths.getAnimateAtlasPageKeys(lip);
		if (keys.length != 1 || cues.length == 0 || shapes.length == 0) throw 'Missing mouth sprites';
		var sheet = Paths.image(keys[0],null,false);
		var map:Dynamic = Json.parse(Paths.stripBOM(Paths.getAnimateAtlasSpriteJsons(lip)[0]));
		for (entry in list(map.ATLAS.SPRITES)) {
			var s = entry.SPRITE;
			if (s.rotated == true || s.w < 1 || s.h < 1 || s.w > 256 || s.h > 256
				|| s.x < 0 || s.y < 0 || s.x+s.w > sheet.width || s.y+s.h > sheet.height)
				throw 'Invalid mouth crop';
			var bitmap = new BitmapData(s.w,s.h,true,0);
			bitmap.copyPixels(sheet.bitmap,new Rectangle(s.x,s.y,s.w,s.h),new Point());
			crops.set(Std.string(s.name),bitmap);
		}
		var actor:Dynamic = Json.parse(Paths.stripBOM(Paths.getAnimateAtlasAnimationJson(path)));
		var marker = sakura ? 'mouth edit' : 'mouth yunjin';
		var found = false;
		for (item in list(actor.SD.S)) if (item.SN == marker) {
			// Slot position is relative to the original 33px placeholder.
			var dx:Float = 16.5 - SIZE / 2;
			var dy:Float = (sakura ? 8.5 : 11.0) - SIZE / 2;
			frames(item)[0].E = [{ASI:{N:'serein-mouth',MX:[1.0,0.0,0.0,1.0,dx,dy]}}];
			found = true;
		}
		if (!found) throw 'Missing mouth anchor';
		var images = [for (key in Paths.getAnimateAtlasPageKeys(path)) Paths.image(key)];
		var pages = Paths.getAnimateAtlasSpriteJsons(path);
		surface = new BitmapData(SIZE,SIZE,true,0);
		page = FlxGraphic.fromBitmapData(surface,false,null,false);
		page.destroyOnNoUse = false;
		images.push(page);
		pages.push(Json.stringify({ATLAS:{SPRITES:[{SPRITE:{name:'serein-mouth',x:0,y:0,w:SIZE,h:SIZE,rotated:false}}]},
			meta:{image:'serein-mouth.png',format:'RGBA8888',size:{w:SIZE,h:SIZE},resolution:'1'}}));
		try {
			sample(0,'idle');
			target.loadAtlasPages(images,pages,Json.stringify(actor));
		} catch (error:Dynamic) {
			dispose();
			throw error;
		}
	}

	// Binary search also covers seeks and restarts. Never step through a long pause.
	public function sample(timeMs:Float,pose:String):Void {
		var frame = singing && Math.isFinite(timeMs) ? Std.int(Math.max(0,Math.floor(timeMs*0.024)-1)) : 0;
		var lo = 0, hi = cues.length;
		while (lo + 1 < hi) {
			var mid = (lo + hi) >> 1;
			if (cues[mid].I <= frame) lo = mid; else hi = mid;
		}
		if (previous == lo && previousPose == pose) return;
		var step:Dynamic = cues[lo].E[0].SI;
		var part:Dynamic = step.SN == 'all mouths LSFM' ? shapes[step.FF].E[0] : step;
		var inner = new Matrix();
		if (part.SI != null) {
			inner = transform(part.SI.MX);
			part = frames(symbols.get(part.SI.SN))[0].E[0];
		} else if (step.SN != 'all mouths LSFM') {
			part = frames(symbols.get(step.SN))[0].E[0];
		}
		var image = crops.get(Std.string(part.ASI.N));
		if (image == null) throw 'Missing mouth sprite';
		var m = transform(part.ASI.MX);
		m.concat(inner);
		m.concat(transform(step.MX));
		// The authored timeline places the neutral registration point at (-43,-4.15).
		m.translate(43-17.95,4.15-12.25);
		var adjustment:Array<Int> = sakura ? switch (pose) {
			case 'singUP': [8,1,-15];
			case 'singRIGHT': [7,2,-15];
			case 'singDOWN': [6,3,-15];
			case 'singUP-joint': [10,-1,-14];
			case 'singRIGHT-joint': [6,3,-15];
			case 'singDOWN-joint': [5,5,-15];
			case 'singLEFT-joint': [7,2,-16];
			default: [7,2,-14];
		} : switch (pose) {
			case 'singUP': [6,8,22];
			case 'singLEFT','singRIGHT': [6,8,23];
			default: [8,6,23];
		};
		if (sakura) m.scale(-1,1);
		m.rotate(adjustment[2]*Math.PI/180);
		m.translate(SIZE/2+(sakura ? 7 : 8)-adjustment[0],SIZE/2+(sakura ? 2 : 6)-adjustment[1]);
		surface.fillRect(surface.rect,0);
		surface.draw(image,m,null,null,null,true);
		previous = lo;
		previousPose = pose;
	}

	public function dispose():Void {
		for (bitmap in crops) bitmap.dispose();
		crops.clear();
		page.destroy();
	}
}
#end
