package mobile.options;

import options.BaseOptionsMenu;
import options.Option;
import mobile.backend.MobileRuntime;

class MobileOptionsSubState extends BaseOptionsMenu
{
 public function new()
 {
  title='Mobile / P-Slice';rpcTitle=title;
  ClientPrefs.data.storageType=mobile.backend.AndroidBridge.storageType();
  var storage=new Option('Storage Type','Which folder should Psych Engine use? Restart after changing.\nCurrent mods folder: '+mobile.backend.AndroidBridge.modDirectory()+'\nCodename mods: '+mobile.backend.AndroidBridge.modDirectory(true),'storageType',STRING,['INTERNAL','EXTERNAL']);
  storage.onChange=function(){ClientPrefs.data.storageType=mobile.backend.AndroidBridge.selectStorage(ClientPrefs.data.storageType);};
  addOption(storage);
  var o=new Option('Performance Profile','Battery reduces optional details. Balanced keeps shaders enabled. Quality keeps stage details.','mobilePerformance',STRING,['Custom','Battery','Balanced','Quality']);
  o.onChange=MobileRuntime.profile;addOption(o);
  o=new Option('Use Display Refresh Rate','Automatically use the highest supported refresh rate, capped at 165. Android may lower it for battery or temperature.','mobileAutoFPS',BOOL);o.onChange=MobileRuntime.apply;addOption(o);
  o=new Option('Framerate','Rendering limit. Choose 70, 90, 120, 144 or 165 when the screen supports it.','framerate',INT);
  o.minValue=30;o.maxValue=mobile.backend.AndroidBridge.maximumRefreshRate();o.changeValue=1;o.scrollSpeed=60;o.displayFormat='%v FPS';
  o.onChange=function(){ClientPrefs.data.mobileAutoFPS=false;MobileRuntime.apply();};addOption(o);
  o=new Option('Hitbox Layout','P-Slice lanes: NONE, one extra action, two extra actions, or centered ARROWS.','extraHints',STRING,['NONE','SINGLE','DOUBLE','ARROWS']);
  o.onChange=function(){if(ClientPrefs.data.extraHints=='ARROWS') ClientPrefs.data.middleScroll=true;};addOption(o);
  addOption(new Option('X Button Key','Key held while touching X, in menus and gameplay.','mobileXKey',STRING,['X','Y','SPACE','SHIFT','Q','E','F','R','Z','C','ENTER','ESCAPE']));
  addOption(new Option('Y Button Key','Key held while touching Y, in menus and gameplay.','mobileYKey',STRING,['Y','X','SPACE','SHIFT','Q','E','F','R','Z','C','ENTER','ESCAPE']));
  addOption(new Option('Extra Action 1 Key','Keyboard key sent by the first extra zone, also visible to Codename HScript.','mobileExtra1Key',STRING,['SPACE','SHIFT','Q','E','F','R','Z','X','C']));
  addOption(new Option('Extra Action 2 Key','Keyboard key sent by the second extra zone. Select the key expected by your mod.','mobileExtra2Key',STRING,['SHIFT','SPACE','Q','E','F','R','Z','X','C']));
  addOption(new Option('Hitbox Design','Choose the P-Slice lane appearance. Hidden still receives touches.','hitboxType',STRING,['No Gradient','No Gradient (Old)','Gradient','Bars only','Hidden']));
  addOption(new Option('Hitbox Position','Put lane indicators and extra actions at the bottom.','hitbox2',BOOL));
  addOption(new Option('Dynamic Controls Color','Use the note colors for the touch lanes.','dynamicColors',BOOL));
  addOption(new Option('Touch Haptics','Use the phone\'s system touch feedback for buttons.','mobileHaptics',BOOL));
  o=new Option('Mobile Controls Opacity','Opacity of touch buttons and lane indicators.','controlsAlpha',PERCENT);o.minValue=0.05;o.maxValue=1;o.changeValue=0.05;o.decimals=2;addOption(o);
  addOption(new Option('Shaders','Enable Psych and Codename shader effects. Unsupported shaders fall back to normal drawing.','shaders',BOOL));
		#if !lime_bgfx
  addOption(new Option('Shader Precision','High preserves shader math. Medium can reduce cost on older GPUs, with less accurate effects.','mobileShaderPrecision',STRING,['High','Medium']));
		#end
  o=new Option('Allow Phone Screensaver','Allow the display to sleep while the game is idle.','screensaver',BOOL);o.onChange=MobileRuntime.apply;addOption(o);
  addOption(new Option('Show FPS','Show measured engine FPS and the requested rendering limit.','showFPS',BOOL));
  super();
 }
}
