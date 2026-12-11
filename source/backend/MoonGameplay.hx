package backend;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.group.FlxGroup.FlxTypedGroup;
import objects.StrumNote;
import objects.Character;
import states.PlayState;

/** Small visual additions which run inside the original Psych PlayState. */
@:access(states.PlayState)
@:access(backend.MusicBeatState)
class MoonGameplay
{
	var game:PlayState;
	var backgrounds:Array<FlxSprite> = [];
	var watermark:FlxText;
	var elapsedTotal:Float = 0;
	var slowTime:Float = 0;
	var recoveryTime:Float = 0;
	var reducedEffects:Bool = false;
	var savedSplashVisible:Bool = true;
	var savedSplashActive:Bool = true;
	var offsetX:Float = 0;
	var offsetY:Float = 0;

	public function new(game:PlayState)
	{
		this.game = game;
		#if LUA_ALLOWED LegacyCompat.colorSignature = ''; #end
		for(i in 0...2)
		{
			var sprite = new FlxSprite().makeGraphic(1, 1, 0xFF000000);
			sprite.cameras = [game.camHUD];
			sprite.scrollFactor.set();
			sprite.visible = false;
			backgrounds.push(sprite);
			game.insert(game.members.indexOf(game.strumLineNotes), sprite);
		}
		watermark = new FlxText(8, FlxG.height - 19, 400, EngineInfo.NAME + ' ' + EngineInfo.DISPLAY_VERSION, 12);
		watermark.setFormat(Paths.font('vcr.ttf'), 12, 0xFFFFFFFF, LEFT, OUTLINE, 0xFF000000);
		watermark.cameras = [game.camHUD];
		watermark.scrollFactor.set();
		watermark.alpha = 0.65;
		game.add(watermark);
	}

	public function update(elapsed:Float):Void
	{
		#if LUA_ALLOWED LegacyCompat.syncLegacyColors(); #end
		updateBackground(backgrounds[0], game.opponentStrums);
		updateBackground(backgrounds[1], game.playerStrums);
		watermark.visible = !ClientPrefs.data.hideHud;
		updateCamera(elapsed);
		updateBoost(elapsed);
	}

	function updateBackground(bg:FlxSprite, strums:FlxTypedGroup<StrumNote>):Void
	{
		bg.visible = false;
		if(ClientPrefs.data.hideHud || ClientPrefs.data.strumlineBackgroundOpacity <= 0 || strums == null) return;
		var left = Math.POSITIVE_INFINITY;
		var right = Math.NEGATIVE_INFINITY;
		for(strum in strums.members)
			if(strum != null && strum.visible && strum.alpha > 0)
			{
				left = Math.min(left, strum.x);
				right = Math.max(right, strum.x + strum.width);
			}
		if(!Math.isFinite(left) || !Math.isFinite(right)) return;
		bg.setPosition(left - 12, 0);
		bg.scale.set(right - left + 24, FlxG.height);
		bg.updateHitbox();
		bg.alpha = flixel.math.FlxMath.bound(ClientPrefs.data.strumlineBackgroundOpacity, 0, 1);
		bg.visible = true;
	}

	function updateCamera(elapsed:Float):Void
	{
		var desiredX:Float = 0;
		var desiredY:Float = 0;
		if(ClientPrefs.data.cameraMovement && !game.isCameraOnForcedPos && !game.inCutscene)
		{
			var section = PlayState.SONG.notes[game.curSection];
			var char:Character = section != null && section.mustHitSection ? game.boyfriend : game.dad;
			if(section != null && section.gfSection && game.gf != null) char = game.gf;
			if(char != null)
			{
				var anim = char.getAnimationName().toLowerCase();
				var distance = flixel.math.FlxMath.bound(ClientPrefs.data.cameraMovementAmount, 0, 80);
				if(StringTools.startsWith(anim, 'singleft')) desiredX = -distance;
				if(StringTools.startsWith(anim, 'singright')) desiredX = distance;
				if(StringTools.startsWith(anim, 'singup')) desiredY = -distance;
				if(StringTools.startsWith(anim, 'singdown')) desiredY = distance;
			}
		}
		var ratio = Math.min(1, elapsed * 12);
		var nextX = offsetX + (desiredX - offsetX) * ratio;
		var nextY = offsetY + (desiredY - offsetY) * ratio;
		game.camGame.targetOffset.x += nextX - offsetX;
		game.camGame.targetOffset.y += nextY - offsetY;
		offsetX = nextX; offsetY = nextY;
	}

	function updateBoost(elapsed:Float):Void
	{
		var wasReduced = reducedEffects;
		elapsedTotal += elapsed;
		if(ClientPrefs.data.boostFramerate && elapsedTotal > 3 && Main.fpsVar != null)
		{
			var threshold:Float = switch(ClientPrefs.data.boostSensitivity)
			{
				case 'Light': 0.65;
				case 'Aggressive': 0.9;
				default: 0.78;
			};
			var target = ClientPrefs.data.framerate;
			#if desktop
			if(ClientPrefs.data.vsync) target = Std.int(Math.min(target, FlxG.stage.application.window.displayMode.refreshRate));
			#end
			if(Main.fpsVar.currentFPS < target * threshold)
			{
				slowTime += elapsed; recoveryTime = 0;
				if(slowTime > 2) reducedEffects = true;
			}
			else
			{
				recoveryTime += elapsed; slowTime = 0;
				if(recoveryTime > 3) reducedEffects = false;
			}
		}
		else reducedEffects = false;
		if(reducedEffects && !wasReduced)
		{
			savedSplashVisible = game.grpNoteSplashes.visible;
			savedSplashActive = game.grpNoteSplashes.active;
			game.grpNoteSplashes.visible = game.grpNoteSplashes.active = false;
		}
		else if(!reducedEffects && wasReduced)
		{
			game.grpNoteSplashes.visible = savedSplashVisible;
			game.grpNoteSplashes.active = savedSplashActive;
		}
	}
}
