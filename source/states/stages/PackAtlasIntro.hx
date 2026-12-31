package states.stages;

import backend.NativeSong;
#if flxanimate
import psychlua.ModchartAnimateSprite;
#end

/** Playback of an installed stage atlas. The state owns the display objects. */
class PackAtlasIntro {
	public var active(default,null) = false;
	var clock:Float = 0;
	var sound:FlxSound;
	var playedSound = false;
	var done:Void->Void;
	var hint:FlxText;
	var hold:Float = 0;
	var savedZoom:Float;
	var savedX:Float;
	var savedY:Float;
	var transition:Void->Void;
	var switched = false;
	var rising = false;
	#if flxanimate
	var main:ModchartAnimateSprite;
	var layers:Array<ModchartAnimateSprite> = [];

	function layer(id:String,x:Float,y:Float,scroll:Float):Void {
		var key = NativeSong.stageAtlas('sserafim','cutscene/'+id);
		if (key == null) return;
		var sprite = new ModchartAnimateSprite(x,y);
		try {
			Paths.loadAnimateAtlas(sprite,key);
			sprite.autoDeactivateOnFinish = false;
			for (label in ['static','getup']) {
				if (!objects.Character.registerAnimateAnimation(sprite,{
					name:label,anim:label,indices:[],fps:24,loop:false,offsets:[0,0],atlasAnimType:'framelabel'
				},label)) throw 'Missing label '+label;
			}
			sprite.scrollFactor.set(scroll,scroll);
			sprite.visible = false;
			sprite.active = false;
			PlayState.instance.add(sprite);
			layers.push(sprite);
		} catch (error:Dynamic) {
			trace('[Stage layer] '+id+' '+Std.string(error));
			sprite.destroy();
		}
	}
	#end

	public function new() {}

	public function resumeScene():Void {
		#if flxanimate
		if (layers.length > 0 || PlayState.instance == null) return;
		layer('gf-get-up',655,-104,0.95);
		layer('bf-get-up',1220,531,0.99);
		for (sprite in layers) sprite.playAnim('getup',true,false,23);
		#end
	}

	public function begin(callback:Void->Void, reveal:Void->Void):Bool {
		#if flxanimate
		var game = PlayState.instance;
		if (active || game == null || game.camFollow == null || game.skipCountdown || PlayState.startOnTime>0) return false;
		var key = NativeSong.stageAtlas('sserafim','cutscene/cutscene-main');
		if (key == null) return false;
		try {
			main = new ModchartAnimateSprite(-395,10);
			Paths.loadAnimateAtlas(main,key);
			main.anim.addBySymbol('intro',main.anim.stageInstance.symbol.name,24,false);
			if (main.anim.getByName('intro') == null) throw 'Empty intro symbol';
			main.playAnim('intro',true);
			main.scrollFactor.set(0.94,0.94);
			hint = new FlxText(FlxG.width-300,FlxG.height-72,280,'HOLD TO SKIP',22);
			hint.setFormat(Paths.font('vcr.ttf'),22,FlxColor.WHITE,RIGHT,OUTLINE,FlxColor.BLACK);
			hint.cameras = [game.camOther];
			hint.scrollFactor.set();
			game.add(main);
			game.add(hint);
		} catch (error:Dynamic) {
			trace('[Stage intro] ' + Std.string(error));
			if (main != null) { game.remove(main,true); main.destroy(); main = null; }
			if (hint != null) { game.remove(hint,true); hint.destroy(); hint = null; }
			return false;
		}
		layer('gf-get-up',655,-104,0.95);
		layer('bf-get-up',1220,531,0.99);
		transition = reveal;
		savedZoom = game.camGame.zoom;
		savedX = game.camFollow.x;
		savedY = game.camFollow.y;
		done = callback;
		active = true;
		return true;
		#else
		return false;
		#end
	}

	public function tick(elapsed:Float):Void {
		if (!active) return;
		var game = PlayState.instance;
		if (game == null || game.paused) { hold = 0; return; }
		clock += elapsed;
		var pressed = false;
		#if FLX_KEYBOARD
		pressed = FlxG.keys.pressed.ENTER || FlxG.keys.pressed.SPACE;
		#end
		#if FLX_TOUCH
		for (touch in FlxG.touches.list)
			if (touch.pressed && touch.screenX >= FlxG.width-320 && touch.screenY >= FlxG.height-112) pressed = true;
		#end
		hold = pressed ? hold+elapsed : 0;
		hint.alpha = 0.62 + 0.38*Math.min(1,hold);
		if (!playedSound && clock >= 14.5/24) {
			playedSound = true;
			sound = NativeSong.stageSound('sserafim','cutscene/start-cutscene');
			if (sound != null) sound.onComplete = () -> { sound = null; };
		}
		var pan = FlxEase.circOut(Math.min(1,clock/3));
		game.camFollow.setPosition(660,-200+500*pan);
		game.camGame.zoom = 0.5+0.2*pan;
		#if flxanimate
		if (!switched && clock >= 563/24) {
			switched = true;
			main.kill();
			if (transition != null) transition();
			if (ClientPrefs.data.flashing) game.camGame.flash(FlxColor.WHITE,1.25);
		}
		if (clock>=650/24) {
			game.camFollow.setPosition(1070,470);
			game.camGame.zoom = 0.7-0.15*FlxEase.circOut(Math.min(1,(clock-650/24)/3));
			for (sprite in layers) if (!sprite.visible) sprite.playAnim('static',true);
		}
		if (!rising && clock>=710/24) {
			rising = true;
			for (sprite in layers) sprite.playAnim('getup',true);
		}
		#end
		// Finite watchdog also covers an atlas without a completion callback.
		if (hold >= 1 || clock >= 730/24) {
			var callback = done;
			#if flxanimate
			if (!rising) for (sprite in layers) sprite.playAnim('getup',true,false,23);
			#end
			closeIntro();
			game.camFollow.setPosition(savedX,savedY);
			game.camGame.zoom = savedZoom;
			if (callback != null && !game.transitioning) callback();
		}
	}

	public function pauseAudio():Void {
		hold = 0;
		if (active && sound != null) sound.pause();
	}

	public function resumeAudio():Void {
		if (active && sound != null) sound.resume();
	}

	public function hideActors():Void {
		#if flxanimate
		for (sprite in layers) sprite.kill();
		layers.resize(0);
		#end
	}

	public function dispose():Void {
		closeIntro();
		hideActors();
	}

	function closeIntro():Void {
		transition = null;
		active = false;
		done = null;
		if (sound != null && sound.exists) { sound.onComplete = null; sound.stop(); }
		sound = null;
		if (hint != null) hint.kill();
		#if flxanimate
		if (main != null) main.kill();
		#end
	}
}
