#!/usr/bin/env python3
"""Exercise production window title and close hooks using a Lime event double."""
from pathlib import Path
import shutil, subprocess, tempfile

ROOT=Path(__file__).resolve().parents[1]
FILES={
"lime/app/Application.hx": '''package lime.app;
class Application {public static var current:Application;public var window:lime.ui.Window;
public function new(window:lime.ui.Window) {this.window=window;}}
''',
"lime/ui/Window.hx": '''package lime.ui;
class CloseEvent {public var listeners:Array<Void->Void>=[];public var cancelled=false;
public function new() {} public function add(fn:Void->Void) listeners.push(fn);
public function remove(fn:Void->Void) listeners.remove(fn);public function cancel() cancelled=true;
public function fire() {cancelled=false;for(fn in listeners.copy()) fn();}}
class Window {public var title:String;public var onClose=new CloseEvent();public function new(title:String) this.title=title;}
''',
"WindowTests.hx": '''import funkin.backend.utils.WindowUtils as W;
class WindowTests {
 static var checks=0;
 static function check(ok:Bool,message:String) {if(!ok) throw message;checks++;}
 static function main() {
  var window=new lime.ui.Window("FunkinGO! Engine");lime.app.Application.current=new lime.app.Application(window);
  W.init();check(W.title==window.title,"native window title captured");
  W.title="Dustin";W.prefix="[";W.suffix="]";check(window.title=="[Dustin]","native title and affixes applied");
  W.winTitle="Legacy";check(W.title=="Legacy" && window.title=="[Legacy]","legacy winTitle setter");
  W.resetAffixes();check(window.title=="Legacy","affixes reset");
  window.onClose.fire();check(!window.onClose.cancelled,"no hook preserves engine close");
  var calls=0;W.onClosing=()->calls++;W.resetClosing();
  window.onClose.fire();check(window.onClose.cancelled && calls==1,"first close invokes hook and cancels");
  window.onClose.fire();check(!window.onClose.cancelled && calls==2,"second close can exit");
  W.resetClosing();window.onClose.fire();check(window.onClose.cancelled,"mod can explicitly reset close protection");
  W.preventClosing=false;window.onClose.fire();check(!window.onClose.cancelled,"disabled close protection");
  W.reset();check(window.title=="FunkinGO! Engine" && window.onClose.listeners.length==0,"mod switch restores title and detaches hook");
  check(W.onClosing==null && W.preventClosing,"mod callback and policy reset");
  W.init();W.init();check(window.onClose.listeners.length==1,"repeated initialization is idempotent");
  W.reset();lime.app.Application.current=null;W.init();check(W.onClosing==null,"safe before application initialization");
  Sys.println("PASS: "+checks+" native Codename window-hook checks (Lime event double)");
 }
}
'''
}
with tempfile.TemporaryDirectory(prefix="codename-window-") as tmp:
 dest=Path(tmp)
 for name,code in FILES.items():
  p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(code)
 p=dest/"funkin/backend/utils/WindowUtils.hx";p.parent.mkdir(parents=True,exist_ok=True)
 shutil.copy2(ROOT/"source/funkin/backend/utils/WindowUtils.hx",p)
 subprocess.run(["haxe","-cp",str(dest),"--run","WindowTests"],cwd=dest,check=True)
