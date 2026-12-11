package states;

import backend.codename.CodenameCompat;
import backend.codename.CodenameCompat.CodenamePack;
import backend.codename.CodenameCompat.CodenameSong;
import backend.Song;
import flixel.text.FlxText.FlxTextBorderStyle;

class CodenameModsState extends MusicBeatState
{
 static var rememberedPack:String = '';
 static var rememberedSong:Int = 0;
 static var rememberedDifficulty:Int = 0;
 var packs:Array<CodenamePack> = [];
 var selectedPack:CodenamePack;
 var songMode:Bool = false;
 var selected:Int = 0;
 var diff:Int = 0;
 var rows:FlxTypedGroup<FlxText>;
 var title:FlxText;
 var subtitle:FlxText;
 var details:FlxText;
 var footer:FlxText;
 var message:FlxText;
 var launching:Bool = false;

 override function create()
 {
  if(rememberedPack=='') CodenameCompat.deactivate();
  Difficulty.resetList();
  PlayState.isStoryMode = false;
  PlayState.chartingMode = false;
  var bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
  bg.color = 0xFF54202D; bg.screenCenter(); add(bg);
  add(new FlxSprite(48, 155).makeGraphic(1184, 452, 0xBB09101F));
  title = label(220, 26, 1012, 'CODENAME MODS', 44); add(title);
  subtitle = label(50, 90, 1180, '', 20); add(subtitle);
  rows = new FlxTypedGroup<FlxText>(); add(rows);
  details = label(52, 615, 1176, '', 18); add(details);
  footer = label(52, 681, 1176, 'UP/DOWN Select  |  ENTER Open  |  ESC Back  |  O Folder  |  F5 Refresh', 16); add(footer);
  message = label(76, 191, 1128, '', 22); message.visible = false; add(message);
  if (FlxG.sound.music == null || !FlxG.sound.music.playing) FlxG.sound.playMusic(Paths.music('freakyMenu'), 0.7);
  refresh();
  super.create();
 }

 function label(x:Float, y:Float, width:Float, text:String, size:Int):FlxText
 {
  var txt = new FlxText(x, y, width, text, size);
  txt.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
  txt.borderSize = 1; txt.scrollFactor.set(); return txt;
 }

 function refresh():Void
 {
  packs = CodenameCompat.packs();
  songMode = false; selected = 0;
  for (p in packs) if (p.folder == rememberedPack && p.songs.length > 0)
  {
   selectedPack = p; songMode = true; selected = FlxMath.wrap(rememberedSong, 0, p.songs.length - 1); diff = rememberedDifficulty; break;
  }
  if(songMode) try CodenameCompat.mountPack(selectedPack.folder) catch(error:Dynamic) {
   rememberedPack='';songMode=false;redraw();showMessage(Std.string(error));return;
  }
  redraw();
 }

 function redraw():Void
 {
  for(row in rows.members) if(row!=null) row.destroy();
  rows.clear(); message.visible = false;
  var names:Array<String> = songMode ? [for (song in selectedPack.songs) song.name] : [for (p in packs) p.name];
  var start = Std.int(Math.max(0, selected - 3));
  if (start + 8 > names.length) start = Std.int(Math.max(0, names.length - 8));
  for (i in start...Std.int(Math.min(names.length, start + 8)))
  {
   var row = label(76, 173 + (i - start) * 52, 1110, (i == selected ? '> ' : '  ') + names[i], 30);
   row.alpha = i == selected ? 1 : 0.55; if (i == selected) row.color = 0xFFFF7182; rows.add(row);
  }
  subtitle.size=16;
  subtitle.text = (songMode ? selectedPack.name + ' / SONGS  |  ' : 'Mods folder: ') + mobile.backend.AndroidBridge.modDirectory(true);
  footer.text = songMode ? 'UP/DOWN Song  |  LEFT/RIGHT Difficulty  |  ENTER Play  |  ESC Mods  |  S Settings  |  F5 Refresh' : 'UP/DOWN Select  |  ENTER Open  |  ESC Mods Menu  |  O Folder  |  S Settings  |  F5 Refresh';
  if (songMode)
  {
   var song = selectedPack.songs[selected];
   diff = FlxMath.wrap(diff, 0, song.difficulties.length - 1);
   details.text = 'DIFFICULTY: < ' + song.difficulties[diff] + ' >    [' + (selected + 1) + '/' + names.length + ']\nSONG: '+song.folder;
  }
  else
  {
   details.text = packs.length > 0 ? packs[selected].error != '' ? packs[selected].error : packs[selected].songs.length + ' songs  |  assets + mods' : 'No songs found. Example: mods/MyMod/songs/MySong/charts/normal.json';
   if (packs.length == 0) showMessage('CODENAME SONGS & MODS\n\nBase songs: assets/songs/MySong/charts/normal.json\nMod packs: mods/MyMod/songs/MySong/charts/normal.json\n\nPress O to open mods, then F5 to refresh.', false);
  }
 }

 function showMessage(text:String, error:Bool = true):Void
 {
  rows.visible = false; message.text = text; message.color = error ? 0xFFFF9999 : FlxColor.WHITE; message.visible = true;
 }

 override function update(elapsed:Float)
 {
  super.update(elapsed);
  if (launching) return;
  if(FlxG.keys.justPressed.S #if mobile || controls.justPressed('codename_settings') #end) {
   if(songMode) {rememberedPack=selectedPack.folder;rememberedSong=selected;rememberedDifficulty=diff;}
   MusicBeatState.switchState(new options.CodenameSettingsState(true));return;
  }
  #if mobile
  if(controls.justPressed('import_mod')) {mobile.backend.AndroidBridge.importMod(true);return;}
  if(controls.justPressed('refresh_mods')) {CodenameCompat.deactivate();rows.visible=true;refresh();return;}
  #end
  if (FlxG.keys.justPressed.O)
  {
   try lime.system.System.openFile(mobile.backend.AndroidBridge.modDirectory(true)) catch(e:Dynamic) showMessage('Cannot open the folder: ' + Std.string(e));
  }
  if (FlxG.keys.justPressed.F5) { CodenameCompat.deactivate();rows.visible = true;refresh();return; }
  if (controls.BACK)
  {
   FlxG.sound.play(Paths.sound('cancelMenu'));
   if (message.visible && packs.length > 0) { rows.visible = true; redraw(); }
   else if (songMode)
   {
    CodenameCompat.deactivate();rememberedPack = ''; songMode = false; selected = packs.indexOf(selectedPack); rows.visible = true; redraw();
   }
   else MusicBeatState.switchState(#if MODS_ALLOWED new SereinModsHubState() #else new MainMenuState() #end);
   return;
  }
  if (message.visible) return;
  var length = songMode ? selectedPack.songs.length : packs.length;
  if (length == 0) return;
  if (controls.UI_UP_P || controls.UI_DOWN_P)
  {
   selected = FlxMath.wrap(selected + (controls.UI_UP_P ? -1 : 1), 0, length - 1);
   FlxG.sound.play(Paths.sound('scrollMenu')); redraw();
  }
  if (songMode && (controls.UI_LEFT_P || controls.UI_RIGHT_P))
  {
   diff = FlxMath.wrap(diff + (controls.UI_LEFT_P ? -1 : 1), 0, selectedPack.songs[selected].difficulties.length - 1);
   FlxG.sound.play(Paths.sound('scrollMenu')); redraw();
  }
  if (controls.ACCEPT)
  {
   if (!songMode)
   {
    selectedPack = packs[selected];
    try {
     CodenameCompat.mountPack(selectedPack.folder);
     var startup=backend.codename.CodenameStateRouting.startup();
     if(startup!=null) {
      rememberedPack=selectedPack.folder;rememberedSong=rememberedDifficulty=0;
      launching=true;MusicBeatState.switchState(startup);return;
     }
    } catch(e:Dynamic) {CodenameCompat.deactivate();showMessage(Std.string(e));return;}
    if (selectedPack.songs.length == 0) { showMessage(selectedPack.error); return; }
    songMode = true; selected = 0; diff = 0; redraw();
   }
   else
   {
    var song = selectedPack.songs[selected];
    try
    {
     Difficulty.copyFrom(song.difficulties);
     PlayState.storyDifficulty = diff;
     CodenameCompat.openChart(selectedPack.folder, song.folder, song.difficulties[diff]);
     rememberedPack = selectedPack.folder; rememberedSong = selected; rememberedDifficulty = diff;
     PlayState.isStoryMode = false; PlayState.chartingMode = false; PlayState.storyWeek = 0;
     PlayState.opponentMode=false;PlayState.coopMode=false;
     PlayState.deathCounter = 0; PlayState.seenCutscene = false; PlayState.startOnTime = 0;
     PlayState.changedDifficulty = false;
     launching = true;
     FlxG.sound.music.stop();
     LoadingState.prepareToSong();
     LoadingState.loadAndSwitchState(new PlayState(), true, false);
    }
    catch(e:Dynamic)
    {
     CodenameCompat.deactivate();
     FlxG.sound.play(Paths.sound('cancelMenu'));
     showMessage('THIS CHART CANNOT START\n\n' + Std.string(e) + '\n\nESC: return to songs');
    }
   }
  }
 }
}
