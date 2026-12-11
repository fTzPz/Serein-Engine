package states;

import flixel.input.keyboard.FlxKey;
import flixel.addons.transition.FlxTransitionableState;

typedef TitleData =
{
	public var titlex:Float;
	public var titley:Float;
	public var startx:Float;
	public var starty:Float;
	public var gfx:Float;
	public var gfy:Float;
	public var backgroundSprite:String;
	public var bpm:Float;

	@:optional public var animation:String;
	@:optional public var dance_left:Array<Int>;
	@:optional public var dance_right:Array<Int>;
	@:optional public var idle:Bool;
}

class TitleState extends MusicBeatState
{
 public static var muteKeys:Array<FlxKey> = [FlxKey.ZERO];
 public static var volumeDownKeys:Array<FlxKey> = [FlxKey.NUMPADMINUS, FlxKey.MINUS];
 public static var volumeUpKeys:Array<FlxKey> = [FlxKey.NUMPADPLUS, FlxKey.PLUS];
 public static var initialized:Bool = false;
 public static var closedState:Bool = false;
 public var forceShowIntro:Bool = false;
 @:keep public var directMenuTouch:Bool = true;
 var leaving:Bool = false;
 var ready:Bool = false;
 var prompt:FlxText;
 var elapsedTime:Float = 0;
 var pointer:FlxPoint = new FlxPoint();

 override public function create():Void
 {
  Paths.clearStoredMemory();super.create();Paths.clearUnusedMemory();
  if (!initialized) {
   ClientPrefs.loadPrefs();Language.reloadPhrases();shaders.ColorblindFilter.UpdateColors();
   if (FlxG.save.data.fullscreen != null) backend.WindowMode.applyFullscreenPreference(FlxG.save.data.fullscreen);
   #if mobile MobileData.init(); #end
  }
  if (FlxG.save.data.weekCompleted != null) StoryMenuState.weekCompleted = FlxG.save.data.weekCompleted;
  persistentUpdate = persistentDraw = true;
  #if desktop
  if (backend.SereinReviewSmoke.launchIfRequested()) return;
  #end
  #if desktop
  if (Sys.args().contains('--mod-converter')) {
   MusicBeatState.switchState(new states.editors.ModConverterState());return;
  }
  if (Sys.args().contains('--chart-converter')) {
   MusicBeatState.switchState(new states.editors.ChartConverterState());return;
  }
  #end
  #if FREEPLAY
  MusicBeatState.switchState(new states.FreeplayState_Psych());return;
  #elseif CHARTING
  MusicBeatState.switchState(backend.ScriptableState.tryCreate('ChartingState', new states.editors.ChartingState()));return;
  #else
  if (FlxG.save.data.flashing == null && !FlashingState.leftState) {
   controls.isInSubstate = false;
   FlxTransitionableState.skipNextTransIn = FlxTransitionableState.skipNextTransOut = true;
   MusicBeatState.switchState(backend.ScriptableState.tryCreate('FlashingState', new FlashingState()));return;
  }
  #end
  closedState = false;
  var bg = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF10192C);
  bg.setGraphicSize(FlxG.width, FlxG.height);bg.updateHitbox();bg.scrollFactor.set();add(bg);
  var emblem = new FlxSprite(512, 105).makeGraphic(256, 256, 0xFF294967);
  emblem.setGraphicSize(256);emblem.updateHitbox();emblem.antialiasing = ClientPrefs.data.antialiasing;
  emblem.scrollFactor.set();add(emblem);
  text(0, 44, FlxG.width, backend.EngineInfo.NAME.toUpperCase() + '  /  ' + backend.EngineInfo.DISPLAY_VERSION, 16, 0xFF9BDFFF);
  text(0, 356, FlxG.width, 'SEREIN', 100, 0xFFF5FCFF, 'Inconsolata-Black.ttf');
  text(0, 482, FlxG.width, 'REBUILD THE RHYTHM.', 22, 0xFF9BDFFF);
  var button = new FlxSprite(440, 562).makeGraphic(400, 64, 0xFF62D6FF);
  button.scrollFactor.set();add(button);
  prompt = text(440, 576, 400, #if mobile 'TAP TO START' #else 'PRESS ENTER / CLICK' #end, 25, 0xFF211823);
  text(0, 657, FlxG.width, backend.EngineInfo.NAME + ' ' + backend.EngineInfo.DISPLAY_VERSION, 14, 0xFF91B6CC);
  #if android
  var files = new FlxSprite(1018, 635).makeGraphic(208, 56, 0xFF294967);
  files.scrollFactor.set();add(files);
  text(1018, 648, 208, 'ANDROID FILES', 19, 0xFFF5EBDD);
  #end
  #if desktop FlxG.mouse.visible = true; #else FlxG.mouse.visible = false; #end
  if (FlxG.sound.music == null || !FlxG.sound.music.playing) {
   FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
   FlxG.sound.music.fadeIn(1.2, 0, 0.7);
  }
  initialized = true;
  new FlxTimer().start(0.18, function(_) ready = true);
 }

 function text(x:Float, y:Float, width:Float, value:String, size:Int, color:Int, font:String = 'Inconsolata-Bold.ttf'):FlxText
 {
  var label = new FlxText(x, y, width, value, size);
  label.setFormat(Paths.font(font), size, color, CENTER);
  label.antialiasing = ClientPrefs.data.antialiasing;label.scrollFactor.set();add(label);return label;
 }

 override public function update(elapsed:Float):Void
 {
  elapsedTime += elapsed;
  if (prompt != null) prompt.alpha = 0.8 + Math.sin(elapsedTime * 2) * 0.2;
  if (ready && !leaving && subState == null) {
   var start = controls.ACCEPT;
   if (FlxG.mouse.justPressed) {
    FlxG.mouse.getScreenPosition(FlxG.camera, pointer);
    start = handlePointer(pointer.x, pointer.y) || start;
   }
   #if mobile
   for (touch in FlxG.touches.list) if (touch.justPressed && !mobile.backend.MobileControls.ownsMenuTouch(touch)) {
    touch.getScreenPosition(FlxG.camera, pointer);
    if (handlePointer(pointer.x, pointer.y)) start = true;
    if (leaving) break;
   }
   #end
   if (start && !leaving) {
    leaving = closedState = true;FlxG.mouse.visible = false;
    FlxG.sound.play(Paths.sound('confirmMenu'));
    MusicBeatState.switchState(backend.ScriptableState.tryCreate('MainMenuState', new MainMenuState()));
   }
  }
  super.update(elapsed);
 }

 function handlePointer(x:Float, y:Float):Bool
 {
  if (leaving) return false;
  #if android
  if (x >= 1018 && x < 1226 && y >= 635 && y < 691) {
   leaving = true;FlxG.mouse.visible = false;
   MusicBeatState.switchState(backend.ScriptableState.tryCreate('AndroidPermissionsState', new mobile.states.AndroidPermissionsState()));
   return false;
  }
  #end
  return x >= 440 && x < 840 && y >= 562 && y < 626;
 }
}
