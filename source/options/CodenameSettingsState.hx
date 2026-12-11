package options;
import backend.codename.CodenameOptionTree;
import backend.codename.CodenameOptionTree.CodenameOptionEntry;
import backend.codename.CodenamePaths.CodenameOptions as CodenamePrefs;
import backend.codename.CodenameModAssets;
import backend.codename.CodenameCompat;

/** Codename's category tree and mod-defined config/options XML entries.
 * Categories and artwork: CodenameCrew/CodenameEngine, credited in vendor. */
class CodenameSettingsState extends MusicBeatState {
 public var tree(default,null):Array<CodenameOptionTree>=[];
 public var exitCallback:Dynamic;
 var returnToMods=false;
 var rows:FlxTypedGroup<FlxSprite>;
 var titleLabel:FlxText;
 var descLabel:FlxText;
 var firstVisible=0;
 var held:Float=0;
 var oldMouseVisible:Bool;

 public function new(callbackOrReturn:Dynamic=false,scriptsAllowed:Bool=true,?scriptName:String) {
  super();
  if(Std.isOfType(callbackOrReturn,Bool)) returnToMods=callbackOrReturn==true;
  else if(Reflect.isFunction(callbackOrReturn)) exitCallback=callbackOrReturn;
 }
 static function bool(name:String,desc:String,read:Void->Bool,write:Bool->Void):CodenameOptionEntry {
  var row=new CodenameOptionEntry(name,desc,"bool");row.read=read;row.write=v->write(v==true);return row;
 }
 static function number(name:String,desc:String,min:Float,max:Float,step:Float,read:Void->Dynamic,write:Dynamic->Void):CodenameOptionEntry {
  var row=new CodenameOptionEntry(name,desc,"number");row.min=min;row.max=max;row.step=step;row.read=read;row.write=write;return row;
 }
 static function menu(name:String,desc:String,entries:Array<CodenameOptionEntry>):CodenameOptionEntry {
  var row=new CodenameOptionEntry(name,desc,"menu");row.menu=new CodenameOptionTree(name,desc,entries);return row;
 }
 function action(name:String,desc:String,callback:Void->Void):CodenameOptionEntry {
  var row=new CodenameOptionEntry(name,desc,"action");row.action=callback;return row;
 }
 function openPanel(panel:MusicBeatSubstate):Void {persistentDraw=true;persistentUpdate=false;openSubState(panel);}
 function stockEntries():Array<CodenameOptionEntry> {
  var low=bool("Low Memory Mode","Reduce optional stage details.",()->CodenamePrefs.lowMemoryMode,v->{CodenamePrefs.lowMemoryMode=v;});
  var aa=bool("Antialiasing","Smooth sprite edges.",()->CodenamePrefs.antialiasing,v->{CodenamePrefs.antialiasing=v;});
  var shaders=bool("Gameplay Shaders","Enable custom shader effects.",()->CodenamePrefs.gameplayShaders,v->{CodenamePrefs.gameplayShaders=v;});
  for(row in [low,aa,shaders]) row.locked=()->CodenamePrefs.quality!=2;
  var quality=new CodenameOptionEntry("Quality","Low and High apply a preset. Custom enables individual settings.","choice");
  quality.values=[0,1,2];quality.labels=["Low","High","Custom"];quality.read=()->CodenamePrefs.quality;quality.write=v->{CodenamePrefs.quality=Std.int(v);};
  return [
   action("Controls","Change keyboard and gamepad bindings.",()->openPanel(new ControlsSubState())),
   menu("Gameplay","Gameplay and audio settings.",[
    bool("Downscroll","Scroll notes toward the bottom.",()->CodenamePrefs.downscroll,v->{CodenamePrefs.downscroll=v;}),
    bool("Ghost Tapping","Allow presses when no note is nearby.",()->CodenamePrefs.ghostTapping,v->{CodenamePrefs.ghostTapping=v;}),
    bool("Centered Fields","Center the player note field.",()->CodenamePrefs.centeredFields,v->{CodenamePrefs.centeredFields=v;}),
    bool("Naughtyness","Enable mature language and violence.",()->CodenamePrefs.naughtyness,v->{CodenamePrefs.naughtyness=v;}),
    bool("Camera Zoom on Beat","Enable beat camera zooms.",()->CodenamePrefs.camZoomOnBeat,v->{CodenamePrefs.camZoomOnBeat=v;}),
    bool("Auto Pause","Pause when the application loses focus.",()->CodenamePrefs.autoPause,v->{CodenamePrefs.autoPause=v;}),
    number("Song Offset","Adjust note timing, in milliseconds.",-999,999,1,()->CodenamePrefs.songOffset,v->{CodenamePrefs.songOffset=v;}),
    number("Music Volume","Volume of music and songs.",0,1,0.05,()->CodenamePrefs.volumeMusic,v->{CodenamePrefs.volumeMusic=v;}),
    number("SFX Volume","Volume of menu sounds and sound effects.",0,1,0.05,()->CodenamePrefs.volumeSFX,v->{CodenamePrefs.volumeSFX=v;}),
    menu("Advanced","Advanced gameplay settings.",[
     bool("Streamed Music","Use the streaming route for song music.",()->CodenamePrefs.streamedMusic,v->{CodenamePrefs.streamedMusic=v;}),
     bool("Streamed Vocals","Use the streaming route for vocals.",()->CodenamePrefs.streamedVocals,v->{CodenamePrefs.streamedVocals=v;})
    ])
   ]),
   menu("Appearance","Display and graphical settings.",[
    number("Framerate","Rendering limit; actual FPS depends on the device and mod.",30,CodenamePrefs.maxFrameRate,1,()->CodenamePrefs.framerate,v->{CodenamePrefs.framerate=Std.int(v);}),
    bool("FPS Counter","Show the frame rate counter.",()->CodenamePrefs.fpsCounter,v->{CodenamePrefs.fpsCounter=v;backend.PSliceSettings.showFPS();}),
    bool("Flashing Menu","Allow flashing menu and gameplay effects.",()->CodenamePrefs.flashingMenu,v->{CodenamePrefs.flashingMenu=v;}),
    bool("Color Health Bar","Use the characters' health bar colors.",()->CodenamePrefs.colorHealthBar,v->{CodenamePrefs.colorHealthBar=v;}),
    bool("Week 6 Pixel Perfect","Render pixel stages without smoothing.",()->CodenamePrefs.week6PixelPerfect,v->{CodenamePrefs.week6PixelPerfect=v;}),
    #if DISCORD_ALLOWED
    bool("Discord Rich Presence","Show game activity in Discord.",()->CodenamePrefs.discordRPC,v->{CodenamePrefs.discordRPC=v;}),
    #end
    action("Note Colors","Change the colors of the notes.",()->openPanel(new NotesColorSubState())),
    menu("Advanced","Advanced appearance settings.",[
     quality,aa,low,shaders,
     bool("GPU Only Bitmaps","Use GPU texture caching.",()->CodenamePrefs.gpuOnlyBitmaps,v->{CodenamePrefs.gpuOnlyBitmaps=v;})
    ])
   ]),
   #if TRANSLATIONS_ALLOWED
   action("Language","Select a menu language.",()->openPanel(new LanguageSubState())),
   #end
   menu("Miscellaneous","Additional engine settings.",[
    bool("Developer Mode","Enable developer mode for Codename scripts.",()->CodenamePrefs.devMode,v->{CodenamePrefs.devMode=v;}),
    bool("Allow Config Warning","Allow a mod to show configuration warnings.",()->CodenamePrefs.allowConfigWarning,v->{CodenamePrefs.allowConfigWarning=v;})
   ])
  ];
 }
 override public function create():Void {
  oldMouseVisible=FlxG.mouse.visible;FlxG.mouse.visible=true;
  var bg=new FlxSprite().loadGraphic(Paths.image("codename/settings/menuBGBlue","shared"));
  bg.setGraphicSize(Std.int(FlxG.width*1.15));bg.updateHitbox();bg.screenCenter();bg.scrollFactor.set();add(bg);
  var header=new FlxSprite().makeGraphic(FlxG.width,148,0x55000000);header.scrollFactor.set();add(header);
  titleLabel=label(220,6,FlxG.width-228,"",32);add(titleLabel);
  descLabel=label(8,48,FlxG.width-16,"",17);add(descLabel);
  add(label(8,114,FlxG.width-16,"Mods folder: "+mobile.backend.AndroidBridge.modDirectory(true),14));
  rows=new FlxTypedGroup<FlxSprite>();add(rows);
  var footer=label(360,FlxG.height-65,FlxG.width-720,"UP/DOWN Select | LEFT/RIGHT Change\nENTER Open | ESC Back",14);footer.alignment=CENTER;add(footer);
  var root=new CodenameOptionTree("Options","Customize your experience.",stockEntries());
  var files=CodenameModAssets.files("data/config/options","xml");
  var single=CodenameModAssets.find("data/config/options.xml");if(single!=null) files.push(single);
  for(path in files) try {
   var xml=Xml.parse(File.getContent(path));
   for(entry in CodenameOptionTree.parseDocument(xml,FlxG.save.data)) root.entries.push(entry);
  } catch(error:Dynamic) {CodenameCompat.lastError=path+": "+Std.string(error);trace(CodenameCompat.lastError);}
  tree.push(root);redraw();super.create();
 }
 function label(x:Float,y:Float,width:Float,text:String,size:Int):FlxText {
  var value=new FlxText(x,y,width,text,size);
  value.setFormat(Paths.font("vcr.ttf"),size,FlxColor.WHITE,LEFT,OUTLINE,FlxColor.BLACK);value.borderSize=1.25;value.scrollFactor.set();return value;
 }
 public function addMenu(menu:CodenameOptionTree):CodenameOptionTree {
  if(menu==null || tree.indexOf(menu)>=0) return menu;
  tree.push(menu);redraw();return menu;
 }
 public function popMenu():CodenameOptionTree {
  if(tree.length<=1) {exit();return null;}
  var last=tree.pop();redraw();return last;
 }
 function current():CodenameOptionTree return tree[tree.length-1];
 function redraw():Void {
  for(row in rows.members) if(row!=null) row.destroy();rows.clear();
  var current=current(), entries=current.entries;
  if(entries.length==0) current.selected=-1;
  else current.selected=FlxMath.wrap(current.selected,0,entries.length-1);
  firstVisible=Std.int(Math.max(0,current.selected-3));
  if(firstVisible+7>entries.length) firstVisible=Std.int(Math.max(0,entries.length-7));
  titleLabel.text=tree.map(menu->menu.name).join(" > ");
  descLabel.text=current.desc+(current.selected>=0 ? "\n"+entries[current.selected].desc : "");
  for(i in firstVisible...Std.int(Math.min(entries.length,firstVisible+7))) {
   var entry=entries[i], y=170+(i-firstVisible)*54;
   if(entry.kind=="separator") continue;
   var name=label(64,y,820,entry.name,28);name.alpha=i==current.selected ? 1 : 0.55;
   if(!entry.enabled()) name.alpha=0.3;
   rows.add(name);
   if(entry.kind=="bool" || entry.kind=="radio") {
    var box=new FlxSprite(925,y-16);box.frames=Paths.getSparrowAtlas("codename/settings/checkboxThingie","shared");
    box.animation.addByPrefix("unchecked","Check Box unselected0",24);box.animation.addByPrefix("checked","Check Box Selected Static0",24);
    box.animation.play(entry.checked() ? "checked" : "unchecked");
    box.scale.set(0.35,0.35);box.updateHitbox();box.scrollFactor.set();box.alpha=name.alpha;rows.add(box);
   } else {
    var value=label(900,y,FlxG.width-932,entry.valueLabel(),28);value.alignment=RIGHT;value.alpha=name.alpha;rows.add(value);
   }
  }
 }
 function choose(delta:Int):Void {
  var menu=current(), count=menu.entries.length;if(count==0) return;
  for(i in 0...count) {
   menu.selected=FlxMath.wrap(menu.selected+delta,0,count-1);
   if(menu.entries[menu.selected].kind!="separator") break;
  }
  held=0;redraw();FlxG.sound.play(Paths.sound("scrollMenu"));
 }
 function activate(direction:Int=1,valuesOnly:Bool=false):Void {
  var menu=current();if(menu.selected<0 || menu.selected>=menu.entries.length) return;
  var row=menu.entries[menu.selected];if(!row.enabled()) return;
  if(valuesOnly && (row.menu!=null || row.action!=null)) return;
  if(row.menu!=null) addMenu(row.menu);
  else if(row.action!=null) row.action();
  else if(row.change(direction)) {ClientPrefs.saveSettings();FlxG.save.flush();redraw();}
 }
 function hit(x:Float,y:Float,clicked:Bool):Void {
  var index=Std.int(Math.floor((y-170)/54))+firstVisible;
  if(x<64 || x>=FlxG.width-32 || y<170 || y>=548 || index>=current().entries.length) return;
  if(current().entries[index].kind=="separator") return;
  if(current().selected!=index) {current().selected=index;redraw();}
  if(clicked) activate(x>=900 && x<(900+(FlxG.width-932)/2) ? -1 : 1);
 }
 override public function update(elapsed:Float):Void {
  super.update(elapsed);if(subState!=null || tree.length==0) return;
  if(controls.BACK) {popMenu();return;}
  if(controls.UI_UP_P || controls.UI_DOWN_P) {choose(controls.UI_UP_P ? -1 : 1);return;}
  if(controls.ACCEPT) {activate();return;}
  if(controls.UI_LEFT_P || controls.UI_RIGHT_P) {activate(controls.UI_LEFT_P ? -1 : 1,true);held=0;return;}
  if(controls.UI_LEFT || controls.UI_RIGHT) {
   held+=elapsed;
   if(held>0.35 && current().selected>=0 && current().entries[current().selected].kind=="number") {
    activate(controls.UI_LEFT ? -1 : 1);held=0.3;
   }
  } else held=0;
  #if !mobile
  if(FlxG.mouse.justPressed || FlxG.mouse.deltaX!=0 || FlxG.mouse.deltaY!=0) {
   var p=FlxG.mouse.getScreenPosition(FlxG.camera,FlxPoint.weak());hit(p.x,p.y,FlxG.mouse.justPressed);
  }
  #end
  #if mobile
  for(touch in FlxG.touches.list) if(touch.justPressed && !mobile.backend.MobileControls.ownsMenuTouch(touch)) {
   var p=touch.getScreenPosition(FlxG.camera,FlxPoint.weak());hit(p.x,p.y,true);
  }
  #end
 }
 override public function closeSubState():Void {super.closeSubState();persistentUpdate=true;ClientPrefs.saveSettings();FlxG.save.flush();redraw();}
 public function exit():Void {
  ClientPrefs.saveSettings();FlxG.save.flush();
  if(exitCallback!=null) {Reflect.callMethod(null,exitCallback,[this]);return;}
  var next:flixel.FlxState=returnToMods ? new states.CodenameModsState() : CodenameCompat.active ? new states.MainMenuState() : new OptionsState();
  MusicBeatState.switchState(CodenameCompat.active ? backend.codename.CodenameStateRouting.redirect(next) : next);
 }
 override public function destroy():Void {FlxG.mouse.visible=oldMouseVisible;super.destroy();}
}
