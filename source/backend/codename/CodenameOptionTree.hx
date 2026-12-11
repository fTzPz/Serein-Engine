package backend.codename;

using StringTools;

/** Tree entries and the config/options XML format used by Codename Engine.
 * Format based on CodenameCrew/CodenameEngine OptionsMenu; see vendor licenses. */
class CodenameOptionTree {
 public var name:String;
 public var desc:String;
 public var entries:Array<CodenameOptionEntry>;
 public var selected:Int=0;
 public function new(name:String,desc:String,?entries:Array<CodenameOptionEntry>) {
  this.name=name;this.desc=desc;this.entries=entries==null ? [] : entries;
 }
 public static function parseDocument(xml:Xml,target:Dynamic):Array<CodenameOptionEntry> {
  // Codename permits several top-level menus/controls after its DOCTYPE.
  var first=xml.firstElement();
  return parse(first!=null && first.nodeName=='options' ? first : xml,target);
 }
 public static function parse(xml:Xml,target:Dynamic,prefix:String=""):Array<CodenameOptionEntry> {
  var out:Array<CodenameOptionEntry>=[];
  for(node in xml.elements()) {
   var type=node.nodeName;
   if(type=="separator") {out.push(new CodenameOptionEntry("","", "separator"));continue;}
   if(!node.exists("name")) continue;
   var name=prefix+node.get("name"), desc=node.exists("desc") ? prefix+node.get("desc") : "";
   if(type=="menu") {
    var entry=new CodenameOptionEntry(name,desc,"menu");
    entry.menu=new CodenameOptionTree(name,desc,parse(node,target,node.exists("prefix") ? node.get("prefix") : ""));
    out.push(entry);continue;
   }
   if(!node.exists("id")) continue;
   var id=node.get("id");
   var entry=new CodenameOptionEntry(name,desc,type);
   entry.read=function() return Reflect.getProperty(target,id);
   entry.write=function(value) {Reflect.setProperty(target,id,value);};
   switch(type) {
    case "checkbox": entry.kind="bool";
    case "number","slider":
     entry.kind="number";
     entry.min=number(node.get("min"),0);entry.max=number(node.get("max"),entry.min);
     entry.step=number(node.exists("change") ? node.get("change") : node.get("step"),1);
     if(entry.step<=0) entry.step=1;
    case "choice":
     entry.kind="choice";
     for(choice in node.elements()) if(choice.exists("value")) {
      entry.values.push(choice.get("value"));
      entry.labels.push(choice.exists("name") ? prefix+choice.get("name") : choice.get("value"));
     }
     if(entry.values.length==0) continue;
    case "radio":
     var raw=node.get("value"), parsed=Std.parseFloat(raw);
     entry.radioValue=Math.isNaN(parsed) ? cast raw : cast parsed;
     entry.kind="radio";
    default: continue;
   }
   if(entry.read()==null && node.exists("default")) {
    var raw=node.get("default");
    entry.write(entry.kind=="bool" ? cast(raw=="true") : entry.kind=="number" ? cast number(raw,entry.min) : cast raw);
   }
   out.push(entry);
  }
  return out;
 }
 static function number(raw:String,fallback:Float):Float {
  if(raw==null) return fallback;
  var value=Std.parseFloat(raw);
  return Math.isNaN(value) || !Math.isFinite(value) ? fallback : value;
 }
}

class CodenameOptionEntry {
 public var name:String;
 public var desc:String;
 public var kind:String;
 public var read:Void->Dynamic;
 public var write:Dynamic->Void;
 public var action:Void->Void;
 public var menu:CodenameOptionTree;
 public var min:Float=0;
 public var max:Float=1;
 public var step:Float=1;
 public var values:Array<Dynamic>=[];
 public var labels:Array<String>=[];
 public var radioValue:Dynamic;
 public var locked:Void->Bool;
 public function new(name:String,desc:String,kind:String) {this.name=name;this.desc=desc;this.kind=kind;}
 public function enabled():Bool return locked==null || !locked();
 public function checked():Bool return read!=null && (kind=="radio" ? read()==radioValue : read()==true);
 public function valueLabel():String {
  if(read==null) return menu!=null || action!=null ? ">" : "";
  var value:Dynamic=read();
  if(kind=="bool" || kind=="radio") return checked() ? "ON" : "OFF";
  if(kind=="choice") {
   var index=values.indexOf(value);
   return index<0 ? Std.string(value==null ? values[0] : value) : labels[index];
  }
  if(value==null) value=min;
  return Std.string(Math.round(value*1000)/1000);
 }
 /** Returns whether a persisted value changed. Never changes locked entries. */
 public function change(direction:Int):Bool {
  if(!enabled() || read==null || write==null) return false;
  var value:Dynamic=read();
  switch(kind) {
   case "bool": write(value!=true);
   case "radio": write(radioValue);
   case "number":
    var current=value==null ? min : Std.parseFloat(Std.string(value));
    if(Math.isNaN(current)) current=min;
    var next=Math.max(min,Math.min(max,current+direction*step));
    write(Math.max(min,Math.min(max,min+Math.round((next-min)/step)*step)));
   case "choice":
    var index=values.indexOf(value);
    if(index<0) index=0;
    index=(index+direction+values.length)%values.length;
    write(values[index]);
   default: return false;
  }
  return read()!=value;
 }
}

