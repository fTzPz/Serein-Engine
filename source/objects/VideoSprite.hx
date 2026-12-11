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
				if(alreadyDestroyed || videoSprite == null) return;
				/*
				#if hxvlc
				var wd:Int = videoSprite.bitmap.formatWidth;
				var hg:Int = videoSprite.bitmap.formatHeight;
				trace('Video Resolution: ${wd}x${hg}');
				videoSprite.scale.set(FlxG.width / wd, FlxG.height / hg);
				#end
				*/
				videoSprite.setGraphicSize(FlxG.width);
				videoSprite.updateHitbox();
				videoSprite.screenCenter();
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
			loaded = videoSprite.load(videoName, shouldLoop ? ['input-repeat=65545'] : null);
		}
		catch(error:Dynamic)
		{
			loaded = false;
			trace('Video initialization error: ' + Std.string(error));
		}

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
	function finishVideo()
	{
		if (!alreadyDestroyed && !finished)
		{
			finished = true;
			var callback = finishCallback;
			finishCallback = null;
			onSkip = null;
			if(callback != null) callback();
			
			destroy();
		}
	}

	override function update(elapsed:Float)
	{
		if(canSkip)
		{
			if(Controls.instance.pressed('accept'))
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
				var callback = onSkip;
				onSkip = null;
				finishCallback = null;
				if(callback != null) callback();
				finishVideo();
				trace('Skipped video');
				return;
			}
		}
		super.update(elapsed);
	}

	public function canSkipFromPause():Bool
	{
		return canSkip
			&& !alreadyDestroyed
			&& videoSprite != null
			&& videoSprite.bitmap != null;
	}
	public function skipFromPause():Bool {
        if(!canSkipFromPause()) return false;
        var callback=onSkip;onSkip=null;finishCallback=null;
        if(callback!=null) callback();finishVideo();return true;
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
				skipSprite.x = FlxG.width - (skipSprite.width + 80);
				skipSprite.y = FlxG.height - (skipSprite.height + 72);
				skipSprite.amount = 0;
				add(skipSprite);
			}
		}
		else if(skipSprite != null)
		{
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
	public function resume() videoSprite?.resume();
	public function pause() videoSprite?.pause();
	#end
}
