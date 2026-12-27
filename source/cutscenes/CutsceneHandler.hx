package cutscenes;

import flixel.FlxBasic;
import flixel.util.FlxDestroyUtil;
import flixel.addons.display.FlxPieDial;

typedef CutsceneEvent = {
	var time:Float;
	var func:Void->Void;
}

class CutsceneHandler extends FlxBasic
{
	public var timedEvents:Array<CutsceneEvent> = [];
	public var skipCallback:Void->Void = null;
	public var onStart:Void->Void = null;
	public var endTime:Float = 0;
	public var objects:Array<FlxSprite> = [];
	public var music:String = null;

	final _timeToSkip:Float = 1;
	var _canSkip:Bool = false;
	public var holdingTime:Float = 0;
	public var skipSprite:FlxPieDial;
	public var finishCallback:Void->Void = null;

	public function new(canSkip:Bool = true)
	{
		super();

		timer(0, function()
		{
			if(music != null)
			{
				FlxG.sound.playMusic(Paths.music(music), 0, false);
				FlxG.sound.music.fadeIn();
			}
			if(onStart != null) onStart();
		});
		FlxG.state.add(this);

		this._canSkip = canSkip;
		if(canSkip)
		{
			skipSprite = new FlxPieDial(0, 0, 40, FlxColor.WHITE, 40, true, 24);
			skipSprite.replaceColor(FlxColor.BLACK, FlxColor.TRANSPARENT);
			skipSprite.x = FlxG.width - (skipSprite.width + 80);
			skipSprite.y = FlxG.height - (skipSprite.height + 72);
			skipSprite.amount = 0;
			skipSprite.cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
			FlxG.state.add(skipSprite);
		}
	}

	private var cutsceneTime:Float = 0;
	private var firstFrame:Bool = false;
	private var closed:Bool = false;
	private var disposed:Bool = false;
	override function update(elapsed)
	{
		super.update(elapsed);

		var owner = PlayState.instance;
		if (closed || owner == null || FlxG.state != owner || owner.paused || owner.subState != null) return;
		if (!firstFrame)
		{
			firstFrame = true;
			return;
		}

		if (!Math.isFinite(elapsed) || elapsed < 0) return;
		cutsceneTime += elapsed;
		// Bound work if a script repeatedly schedules another zero-time event.
		var budget = 1024;
		while(timedEvents.length > 0 && timedEvents[0].time <= cutsceneTime && budget-- > 0)
		{
			var event = timedEvents.shift();
			if(event != null && event.func != null) event.func();
			if (closed || owner != PlayState.instance || FlxG.state != owner || owner.paused || owner.subState != null) return;
		}
		
		if(_canSkip && cutsceneTime > 0.1)
		{
			if(Controls.instance.pressed('accept'))
				holdingTime = Math.max(0, Math.min(_timeToSkip, holdingTime + elapsed));
			else if (holdingTime > 0)
				holdingTime = Math.max(0, FlxMath.lerp(holdingTime, -0.1, FlxMath.bound(elapsed * 3, 0, 1)));

			updateSkipAlpha();
		}

		if(endTime <= cutsceneTime || holdingTime >= _timeToSkip)
		{
			closed = true;
			var callback = holdingTime >= _timeToSkip && skipCallback != null ? skipCallback : finishCallback;
			// Some stage skip handlers explicitly call finishCallback themselves.
			if (callback != null) callback();
			if (disposed || owner != PlayState.instance || FlxG.state != owner) return;
			for (spr in objects)
			{
				if (spr == null) continue;
				spr.kill();
				owner.remove(spr);
				spr.destroy();
			}
			if (skipSprite != null) owner.remove(skipSprite);
			skipSprite = FlxDestroyUtil.destroy(skipSprite);
			owner.remove(this);
			destroy();
		}
	}

	override public function destroy():Void
	{
		if (disposed) return;
		closed = disposed = true;
		timedEvents.resize(0);
		objects.resize(0);
		onStart = finishCallback = skipCallback = null;
		super.destroy();
	}

	function updateSkipAlpha()
	{
		if(skipSprite == null) return;

		skipSprite.amount = Math.min(1, Math.max(0, (holdingTime / _timeToSkip) * 1.025));
		skipSprite.alpha = FlxMath.remapToRange(skipSprite.amount, 0.025, 1, 0, 1);
	}

	public function push(spr:FlxSprite)
	{
		if (!closed && spr != null && !objects.contains(spr)) objects.push(spr);
	}

	public function timer(time:Float, func:Void->Void)
	{
		if (closed || !Math.isFinite(time) || func == null) return;
		time = Math.max(0, time);
		// Equal-time events run in registration order, including onStart at t=0.
		var index = timedEvents.length;
		while (index > 0 && timedEvents[index - 1].time > time) index--;
		timedEvents.insert(index, {time:time, func:func});
	}
}
