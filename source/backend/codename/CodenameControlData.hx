package backend.codename;
using StringTools;

/** The public Codename data/config/controls.xml format, without input side effects. */
class CodenameControlData
{
 public static function read(text:String):Array<Dynamic>
 {
  var result:Array<Dynamic>=[],root=Xml.parse(text).firstElement();
  function walk(xml:Xml):Void {
   for(node in xml.elements()) {
    if(node.nodeName=='control') {
     var name=node.get('name');
     if(name==null || name.trim()=='') throw 'controls.xml: a control needs a name';
     var save=node.exists('saveName') ? node.get('saveName') : name;
     result.push({name:name,saveName:save,label:node.exists('menuName') ? node.get('menuName') : name,
      p1:keys(node.get('keyP1')),p2:keys(node.get('keyP2'))});
    } else walk(node);
   }
  }
  if(root!=null) walk(root);return result;
 }
 public static function keys(text:String):Array<String>
 {
  if(text==null || text.trim()=='') return [];
  return [for(key in text.replace('[','').replace(']','').split(',')) if(key.trim()!='') key.trim().toUpperCase()];
 }
 public static function action(name:String):String
 {
  name=name.toLowerCase();
  return switch(name) {
   case 'left','down','up','right':'ui_'+name;
   case 'switchmod':'switch_mod';case 'change_mode':'change_mode';default:name;
  };
 }
}
