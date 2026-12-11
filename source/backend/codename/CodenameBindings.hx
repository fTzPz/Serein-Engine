package backend.codename;

#if HSCRIPT_ALLOWED
import backend.codename.CodenameScript.CodenameEvent;
import backend.codename.CodenamePaths.CodenameAssets;
import backend.codename.CodenamePaths.CodenameConductor;
import backend.codename.CodenamePaths.CodenameOptions;
import backend.codename.CodenamePaths.CodenameUtil;
import backend.codename.CodenamePaths.CodenameSprite;
import backend.codename.CodenameModState.CodenameModSubState;
import psychlua.HScript.CustomFlxColor;

/** Compiled class bindings; the interpreter itself is the upstream Codename fork. */
@:access(states.PlayState)
class CodenameBindings
{
 public static function currentState():Dynamic return FlxG.state;
 public static function currentGame():PlayState return PlayState.instance;
 static var defaults:Map<String,Dynamic>;

 public static function prepare(script:CodenameScript):Void
 {
  if(defaults==null) defaults=[
   'Std'=>Std, 'Math'=>Math, 'Reflect'=>Reflect, 'Type'=>Type, 'StringTools'=>StringTools,
   'Json'=>haxe.Json, 'Xml'=>Xml, 'Date'=>Date, 'Lambda'=>Lambda,
   'Sys'=>Sys, 'File'=>File, 'FileSystem'=>FileSystem,
   'FlxG'=>FlxG, 'FlxBasic'=>flixel.FlxBasic, 'FlxSprite'=>flixel.FlxSprite,
   'FlxObject'=>flixel.FlxObject, 'FlxCamera'=>flixel.FlxCamera,
   'FlxPoint'=>Type.resolveClass('flixel.math.FlxPoint_HSC'),
   'FlxRect'=>flixel.math.FlxRect,
   'FlxAssets'=>flixel.system.FlxAssets, 'FlxGraphic'=>flixel.graphics.FlxGraphic,
   'FlxMatrix'=>flixel.math.FlxMatrix, 'TextFormat'=>openfl.text.TextFormat,
   'FlxAnimate'=>flxanimate.FlxAnimate,
   'FlxText'=>flixel.text.FlxText, 'FlxTypeText'=>flixel.addons.text.FlxTypeText,
   'FlxVector'=>Type.resolveClass('flixel.math.FlxPoint_HSC'),
   'FlxSave'=>flixel.util.FlxSave, 'FlxSpriteUtil'=>flixel.util.FlxSpriteUtil,
   'FlxTextFormat'=>flixel.text.FlxText.FlxTextFormat, 'FlxTextFormatMarkerPair'=>flixel.text.FlxText.FlxTextFormatMarkerPair,
   'FlxTextAlign'=>{LEFT:'left',CENTER:'center',RIGHT:'right',JUSTIFY:'justify'},
   'FlxTweenType'=>{PERSIST:1,LOOPING:2,PINGPONG:4,ONESHOT:8,BACKWARD:16},
   'FlxTween'=>FlxTween, 'FlxEase'=>FlxEase, 'FlxTimer'=>FlxTimer, 'FlxMath'=>FlxMath,
   'lerp'=>FlxMath.lerp, 'FlxAxes'=>{X:1,Y:16,XY:17},
   'FlxColor'=>CustomFlxColor, 'FlxSound'=>FlxSound,
   'FlxGroup'=>flixel.group.FlxGroup, 'FlxTypedGroup'=>flixel.group.FlxGroup.FlxTypedGroup,
   'FlxSpriteGroup'=>flixel.group.FlxSpriteGroup,
   'FlxTrail'=>flixel.addons.effects.FlxTrail, 'FlxSimplex'=>flixel.addons.util.FlxSimplex,
   'FlxBackdrop'=>flixel.addons.display.FlxBackdrop,
   'FlxSkewedSprite'=>CodenameSkewedSprite,
   'FlxGradient'=>flixel.util.FlxGradient, 'FlxSort'=>flixel.util.FlxSort,
   'FlxStringUtil'=>flixel.util.FlxStringUtil,
   'FlxTextBorderStyle'=>flixel.text.FlxText.FlxTextBorderStyle,
   'FlxCameraFollowStyle'=>flixel.FlxCamera.FlxCameraFollowStyle,
   'FlxVideoSprite'=>hxvlc.flixel.FlxVideoSprite,
   'Handle'=>hxvlc.util.Handle,
   'FunkinSave'=>funkin.savedata.FunkinSave,
   'HighscoreChange'=>funkin.savedata.FunkinSave.HighscoreChange,
   'HighscoreEntry'=>funkin.savedata.FunkinSave.HighscoreEntry,
   'BlendMode'=>{ADD:0,ALPHA:1,DARKEN:2,DIFFERENCE:3,ERASE:4,HARDLIGHT:5,INVERT:6,LAYER:7,LIGHTEN:8,MULTIPLY:9,NORMAL:10,OVERLAY:11,SCREEN:12,SHADER:13,SUBTRACT:14},
   'MessageBoxIcon'=>{MSG_ERROR:16,MSG_QUESTION:32,MSG_WARNING:48,MSG_INFORMATION:64},
   'ConsoleColor'=>{BLACK:0,DARKBLUE:1,DARKGREEN:2,DARKCYAN:3,DARKRED:4,DARKMAGENTA:5,DARKYELLOW:6,LIGHTGRAY:7,GRAY:8,BLUE:9,GREEN:10,CYAN:11,RED:12,MAGENTA:13,YELLOW:14,WHITE:15,NONE:-1},
   'FileAttribute'=>{ARCHIVE:0x20,HIDDEN:2,NORMAL:0x80,NOT_CONTENT_INDEXED:0x2000,OFFLINE:0x1000,READONLY:1,SYSTEM:4,TEMPORARY:0x100,COMPRESSED:0x800,DEVICE:0x40,DIRECTORY:0x10,ENCRYPTED:0x4000,REPARSE_POINT:0x400,SPARSE_FILE:0x200},
   'FlxAngle'=>flixel.math.FlxAngle, 'FunkinText'=>flixel.text.FlxText,
   'HudCamera'=>CodenamePaths.CodenameHudCamera,
   'ShaderFilter'=>openfl.filters.ShaderFilter, 'Application'=>lime.app.Application,
   'Paths'=>CodenamePaths, 'Assets'=>CodenameAssets, 'Conductor'=>CodenameConductor,
   'Options'=>CodenameOptions, 'CoolUtil'=>CodenameUtil, 'FunkinSprite'=>CodenameSprite,
   'FlxState'=>flixel.FlxState, 'FlxSubState'=>flixel.FlxSubState,
   'NativeAPI'=>funkin.backend.utils.NativeAPI,
   'WindowUtils'=>funkin.backend.utils.WindowUtils,
   'Main'=>CodenameEngineMain,
   'FileAttributeWrapper'=>funkin.backend.utils.FileAttributeWrapper,
   'Framerate'=>funkin.backend.system.framerate.Framerate,
   'OptionsMenu'=>options.CodenameSettingsState,
   'ModSwitchMenu'=>CodenameModState.CodenameModSwitchMenu,
   'EditorPicker'=>CodenameModState.CodenameEditorPicker,
   'Charter'=>CodenameEditorStates.CodenameCharter,
   'CharacterEditor'=>states.editors.CharacterEditorState,
   'FunkinShader'=>CodenameShader, 'CustomShader'=>CodenameShader.CodenameCustomShader,
   'NdllUtil'=>CodenameNdll, 'PlayState'=>PlayState, 'Character'=>objects.Character,
   'Boyfriend'=>objects.Character, 'Note'=>objects.Note, 'Strum'=>objects.StrumNote,
   'HealthIcon'=>objects.HealthIcon, 'Alphabet'=>objects.Alphabet,
   'MusicBeatState'=>MusicBeatState, 'MusicBeatSubstate'=>MusicBeatSubstate,
   'ModState'=>CodenameModState, 'ModSubState'=>CodenameModSubState,
   'Script'=>CodenameScripting, 'ScriptPack'=>CodenameScriptPack,
   'GlobalScript'=>CodenameScripting.CodenameGlobalScript,
   'MainMenuState'=>states.MainMenuState, 'FreeplayState'=>states.FreeplayState,
   'StoryMenuState'=>states.StoryMenuState, 'TitleState'=>states.TitleState,
   'PauseSubState'=>substates.PauseSubState, 'PauseSubstate'=>substates.PauseSubState, 'GameOverSubstate'=>substates.GameOverSubstate,
   'engine'=>{name:'Psych Engine',version:'1.0.6',codenameAdapter:true}
  ];
  if(lime.app.Application.current!=null) funkin.backend.system.framerate.Framerate.ensure();
  for(name=>value in defaults) script.set(name,value);
  script.set('window',lime.app.Application.current.window);
  script.set('trace',Reflect.makeVarArgs(function(args:Array<Dynamic>)
   trace('[Codename] '+script.filePath+': '+args.map(v->Std.string(v)).join(', '))));
 }

 public static function importAlias(name:String):Dynamic
 {
  if(name.indexOf('funkin.backend.scripting.events.')==0) return CodenameEvent;
  var alias=switch(name)
  {
   case 'funkin.game.PlayState': 'PlayState';
   case 'funkin.game.Character': 'Character';
   case 'funkin.game.Note': 'Note';
   case 'funkin.game.Strum': 'Strum';
   case 'funkin.backend.assets.Paths','funkin.system.Paths','funkin.Paths': 'Paths';
   case 'funkin.backend.system.Conductor','funkin.system.Conductor': 'Conductor';
   case 'funkin.backend.system.Options','funkin.options.Options','funkin.system.Options': 'Options';
   case 'funkin.backend.utils.CoolUtil','funkin.system.CoolUtil': 'CoolUtil';
   case 'funkin.backend.utils.NdllUtil': 'NdllUtil';
   case 'funkin.backend.utils.NativeAPI': 'NativeAPI';
   case 'funkin.backend.utils.WindowUtils','funkin.system.WindowUtils': 'WindowUtils';
   case 'funkin.backend.system.Main','funkin.Main': 'Main';
   case 'funkin.backend.utils.FileAttributeWrapper': 'FileAttributeWrapper';
   case 'funkin.backend.utils.NativeAPI.MessageBoxIcon': 'MessageBoxIcon';
   case 'funkin.backend.utils.NativeAPI.ConsoleColor': 'ConsoleColor';
   case 'funkin.backend.utils.NativeAPI.FileAttribute': 'FileAttribute';
   case 'openfl.display.BlendMode': 'BlendMode';
   case 'flixel.text.FlxTextBorderStyle','flixel.text.FlxText.FlxTextBorderStyle': 'FlxTextBorderStyle';
   case 'flixel.camera.FlxCameraFollowStyle','flixel.FlxCamera.FlxCameraFollowStyle': 'FlxCameraFollowStyle';
   case 'funkin.savedata.FunkinSave': 'FunkinSave';
   case 'funkin.savedata.HighscoreChange','funkin.savedata.FunkinSave.HighscoreChange': 'HighscoreChange';
   case 'funkin.savedata.HighscoreEntry','funkin.savedata.FunkinSave.HighscoreEntry': 'HighscoreEntry';
   case 'funkin.backend.system.framerate.Framerate': 'Framerate';
   case 'funkin.options.OptionsMenu': 'OptionsMenu';
   case 'funkin.menus.ModSwitchMenu': 'ModSwitchMenu';
   case 'funkin.editors.EditorPicker': 'EditorPicker';
   case 'funkin.editors.charter.Charter': 'Charter';
   case 'funkin.editors.character.CharacterEditor': 'CharacterEditor';
   case 'funkin.backend.FunkinSprite','funkin.system.FunkinSprite','funkin.game.FunkinSprite','funkin.graphics.FunkinSprite': 'FunkinSprite';
   case 'funkin.game.HealthIcon': 'HealthIcon';
   case 'funkin.ui.FunkinText','funkin.backend.FunkinText': 'FunkinText';
   case 'funkin.game.HudCamera': 'HudCamera';
   case 'flixel.util.FlxAxes': 'FlxAxes';
   case 'flixel.math.FlxPoint','flixel.util.FlxPoint': 'FlxPoint';
   case 'flixel.math.FlxRect','flixel.util.FlxRect': 'FlxRect';
   case 'flixel.math.FlxVector': 'FlxVector';
   case 'flixel.util.FlxSave': 'FlxSave';
   case 'flixel.util.FlxSpriteUtil': 'FlxSpriteUtil';
   case 'flixel.text.FlxTextFormat','flixel.text.FlxText.FlxTextFormat': 'FlxTextFormat';
   case 'flixel.text.FlxTextFormatMarkerPair','flixel.text.FlxText.FlxTextFormatMarkerPair': 'FlxTextFormatMarkerPair';
   case 'flixel.text.FlxTextAlign','flixel.text.FlxText.FlxTextAlign': 'FlxTextAlign';
   case 'flixel.tweens.FlxTweenType','flixel.tweens.FlxTween.FlxTweenType': 'FlxTweenType';
   case 'flixel.addons.effects.FlxSkewedSprite': 'FlxSkewedSprite';
   case 'funkin.backend.shaders.CustomShader': 'CustomShader';
   case 'funkin.backend.shaders.FunkinShader': 'FunkinShader';
   case 'funkin.backend.scripting.ModState': 'ModState';
   case 'funkin.backend.scripting.ModSubState': 'ModSubState';
   case 'funkin.backend.scripting.Script': 'Script';
   case 'funkin.scripting.Script','funkin.scripting.HScript': 'Script';
   case 'funkin.backend.scripting.ScriptPack': 'ScriptPack';
   case 'funkin.backend.scripting.GlobalScript': 'GlobalScript';
   case 'funkin.backend.MusicBeatState': 'MusicBeatState';
   case 'funkin.backend.MusicBeatSubstate': 'MusicBeatSubstate';
   case 'openfl.Assets','openfl.utils.Assets': 'Assets';
   default: null;
  };
  return alias==null || defaults==null ? null : defaults.get(alias);
 }

 public static function report(path:String,call:String,error:Dynamic):Void
 {
  var message='[Codename] '+path+' / '+call+': '+Std.string(error);
  CodenameCompat.lastError=message;
  trace(message);
  if(PlayState.instance!=null && PlayState.instance.luaDebugGroup!=null)
   PlayState.instance.addTextToDebug(message,FlxColor.RED);
 }
}
#end
