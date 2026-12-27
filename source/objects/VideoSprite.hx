package objects;

import flixel.addons.display.FlxPieDial;

#if hxvlc
import hxvlc.flixel.FlxVideoSprite;
#end

class VideoSprite extends FlxSpriteGroup {
	#if VIDEOS_ALLOWED
	public var finishCallback:Void->Void = null;
	public var onSkip:Void->Void = null;

	final _timeToSkip:Float = 1;
	public var holdingTime:Float = 0;
	public var videoSprite:FlxVideoSprite;
	public var skipSprite:FlxPieDial;
	public var cover:FlxSprite;
	public var canSkip(default, set):Bool = false;

	private var videoName:String;

	public var waiting:Bool = false;
	public var loaded(default, null):Bool = false;
	var finished:Bool = false;
	var formatReady:Bool = false;
	var appliedRate:Float = -1;
	#if mobile
	var skipLabel:FlxText;
	var skipFinger:Null<Int>;
	var skipPoint = new FlxPoint();
	#end
	var layoutWidth:Int = 0;
	var layoutHeight:Int = 0;
	var sourceWidth:Int = 0;
	var sourceHeight:Int = 0;

	public function new(videoName:String, isWaiting:Bool, canSkip:Bool = false, shouldLoop:Dynamic = false) {
		super();

		this.videoName = videoName;
		scrollFactor.set();
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];

		waiting = isWaiting;
		if(!waiting)
		{
			cover = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
			cover.scale.set(FlxG.width + 100, FlxG.height + 100);
			cover.screenCenter();
			cover.scrollFactor.set();
			add(cover);
		}

		try
		{
			// initialize sprites
			videoSprite = new FlxVideoSprite();
			videoSprite.antialiasing = ClientPrefs.data.antialiasing;
			add(videoSprite);
			if(canSkip) this.canSkip = true;
	
			// callbacks
			if(!shouldLoop) videoSprite.bitmap.onEndReached.add(finishVideo);
	
			videoSprite.bitmap.onFormatSetup.add(function()
			{
				if(alreadyDestroyed || finished || videoSprite == null) return;
				appliedRate = -1;
				formatReady = true;
				layoutWidth = 0;
				layoutVideo();
			});
	
			// start video and adjust resolution to screen size
			videoSprite.bitmap.onEncounteredError.add(function(message:String)
			{
				if(alreadyDestroyed || finished) return;
				trace('Video decode error: ' + message);
				#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
				if(PlayState.instance != null) PlayState.instance.addTextToDebug('Video decode error: ' + message, FlxColor.RED);
				#end
				finishVideo();
			});
			loaded = videoSprite.load(videoName, shouldLoop ? ['input-repeat=65545'] : null) && !finished && !alreadyDestroyed;
		}
		catch(error:Dynamic)
		{
			loaded = false;
			trace('Video initialization error: ' + Std.string(error));
		}

	}

	/** Contain the whole cutscene. Keep script-positioned mid-song videos under mod control. */
	function layoutVideo():Void
	{
		if (!formatReady || videoSprite == null || FlxG.width <= 0 || FlxG.height <= 0) return;
		var w = videoSprite.frameWidth;
		var h = videoSprite.frameHeight;
		if (w <= 0 || h <= 0) return;
		if (layoutWidth == FlxG.width && layoutHeight == FlxG.height && sourceWidth == w && sourceHeight == h) return;
		layoutWidth = FlxG.width;
		layoutHeight = FlxG.height;
		sourceWidth = w;
		sourceHeight = h;
		if (waiting)
			videoSprite.setGraphicSize(layoutWidth);
		else
		{
			var fit = Math.min(layoutWidth / w, layoutHeight / h);
			videoSprite.scale.set(fit, fit);
		}
		videoSprite.updateHitbox();
		videoSprite.screenCenter();
		if (cover != null)
		{
			cover.scale.set(layoutWidth + 100, layoutHeight + 100);
			cover.screenCenter();
		}
		positionSkip();
	}

	function positionSkip():Void
	{
		if (skipSprite == null) return;
		skipSprite.x = Math.max(0, FlxG.width - skipSprite.width - Math.min(80, FlxG.width * 0.0625));
		skipSprite.y = Math.max(0, FlxG.height - skipSprite.height - Math.min(72, FlxG.height * 0.1));
		#if mobile
		if (skipLabel != null) {
			skipLabel.x = Math.max(0,skipSprite.x - skipLabel.width - 12);
			skipLabel.y = skipSprite.y + (skipSprite.height - skipLabel.height) * 0.5;
		}
		#end
	}

	#if mobile
	// Only a finger that began on this control can finish the hold.
	// Keep mid-song overlays out of the gameplay hitboxes.
	function holdingSkipButton():Bool {
		if (skipLabel == null || skipSprite == null || waiting || !formatReady) return false;
		for (touch in FlxG.touches.list) {
			if (!touch.pressed || (skipFinger != null ? touch.touchPointID != skipFinger : !touch.justPressed)) continue;
			var pos = touch.getScreenPosition(camera,skipPoint);
			if (pos.x < skipLabel.x - 12 || pos.x > skipSprite.x + skipSprite.width + 12
				|| pos.y < skipSprite.y - 12 || pos.y > skipSprite.y + skipSprite.height + 12) continue;
			if (skipFinger == null || touch.justPressed) holdingTime = 0;
			skipFinger = touch.touchPointID;
			return true;
		}
		if (skipFinger != null) {
			skipFinger = null;
			holdingTime = 0;
		}
		return false;
	}
	#end

	/** Avoid sending the same playback speed to the native decoder every frame. */
	public function syncPlaybackRate(rate:Float):Void {
		if (alreadyDestroyed || finished || rate == appliedRate || rate <= 0 || !Math.isFinite(rate)
			|| videoSprite == null || videoSprite.bitmap == null) return;
		videoSprite.bitmap.rate = rate;
		appliedRate = rate;
	}

	var alreadyDestroyed:Bool = false;
	override function destroy()
	{
		if(alreadyDestroyed)
			return;
		alreadyDestroyed = true;
		finished = true;

		trace('Video destroyed');
		if(cover != null)
		{
			remove(cover);
			cover.destroy();
			cover = null;
		}
		
		finishCallback = null;
		onSkip = null;

		if(FlxG.state != null)
		{
			if(FlxG.state.members.contains(this))
				FlxG.state.remove(this);

			if(FlxG.state.subState != null && FlxG.state.subState.members.contains(this))
				FlxG.state.subState.remove(this);
		}
		super.destroy();
		videoSprite = null;
	}
	function finishVideo():Void completeVideo(false);

	function completeVideo(skipped:Bool):Void
	{
		if (!alreadyDestroyed && !finished)
		{
			finished = true;
			var callback = skipped && onSkip != null ? onSkip : finishCallback;
			finishCallback = null;
			onSkip = null;
			if(callback != null) callback();
			
			destroy();
		}
	}

	override function update(elapsed:Float)
	{
		if (alreadyDestroyed || finished) return;
		if (!waiting || layoutWidth == 0) layoutVideo();
		if(canSkip)
		{
			var holding = Controls.instance.pressed('accept');
			#if mobile
			holding = holdingSkipButton() || holding;
			#end
			if (holding)
			{
				holdingTime = Math.max(0, Math.min(_timeToSkip, holdingTime + elapsed));
			}
			else if (holdingTime > 0)
			{
				holdingTime = Math.max(0, FlxMath.lerp(holdingTime, -0.1, FlxMath.bound(elapsed * 3, 0, 1)));
			}
			updateSkipAlpha();

			if(holdingTime >= _timeToSkip)
			{
				completeVideo(true);
				trace('Skipped video');
				return;
			}
		}
		super.update(elapsed);
	}

	public function canSkipFromPause():Bool
	{
		return canSkip
			&& !finished
			&& !alreadyDestroyed
			&& videoSprite != null
			&& videoSprite.bitmap != null;
	}
	public function skipFromPause():Bool
	{
		if (!canSkipFromPause()) return false;
		completeVideo(true);
		return true;
	}
	function set_canSkip(newValue:Bool)
	{
		canSkip = newValue;
		if(canSkip)
		{
			if(skipSprite == null)
			{
				skipSprite = new FlxPieDial(0, 0, 40, FlxColor.WHITE, 40, true, 24);
				skipSprite.replaceColor(FlxColor.BLACK, FlxColor.TRANSPARENT);
				#if mobile
				if (!waiting) {
					skipLabel = new FlxText(0,0,180,'HOLD TO SKIP',20);
					skipLabel.alignment = RIGHT;
					skipLabel.setBorderStyle(OUTLINE,FlxColor.BLACK,2);
					skipLabel.scrollFactor.set();
					add(skipLabel);
				}
				#end
				positionSkip();
				skipSprite.amount = 0;
				add(skipSprite);
			}
		}
		else if(skipSprite != null)
		{
			#if mobile
			skipFinger = null;
			if (skipLabel != null) {
				remove(skipLabel);
				skipLabel.destroy();
				skipLabel = null;
			}
			#end
			holdingTime = 0;
			remove(skipSprite);
			skipSprite.destroy();
			skipSprite = null;
		}
		return canSkip;
	}

	function updateSkipAlpha()
	{
		if(skipSprite == null) return;

		skipSprite.amount = Math.min(1, Math.max(0, (holdingTime / _timeToSkip) * 1.025));
		skipSprite.alpha = FlxMath.remapToRange(skipSprite.amount, 0.025, 1, 0, 1);
	}

	public function play():Bool return !alreadyDestroyed && videoSprite != null && videoSprite.play();
	public function resume():Void {
		appliedRate = -1;
		videoSprite?.resume();
	}
	public function pause():Void {
		#if mobile
		skipFinger = null;
		#end
		holdingTime = 0;
		updateSkipAlpha();
		videoSprite?.pause();
	}
	#end
}
