package states.stages;

import backend.NativeSong;

/** Animate existing named pack props in world space. Keep the pack's own draw order. */
class PackTraffic extends BaseStage {
	final rail:Bool;
	var vehicle:FlxSprite;
	var windows:FlxSprite;
	var star:FlxSprite;
	var originalX:Float;
	var originalY:Float;
	var lastStart:Int = -100;
	var departure:Null<Float>;
	var lit:Null<Float>;
	var sound:FlxSound;
	var blowing = false;
	var colors:Array<FlxColor> = [0xFF61CBFF,0xFFFB667B,0xFF74EDC1,0xFFFFB752,0xFFB88CFA];

	public function new(stage:String) {
		rail = stage=='philly' || stage=='phillyTrainErect';
		super();
	}

	override function createPost():Void {
		vehicle = getStageObject(rail ? 'train' : 'fastCar');
		if (rail) windows = getStageObject('lights');
		else star = getStageObject('shootingStar');
		if (vehicle != null) {
			originalX = vehicle.x;
			originalY = vehicle.y;
			vehicle.visible = false;
		}
	}

	override function beatHit():Void {
		if (curBeat < 0 || inCutscene || paused) return;
		if (windows != null && curBeat%4==0 && ClientPrefs.data.flashing) {
			lit = Conductor.songPosition;
			windows.color = colors[Std.int(curBeat/4)%colors.length];
			windows.alpha = 1;
		}
		if (star != null && curBeat%12==4 && star.animation.getByName('shooting star') != null)
			star.animation.play('shooting star',true);
		if (vehicle == null || departure != null || ClientPrefs.data.lowQuality) return;
		if (rail) {
			if (curBeat%8!=4 || curBeat-lastStart<16 || !FlxG.random.bool(30)) return;
		} else if (curBeat-lastStart<5 || !FlxG.random.bool(10)) return;
		lastStart = curBeat;
		departure = Conductor.songPosition + (rail ? 4700 : 0);
		vehicle.y = rail ? originalY : originalY + FlxG.random.int(-30,30);
		stopSound();
		sound = rail ? NativeSong.stageSound('phillyTrain','train-passes')
			: NativeSong.stageSound('limoRide','car-pass-'+FlxG.random.int(1,2));
		if (sound != null) {
			sound.onComplete = () -> { sound = null; };
			#if FLX_PITCH
			sound.pitch = PlayState.instance.playbackRate;
			#end
		}
	}

	function hair(anim:String):Void {
		if (gf != null && gf.hasAnimation(anim) && !gf.getAnimName().startsWith('sing')) gf.playAnim(anim,true);
	}

	override function update(elapsed:Float):Void {
		if (paused || inCutscene) return;
		var now = Conductor.songPosition;
		if (lit != null && windows != null) {
			windows.alpha = Math.max(0,1-Math.max(0,now-lit)/Math.max(1,Conductor.crochet*3));
			if (windows.alpha <= 0) lit = null;
		}
		if (departure==null || vehicle==null || now<departure) return;
		var t = (now-departure)*0.001;
		var width = Math.max(1,vehicle.width);
		var distance = rail ? width + FlxG.width + 600 : width + FlxG.width + 2400;
		var p = t / (rail ? 1.65 : 0.48);
		if (p>=1) {
			vehicle.visible = false;
			vehicle.setPosition(originalX,originalY);
			departure = null;
			if (blowing) hair('hairFall');
			blowing = false;
			return;
		}
		if (rail && !blowing) {
			hair('hairBlow');
			blowing = true;
		}
		vehicle.visible = true;
		vehicle.x = rail ? FlxG.width+300-p*distance : -width-1200+p*distance;
	}

	function stopSound():Void {
		if (sound != null) {
			sound.onComplete = null;
			sound.stop();
			sound = null;
		}
	}

	override function openSubState(state:flixel.FlxSubState):Void {
		if (paused && sound != null) sound.pause();
	}
	override function closeSubState():Void {
		if (paused && sound != null) sound.resume();
	}
	override function destroy():Void {
		stopSound();
		super.destroy();
	}
}
