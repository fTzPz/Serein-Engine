package funkin.backend.utils;

import lime.app.Application;
import lime.ui.Window;

/** Codename window hooks backed by the actual Lime window on both targets. */
@:keep
class WindowUtils
{
 public static var title(default,set):String='';
 public static var prefix(default,set):String='';
 public static var suffix(default,set):String='';
 public static var winTitle(get,set):String;
 public static var preventClosing:Bool=true;
 public static var onClosing:Void->Void;
 static var window:Window;
 static var originalTitle:String;
 static var triedClosing:Bool=false;

 public static function init():Void {
  var current=Application.current==null ? null : Application.current.window;
  if(current==null || current==window) return;
  if(window!=null) window.onClose.remove(close);
  window=current;originalTitle=title=window.title;prefix=suffix='';
  window.onClose.add(close);
 }
 static function close():Void {
  if(onClosing==null) return;
  var shouldCancel=preventClosing && !triedClosing;
  triedClosing=true;
  if(shouldCancel) window.onClose.cancel();
  onClosing();
 }
 public static function resetClosing():Void triedClosing=false;
 public static function resetAffixes():Void {prefix='';suffix='';}
 public static function reset():Void {
  onClosing=null;preventClosing=true;triedClosing=false;
  prefix=suffix='';
  if(window!=null) {window.title=originalTitle;window.onClose.remove(close);}
  window=null;originalTitle=null;
 }
 static function updateTitle():Void {
  if(window==null) init();
  if(window!=null) window.title=prefix+title+suffix;
 }
 static function set_title(value:String):String {title=value;updateTitle();return value;}
 static function set_prefix(value:String):String {prefix=value;updateTitle();return value;}
 static function set_suffix(value:String):String {suffix=value;updateTitle();return value;}
 static function get_winTitle():String return title;
 static function set_winTitle(value:String):String return title=value;
}
