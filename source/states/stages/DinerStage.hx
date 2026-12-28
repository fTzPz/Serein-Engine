package states.stages;

import backend.NativeSong;
import objects.Character;
import objects.Note;
import serein.play.CustomTimeline.CustomFrame;
import serein.play.DinerEvents;
import shaders.DinerLighting;

/** Interprets native diner cues only when the selected pack supplies the stage. */
class DinerStage extends BaseStage {
	var actors:Array<Character>;
	var singing:Array<Bool> = [false,false,false,false,false,false];
	var parts = new Map<String,FlxSprite>();
	var sceneLight:DinerLighting;
	var castLight:DinerLighting;
	var dark:Float = 0;
	var darkFrom:Float = 0;
	var truck:Float = 0;
	var pulse:Float = 0;
	var pulseStart:Float = 0;
	var pulseTime:Float = 0;
	var pulseMax:Float = 0;
	var pulseTint:FlxColor = FlxColor.WHITE;
	var enabledLights = false;
	var colors:Array<FlxColor> = [];
	var durations:Array<Float> = [];
	var levels:Array<Float> = [];
	var clearStart:Null<Float>;
	var haze:Float = 1;
	var endClock:Float = -1;
	var endCard:FlxSprite;
	var cardSound:FlxSound;
	var secondCard = false;
	var endDone = false;
	var previousHud:Bool;
	var cinematic:PackAtlasIntro;

	public function attach(layers:Map<String,FlxSprite>,objects:Array<Dynamic>):Void {
		for (key => layer in layers) if (!backend.StageData.reservedNames.contains(key)) parts.set(key,layer);
		// Native prop IDs are case sensitive. Find the hidden floor by its texture instead of its editor nickname.
		for (prop in objects)
			if (prop.image != null && StringTools.endsWith(prop.image,'/sserafim/floor')) alpha(prop.name,1);
		actors = [extra('yunjin',-621,154,0.95),dad,extra('chaewon',687,98,0.95),
			extra('eunchae',770,675,0.97),boyfriend,gf];
		if (dad != null) dad.scrollFactor.set(0.97,0.97);
		if (boyfriend != null) boyfriend.scrollFactor.set(0.99,0.99);
		for (id in ['backTablesCutscene','burgerCutscene','truckDoor']) show(id,false);
		if (gf != null) gf.visible = false;
		if (parts.exists('truckLight1')) parts.get('truckLight1').blend = ADD;
		if (parts.exists('backLightColor')) parts.get('backLightColor').blend = ADD;
		if (ClientPrefs.data.shaders) {
			sceneLight = new DinerLighting(false);
			castLight = new DinerLighting(true);
			sceneLight.onError = _ -> detachLights();
			castLight.onError = _ -> detachLights();
			for (id => sprite in parts) if (sprite != null && sprite.shader == null
				&& !['truckLight1','truckLight2','backLightColor','backLightWhite','solidCover'].contains(id))
				sprite.shader = sceneLight;
			for (actor in actors) if (actor != null && actor.shader == null) actor.shader = castLight;
		}
		if (actors[0] != null) visibleActors([true,false,false,false,false]);
		else singing[4] = true;
		cinematic = new PackAtlasIntro();
		if (!seenCutscene && !PlayState.chartingMode && !PlayState.instance.stagePreviewMode
			&& (isStoryMode || ClientPrefs.data.freeplayPackVideos)) setStartCallback(beginIntro);
	}

	function extra(id:String,x:Float,y:Float,scroll:Float):Character {
		var key = 'sserafim-' + id;
		if (NativeSong.localJSON('characters',key)==null) return null;
		try {
			var actor = new Character(0,0,key);
			if (actor.missingCharacter || actor.curCharacter != key) { actor.destroy(); return null; }
			actor.setPosition(x-235+actor.positionArray[0],y-785+actor.positionArray[1]);
			actor.scrollFactor.set(scroll,scroll);
			var front = parts.get('frontStool');
			var index = front == null ? -1 : members.indexOf(front);
			if (index < 0) add(actor); else insert(index,actor);
			return actor;
		} catch (error:Dynamic) { trace('[Diner] ' + key + ': ' + Std.string(error)); return null; }
	}

	function show(key:String, visible:Bool):Void {
		var sprite = parts.get(key);
		if (sprite != null) sprite.visible = visible;
	}
	function alpha(key:String,value:Float):Void {
		var sprite = parts.get(key);
		if (sprite != null) sprite.alpha = unit(value);
	}
	static inline function unit(v:Float):Float return Math.max(0,Math.min(1,v));
	function visibleActors(flags:Array<Bool>):Void {
		if (flags.length < 5) return;
		for (i in 0...5) if (actors[i] != null) actors[i].visible = flags[i];
	}

	function beginIntro():Void {
		if (!cinematic.begin(finishIntro,revealStage)) { startCountdown(); return; }
		inCutscene = true;
		previousHud = camHUD.visible;
		camHUD.visible = false;
		for (id in ['truck','backTables','backStools','frontStool']) show(id,false);
		for (id in ['backTablesCutscene','burgerCutscene']) show(id,true);
		visibleActors([false,false,false,false,false]);
	}

	function revealStage():Void {
		for (id in ['truck','backTables','backStools','frontStool']) show(id,true);
		for (id in ['backTablesCutscene','burgerCutscene']) show(id,false);
		visibleActors([true,actors[0]==null,false,false,actors[0]==null]);
	}

	function finishIntro():Void {
		revealStage();
		camHUD.visible = previousHud;
		inCutscene = false;
		startCountdown();
	}

	override function createPost():Void {
		if (actors[0] == null) return;
		if (PlayState.instance.iconP2 != null) PlayState.instance.iconP2.visible = false;
	}

	override function countdownTick(count:backend.BaseStage.Countdown,num:Int):Void {
		if (!PlayState.instance.playOpponent && actors[0] != null)
			for (arrow in PlayState.instance.opponentStrums.members) if (arrow != null) arrow.visible = false;
	}

	public function sing(note:Note, player:Bool, animation:String):Bool {
		if (actors == null || note.gfNote || note.noAnimation || note.noteType == 'Hey!') return false;
		var played = false;
		for (i => actor in actors) {
			if (actor == null || !actor.visible || singing[i] != player || actor.specialAnim) continue;
			var clip = note.isSustainNote && actor.hasAnimation(animation+'-hold') ? animation+'-hold' : animation;
			if (!actor.hasAnimation(clip)) continue;
			if (!note.isSustainNote || actor.getAnimName() != clip) actor.playAnim(clip,true);
			actor.holdTimer = 0;
			played = true;
		}
		return played;
	}

	public function onCue(frame:CustomFrame):Void {
		if (!DinerEvents.names.contains(frame.name)) return;
		var params = new DinerEvents(frame.eventData.v);
		var live = !frame.isReplay && frame.elapsedMs < 250;
		switch (frame.name) {
			case 'sserafimShow' if (frame.isFirst): visibleActors(params.flags('visible'));
			case 'sserafimSing' if (frame.isFirst):
				var mask = params.flags('singing');
				if (mask.length >= 5) for (i in 0...6) singing[i] = i < mask.length && mask[i];
			case 'sserafimCover' if (frame.isFirst): alpha('solidCover',params.flag('visible') ? 1 : 0);
			case 'sserafimDark':
				if (frame.isFirst) darkFrom = dark;
				dark = unit(darkFrom + (params.number('amount') - darkFrom) * frame.eased);
			case 'sserafimLights':
				truck = ClientPrefs.data.flashing ? unit(params.number('amount') * (1-frame.eased)) : 0;
				alpha('truckLight1',truck);
				alpha('truckLight2',truck);
			case 'sserafimFlash' if (frame.isFirst && live && ClientPrefs.data.flashing):
				var duration = Math.min(5,params.number('duration'));
				if (duration > 0) camGame.flash(FlxColor.WHITE,duration);
			case 'sserafimPulseLights' if (frame.isFirst):
				var palette = params.list('colors');
				if (palette.length > 0) {
					colors = [];
					for (value in palette) {
						var color = FlxColor.fromString(value);
						if (color != null) colors.push(color);
					}
					durations = params.numbers('durations');
					levels = params.numbers('intensities');
				}
				enabledLights = ClientPrefs.data.flashing && params.flag('enabled') && colors.length>0 && levels.length>0 && durations.length>0;
				if (!enabledLights) { pulseTime = 0; setPulse(0); }
			case 'sserafimKick' if (frame.isFirst):
				var last = params.flag('final');
				var clip = last ? 'kick2' : 'kick1';
				if (actors[0]!=null && actors[0].hasAnimation(clip) && live) {
					actors[0].playAnim(clip,true);
					actors[0].specialAnim = true;
				}
				if (live) NativeSong.stageSound('sserafim',last ? 'door-kick-2' : 'door-kick-1');
				if (last) {
					clearStart = frame.startMs;
					if (cinematic != null) cinematic.hideActors();
					if (gf != null) gf.visible = true;
					if (PlayState.instance.iconP2 != null) PlayState.instance.iconP2.visible = !ClientPrefs.data.hideHud;
				}
			case 'sserafimGuitarVibration' if (frame.isFirst && live):
				#if mobile
				var ms = Std.int(Math.min(2000,params.number('duration')*1000));
				if (ClientPrefs.data.stageVibration && ms>0) lime.ui.Haptic.vibrate(0,ms);
				#end
			case 'sserafimEnd' if (frame.isFirst && live && !endDone && endClock<0):
				if (!PlayState.chartingMode && !PlayState.instance.stagePreviewMode && showCard(1)) {
					endClock = 0;
					previousHud = camHUD.visible;
					camHUD.visible = false;
					alpha('solidCover',1);
					inCutscene = true;
					playCard(1);
				}
		}
		refreshLights();
	}

	public function playingIntro():Bool return cinematic != null && cinematic.active;

	function stopCard():Void {
		if (cardSound != null) {
			cardSound.onComplete = null;
			cardSound.stop();
			cardSound = null;
		}
	}

	function playCard(number:Int):Void {
		stopCard();
		cardSound = NativeSong.stageSound('sserafim','cutscene/end-'+number);
		if (cardSound != null) {
			cardSound.onComplete = () -> { cardSound = null; };
			#if FLX_PITCH
			cardSound.pitch = PlayState.instance.playbackRate;
			#end
		}
	}

	override function openSubState(state:flixel.FlxSubState):Void {
		if (!paused) return;
		if (cinematic != null) cinematic.pauseAudio();
		if (cardSound != null) cardSound.pause();
	}

	override function closeSubState():Void {
		if (!paused) return;
		if (cinematic != null) cinematic.resumeAudio();
		if (cardSound != null) cardSound.resume();
	}

	public function waitingForCards():Bool return endClock >= 0 && !endDone;

	function showCard(number:Int):Bool {
		if (endCard != null) endCard.visible = false;
		var image = NativeSong.packImage('stages','sserafim','end/end-'+number);
		if (image == null) return false;
		if (endCard == null) {
			endCard = new FlxSprite();
			endCard.cameras = [camOther];
			endCard.scrollFactor.set();
			add(endCard);
		}
		endCard.loadGraphic(Paths.image(image));
		endCard.scale.set(0.67,0.67);
		endCard.updateHitbox();
		endCard.screenCenter();
		if (number==2) endCard.setPosition(FlxG.width-endCard.width-40,FlxG.height-endCard.height-40);
		endCard.visible = true;
		return true;
	}

	override function beatHit():Void {
		if (curBeat < 0 || actors == null) return;
		for (i in [0,2,3]) {
			var actor = actors[i];
			if (actor != null && actor.visible && !actor.specialAnim && !actor.getAnimName().startsWith('sing')) actor.dance();
		}
		if (!enabledLights) return;
		pulseTime = Math.max(0,durations[curBeat%durations.length]*1000);
		pulseStart = Conductor.beatToSeconds(curBeat) + ClientPrefs.data.noteOffset;
		pulseTint = colors[curBeat%colors.length];
		pulseMax = unit(levels[curBeat%levels.length]);
		var light = parts.get('backLightColor');
		if (light != null) light.color = pulseTint;
		setPulse(pulseTime > 0 ? pulseMax : 0);
	}

	function setPulse(amount:Float):Void {
		pulse = amount*0.8;
		alpha('backLightColor',pulse);
		alpha('backLightWhite',amount*0.7);
	}

	override public function update(elapsed:Float):Void {
		if (paused || PlayState.instance == null || PlayState.instance.transitioning) return;
		if (cinematic != null && cinematic.active) { cinematic.tick(elapsed); return; }
		var now = Conductor.songPosition;
		if (pulseTime > 0) {
			var t = unit((now-pulseStart)/pulseTime);
			setPulse(pulseMax * (1-FlxEase.cubeInOut(t)));
			if (t>=1) pulseTime = 0;
		}
		if (clearStart != null) {
			var time = now-clearStart;
			if (time >= 23000/24) show('truckDoor',true);
			haze = 1-FlxEase.sineOut(unit(time/24000));
			if (time >= 24000) clearStart = null;
		}
		refreshLights();
		if (endClock >= 0 && !endDone) {
			endClock += elapsed*PlayState.instance.playbackRate;
			if (endClock >= 4 && !secondCard) {
				secondCard = true;
				if (showCard(2)) playCard(2);
			}
			if (endClock >= 8 && endCard!=null) endCard.visible = false;
			if (endClock >= 9) {
				endDone = true;
				inCutscene = false;
				camHUD.visible = previousHud;
				if (!PlayState.instance.endingSong && FlxG.sound.music != null) {
					FlxG.sound.music.onComplete = null;
					PlayState.instance.finishSong(true);
				}
			}
		}
	}

	function refreshLights():Void {
		if (sceneLight != null) sceneLight.setLight(dark,truck,pulse,haze,pulseTint);
		if (castLight != null) castLight.setLight(dark,truck,pulse,haze,pulseTint);
	}

	function detachLights():Void {
		for (sprite in parts) if (sprite != null && sprite.shader == sceneLight) sprite.shader = null;
		if (actors != null) for (actor in actors) if (actor != null && actor.shader == castLight) actor.shader = null;
	}

	override public function destroy():Void {
		stopCard();
		if (cinematic != null) cinematic.dispose();
		detachLights();
		parts.clear();
		actors = null;
		super.destroy();
	}
}
